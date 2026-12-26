// Thumbnails and waveform peaks for the timeline and the media pool
// (engine-api.md 7.3, 8; design-system.md 2.2).
//
// Painters ask synchronously during paint; what is missing is recorded and
// requested after the frame:
// - thumbnails: one engine task per media and batch of times, at most
//   [EngineVisuals.maxRunningTasks] at a time; tasks whose tiles left the
//   view are cancelled; decoded ui.Images are kept in an LRU (Dart cache,
//   the engine has its own disk cache);
// - waveform: one handle per media (fingerprint), the visible source range
//   is prioritized, peaks are read with the non-blocking leaf call.
// FakeVisuals keeps the deterministic fake pictures for the fake engine.

import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../domain/timeline_model.dart';

/// Media identity the visuals need (clip or media pool item).
class VisualMedia {
  const VisualMedia({
    required this.locator,
    required this.fingerprint,
    required this.isImage,
  });

  factory VisualMedia.ofClip(TimelineClip c) => VisualMedia(
    locator: c.locator,
    fingerprint: c.fingerprint,
    isImage: c.kind == 'image',
  );

  final String locator;
  final String fingerprint;
  final bool isImage;
}

abstract class MediaVisuals extends ChangeNotifier {
  /// Thumbnail near source time [t] seconds for a tile covering
  /// [tileSeconds] of source. [timeline] requests may be cancelled when they
  /// scroll out of view; media pool requests are kept.
  ui.Image? thumbnail(
    VisualMedia m,
    double t, {
    double tileSeconds = 1,
    bool timeline = true,
  });

  /// Colour drawn while no thumbnail is available (null = neutral fill).
  Color? placeholder(VisualMedia m, double t, Brightness b) => null;

  /// Peaks 0..1 for [bars] bars of [secondsPerBar] starting at source time
  /// [start] seconds; a negative value = not generated yet. Null when the
  /// media has no waveform (yet).
  Float32List? peaks(
    VisualMedia m,
    double start,
    double secondsPerBar,
    int bars,
  );

  /// Called by the timeline painter at the start of each paint, so tiles
  /// no longer painted can be cancelled after the frame.
  void beginTimelineFrame() {}
}

/// Picks the visuals for the active engine backend.
final mediaVisualsProvider = Provider.autoDispose.family<MediaVisuals, String>((
  ref,
  projectFolder,
) {
  final backend = ref.watch(engineBackendProvider);
  if (backend == EngineBackend.fake) return FakeVisuals();
  final engine = ref.watch(engineProvider).value;
  if (engine == null) return FakeVisuals(neutral: true);
  final v = EngineVisuals(engine);
  ref.onDispose(v.dispose);
  return v;
});

// ---------------------------------------------------------------- fake

/// Deterministic fake data for the fake engine (FE-6).
class FakeVisuals extends MediaVisuals {
  FakeVisuals({this.neutral = false});

  /// No pictures at all (engine not ready yet).
  final bool neutral;

  static final Map<String, int> _seeds = {};

  static int seedOf(String fingerprint) => _seeds.putIfAbsent(fingerprint, () {
    var h = 0x811c9dc5;
    for (final c in fingerprint.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0x7fffffff;
    }
    return h;
  });

  static int _mix(int x) {
    var h = x & 0x7fffffff;
    h = ((h ^ (h >> 15)) * 0x2c1b3c6d) & 0x7fffffff;
    h = ((h ^ (h >> 12)) * 0x297a2d39) & 0x7fffffff;
    return h ^ (h >> 15);
  }

  /// Peak 0..1 at source time [t] seconds (20 ms buckets).
  static double fakePeak(int seed, double t) {
    final bucket = (t * 50).floor();
    final noise = (_mix(bucket * 0x9E3779B1 + seed) % 1000) / 1000.0;
    final env = 0.55 + 0.45 * math.sin(t * 0.9 + (seed % 17));
    return (0.12 + 0.88 * noise * env).clamp(0.0, 1.0);
  }

  /// Thumbnail tile colour at source time [t] (changes every 2 s).
  static Color thumbColor(int seed, double t, Brightness b) {
    final h = _mix(seed + (t / 2).floor() * 7919);
    final hue = (h % 360).toDouble();
    return HSLColor.fromAHSL(
      1,
      hue,
      0.35,
      b == Brightness.dark ? 0.28 : 0.62,
    ).toColor();
  }

  @override
  ui.Image? thumbnail(
    VisualMedia m,
    double t, {
    double tileSeconds = 1,
    bool timeline = true,
  }) => null;

  @override
  Color? placeholder(VisualMedia m, double t, Brightness b) =>
      neutral ? null : thumbColor(seedOf(m.fingerprint), t, b);

  @override
  Float32List? peaks(
    VisualMedia m,
    double start,
    double secondsPerBar,
    int bars,
  ) {
    if (neutral) return null;
    final seed = seedOf(m.fingerprint);
    final out = Float32List(bars);
    for (var i = 0; i < bars; i++) {
      out[i] = fakePeak(seed, start + (i + 0.5) * secondsPerBar);
    }
    return out;
  }
}

// ---------------------------------------------------------------- engine

class _ThumbJob {
  _ThumbJob(this.fingerprint, this.times, {required this.pinned});
  final String fingerprint;

  /// Requested times in ms (index = `value_i64` of THUMBNAIL_READY).
  final List<int> times;
  final bool pinned;
  int taskId = 0;
}

class _Wave {
  _Wave(this.locator);
  final String locator;
  int? handle;
  WaveformInfo? info;
  bool failed = false;
  bool opening = false;
  (int, int)? prioritized;
  Uint16List peaks = Uint16List(0);
  Uint8List ready = Uint8List(0);
}

class EngineVisuals extends MediaVisuals {
  EngineVisuals(this.engine) {
    _sub = engine.events.listen(_onEvent);
  }

  final EngineApi engine;
  late final StreamSubscription<EngineEvent> _sub;
  bool _disposed = false;

  /// Thumbnail box requested from the engine (fits 40-80 px tiles @2x).
  static const int thumbWidth = 160;
  static const int thumbHeight = 90;
  static const int maxRunningTasks = 4;
  static const int maxTimesPerTask = 24;
  static const int maxImages = 800;

  // Decoded images: key '<fingerprint>@<ms>' in LRU order, plus a per-media
  // sorted index for "nearest picture while the exact one loads".
  final LinkedHashMap<String, ui.Image> _images = LinkedHashMap();
  final Map<String, SplayTreeMap<int, ui.Image>> _byMedia = {};
  final Map<String, String> _locators = {};
  final Set<String> _pending = {};
  final Set<String> _failedMedia = {};

  /// Places each file was drawn from.
  final Map<String, Set<String>> _seen = {};
  final Map<int, _ThumbJob> _jobs = {};

  // Wanted during the current frame.
  final Map<String, SplayTreeSet<int>> _wantTimeline = {};
  final Map<String, SplayTreeSet<int>> _wantPinned = {};
  bool _timelinePainted = false;
  bool _flushScheduled = false;

  final Map<String, _Wave> _waves = {};
  final Map<String, (int, int)> _waveWanted = {};

  bool _notifyScheduled = false;

  /// The same media from a new place (relinked, F-001 6): ask again for what
  /// the old one could not give.
  void _follow(VisualMedia m) {
    final seen = _seen.putIfAbsent(m.fingerprint, () => {});
    if (!seen.add(m.locator) || seen.length == 1) return;
    _failedMedia.remove(m.fingerprint);
    final handle = _waves.remove(m.fingerprint)?.handle;
    if (handle != null) engine.closeWaveform(handle);
  }

  static String _key(String fp, int ms) => '$fp@$ms';

  /// Time grid for a tile width: powers of two seconds, so zooming reuses
  /// pictures and scrolling never asks for new times between grid points.
  static double quantum(double tileSeconds) {
    final q = math.pow(2, (math.log(tileSeconds) / math.ln2).ceil());
    return q.toDouble().clamp(0.25, 256.0);
  }

  @override
  void beginTimelineFrame() {
    _wantTimeline.clear();
    _timelinePainted = true;
    _waveWanted.clear();
  }

  @override
  ui.Image? thumbnail(
    VisualMedia m,
    double t, {
    double tileSeconds = 1,
    bool timeline = true,
  }) {
    if (m.locator.isEmpty) return null;
    _follow(m);
    if (_failedMedia.contains(m.fingerprint)) return null;
    final int ms;
    if (m.isImage) {
      ms = 0;
    } else {
      final q = quantum(tileSeconds);
      ms = (((t / q).floor() + 0.5) * q * 1000).round();
    }
    final fp = m.fingerprint;
    final key = _key(fp, ms);
    final hit = _images.remove(key);
    if (hit != null) {
      _images[key] = hit; // LRU touch
      return hit;
    }
    _locators[fp] = m.locator;
    (timeline ? _wantTimeline : _wantPinned)
        .putIfAbsent(fp, SplayTreeSet.new)
        .add(ms);
    _scheduleFlush();
    // Nearest picture of the same media meanwhile.
    final idx = _byMedia[fp];
    if (idx == null || idx.isEmpty) return null;
    final lo = idx.lastKeyBefore(ms);
    final hi = idx.firstKeyAfter(ms);
    if (lo == null) return idx[hi];
    if (hi == null) return idx[lo];
    return ms - lo <= hi - ms ? idx[lo] : idx[hi];
  }

  @override
  Float32List? peaks(
    VisualMedia m,
    double start,
    double secondsPerBar,
    int bars,
  ) {
    if (m.locator.isEmpty || bars <= 0) return null;
    _follow(m);
    final fp = m.fingerprint;
    final w = _waves.putIfAbsent(fp, () => _Wave(m.locator));
    if (w.failed) return null;
    final s0 = Flicks.fromSeconds(math.max(0, start));
    final s1 = Flicks.fromSeconds(start + bars * secondsPerBar);
    final prev = _waveWanted[fp];
    _waveWanted[fp] = prev == null
        ? (s0, s1)
        : (math.min(prev.$1, s0), math.max(prev.$2, s1));
    _scheduleFlush();
    final info = w.info;
    final handle = w.handle;
    if (info == null || handle == null) return null;

    // Coarsest level whose bucket still fits in one bar.
    final samplesPerBar = secondsPerBar * info.sampleRate;
    var level = 0;
    while (level + 1 < info.levelCount &&
        info.samplesPerBucket(level + 1) <= samplesPerBar) {
      level++;
    }
    final bucketS = info.secondsPerBucket(level);
    final total = info.bucketCount(level);
    final first = (math.max(0, start) / bucketS).floor().clamp(0, total);
    final last = ((start + bars * secondsPerBar) / bucketS).ceil().clamp(
      first,
      total,
    );
    final count = last - first;
    final out = Float32List(bars)..fillRange(0, bars, -1);
    if (count <= 0) return out;
    if (w.peaks.length < count) {
      w.peaks = Uint16List(count);
      w.ready = Uint8List(count);
    }
    try {
      engine.readWaveform(handle, level, first, count, w.peaks, w.ready);
    } on EngineException {
      return null;
    }
    for (var b = 0; b < bars; b++) {
      final t0 = start + b * secondsPerBar;
      final i0 = (t0 / bucketS).floor() - first;
      final i1 = math.max(
        i0 + 1,
        ((t0 + secondsPerBar) / bucketS).ceil() - first,
      );
      var peak = -1;
      for (var i = math.max(0, i0); i < math.min(count, i1); i++) {
        if (w.ready[i] != 0 && w.peaks[i] > peak) peak = w.peaks[i];
      }
      out[b] = peak < 0 ? -1 : peak / 65535.0;
    }
    return out;
  }

  // ------------------------------------------------------------ flushing

  void _scheduleFlush() {
    if (_flushScheduled || _disposed) return;
    _flushScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _flushScheduled = false;
      if (!_disposed) _flush();
    });
    // Make sure a frame comes (paint may have happened outside one).
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _flush() {
    // 1. Cancel timeline tasks none of whose tiles were painted this frame.
    if (_timelinePainted) {
      for (final job in _jobs.values.toList()) {
        if (job.pinned || job.taskId == 0) continue;
        final want = _wantTimeline[job.fingerprint];
        if (want == null || !job.times.any(want.contains)) {
          unawaited(engine.cancelTask(job.taskId).catchError((_) {}));
        }
      }
    }
    _timelinePainted = false;

    // 2. Request missing pictures (pinned first, then visible order).
    for (final (want, pinned) in [
      (_wantPinned, true),
      (_wantTimeline, false),
    ]) {
      for (final entry in want.entries) {
        if (_jobs.length >= maxRunningTasks) break;
        final fp = entry.key;
        final missing = [
          for (final ms in entry.value)
            if (!_pending.contains(_key(fp, ms)) &&
                !_images.containsKey(_key(fp, ms)))
              ms,
        ];
        for (var i = 0; i < missing.length; i += maxTimesPerTask) {
          if (_jobs.length >= maxRunningTasks) break;
          _start(
            fp,
            missing.sublist(i, math.min(missing.length, i + maxTimesPerTask)),
            pinned: pinned,
          );
        }
      }
    }
    _wantPinned.clear();

    // 3. Waveforms: open what is visible, prioritize the visible range.
    for (final MapEntry(key: fp, value: range) in _waveWanted.entries) {
      final w = _waves[fp];
      if (w == null || w.failed) continue;
      if (w.handle == null) {
        if (!w.opening) unawaited(_openWave(fp, w));
        continue;
      }
      final p = w.prioritized;
      if (p == null || range.$1 < p.$1 || range.$2 > p.$2) {
        // Prioritize a bit around the view so small scrolls need nothing.
        final pad = (range.$2 - range.$1) ~/ 2;
        final next = (math.max(0, range.$1 - pad), range.$2 + pad);
        try {
          engine.prioritizeWaveform(w.handle!, next.$1, next.$2);
          w.prioritized = next;
        } on EngineException {
          // Ignore: generation continues sequentially.
        }
      }
    }
  }

  void _start(String fp, List<int> times, {required bool pinned}) {
    final locator = _locators[fp];
    if (locator == null || times.isEmpty) return;
    final job = _ThumbJob(fp, times, pinned: pinned);
    for (final ms in times) {
      _pending.add(_key(fp, ms));
    }
    final task = engine.thumbnails(
      ThumbnailRequest(
        locator: locator,
        timesFl: [for (final ms in times) Flicks.fromSeconds(ms / 1000)],
        maxWidth: thumbWidth,
        maxHeight: thumbHeight,
      ),
    );
    job.taskId = task.id;
    if (task.id != 0) _jobs[task.id] = job;
    task.result.then(
      (_) => _finish(job, failed: false),
      onError: (Object e) => _finish(
        job,
        failed: e is EngineException && e is! TaskCancelledException,
      ),
    );
  }

  void _finish(_ThumbJob job, {required bool failed}) {
    _jobs.remove(job.taskId);
    for (final ms in job.times) {
      _pending.remove(_key(job.fingerprint, ms));
    }
    // Audio-only / unreadable media: stop asking (placeholder stays).
    if (failed) _failedMedia.add(job.fingerprint);
    _notifySoon();
  }

  Future<void> _openWave(String fp, _Wave w) async {
    w.opening = true;
    try {
      final h = await engine.openWaveform(w.locator);
      if (_disposed || _waves[fp] != w) {
        engine.closeWaveform(h);
        return;
      }
      w.handle = h;
      w.info = engine.waveformInfo(h);
    } on EngineException {
      w.failed = true;
    } finally {
      w.opening = false;
    }
    _notifySoon();
  }

  void _onEvent(EngineEvent e) {
    if (_disposed) return;
    switch (e.type) {
      case EngineEventType.thumbnailReady:
        final job = _jobs[e.taskId];
        final buf = e.buffer;
        final data = e.data;
        if (job == null || buf == null || data == null) return;
        final i = e.valueI64;
        if (i < 0 || i >= job.times.length) return;
        _decode(job.fingerprint, job.times[i], buf, data);
      case EngineEventType.waveformUpdated:
        final fp = e.data?['fingerprint'] as String?;
        final w = fp == null ? null : _waves[fp];
        final h = w?.handle;
        if (w == null || h == null) return;
        try {
          w.info = engine.waveformInfo(h);
        } on EngineException {
          return;
        }
        _notifySoon();
      default:
        break;
    }
  }

  void _decode(String fp, int ms, Uint8List rgba, JsonMap json) {
    final w = json['width'] as int? ?? 0;
    final h = json['height'] as int? ?? 0;
    final stride = json['stride'] as int? ?? w * 4;
    if (w <= 0 || h <= 0) return;
    ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, (image) {
      if (_disposed) {
        image.dispose();
        return;
      }
      _put(fp, ms, image);
      _notifySoon();
    }, rowBytes: stride);
  }

  void _put(String fp, int ms, ui.Image image) {
    final key = _key(fp, ms);
    _images.remove(key)?.dispose();
    _images[key] = image;
    (_byMedia[fp] ??= SplayTreeMap())[ms] = image;
    while (_images.length > maxImages) {
      final oldKey = _images.keys.first;
      final old = _images.remove(oldKey)!;
      final at = oldKey.lastIndexOf('@');
      _byMedia[oldKey.substring(0, at)]?.remove(
        int.parse(oldKey.substring(at + 1)),
      );
      old.dispose();
    }
  }

  /// One repaint per frame however many pictures arrived.
  void _notifySoon() {
    if (_notifyScheduled || _disposed) return;
    _notifyScheduled = true;
    scheduleMicrotask(() {
      _notifyScheduled = false;
      if (!_disposed) notifyListeners();
    });
  }

  /// Test/diagnostic counters.
  int get runningTasks => _jobs.length;
  int get cachedImages => _images.length;

  @override
  void dispose() {
    _disposed = true;
    unawaited(_sub.cancel());
    for (final job in _jobs.values) {
      unawaited(engine.cancelTask(job.taskId).catchError((_) {}));
    }
    _jobs.clear();
    for (final w in _waves.values) {
      final h = w.handle;
      if (h != null) engine.closeWaveform(h);
    }
    _waves.clear();
    for (final img in _images.values) {
      img.dispose();
    }
    _images.clear();
    _byMedia.clear();
    super.dispose();
  }
}
