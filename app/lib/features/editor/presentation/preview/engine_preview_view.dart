// Real engine preview (FE-8, engine-api.md 5 / 5.2): an `ac_preview` bound
// to the editor's project, shown through the platform texture plugin.
//
// Lifecycle: createPreview → plugin createTexture (sets the output at the
// widget's physical size, canvas aspect) → Texture(textureId) → attached to
// the playback controller. A playhead move by the user seeks the preview
// (while playing the engine continues from there); edits need no seek, the
// engine re-renders by itself (BE-7, 5.3). While playing, the playhead
// follows ac_preview_get_position once per vsync, updated only when the
// frame index changes. Teardown order: plugin disposeTexture (output NONE,
// frames released) → destroyPreview → plugin releasePreview (frame_ready
// target freed); the project is closed later by the editor.
//
// Where the engine or the plugin has no preview (fake engine, engine without
// FFmpeg, platforms without the plugin yet) [fallback] is shown instead.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/engine_api.dart';
import '../../../../core/engine/engine_providers.dart';
import '../../../../core/engine/preview_texture.dart';
import '../../application/editor_controller.dart';
import '../../application/playback_controller.dart';

/// Test hook: replaces the platform channel.
final previewTextureChannelProvider = Provider<PreviewTextureChannel>(
  (ref) => const PreviewTextureChannel(),
);

class EnginePreviewView extends ConsumerStatefulWidget {
  const EnginePreviewView({
    super.key,
    required this.projectId,
    required this.state,
    required this.size,
    required this.fallback,
  });

  final String projectId;
  final EditorState state;

  /// Logical size of the canvas area (already at the canvas aspect).
  final Size size;
  final Widget fallback;

  @override
  ConsumerState<EnginePreviewView> createState() => _EnginePreviewViewState();
}

enum _Status { starting, live, unavailable }

class _EnginePreviewViewState extends ConsumerState<EnginePreviewView>
    with SingleTickerProviderStateMixin {
  _Status _status = _Status.starting;
  EngineApi? _engine;
  int? _preview;
  PreviewTextureInfo? _texture;
  (int, int)? _outSize;
  Timer? _resizeTimer;
  bool _disposed = false;
  late final PreviewTextureChannel _channel = ref.read(
    previewTextureChannelProvider,
  );
  late final PlaybackController _playback = ref.read(
    playbackControllerProvider(widget.projectId).notifier,
  );
  late final Ticker _ticker = createTicker(_onTick);

  /// Last playhead value written from the engine position (not a user
  /// seek).
  int? _followFl;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  /// Output size in physical pixels: widget size × DPR, capped at the
  /// project canvas (no point rendering above 1080p), even numbers.
  (int, int) _targetSize() {
    final dpr = View.maybeOf(context)?.devicePixelRatio ?? 1.0;
    final canvas = widget.state.canvasSize;
    var w = widget.size.width * dpr;
    var h = widget.size.height * dpr;
    final scale = math.min(1.0, math.min(canvas.width / w, canvas.height / h));
    w *= scale;
    h *= scale;
    int even(double v) => math.max(2, (v / 2).round() * 2);
    return (even(w), even(h));
  }

  Future<void> _start() async {
    final engine = ref.read(engineProvider).value;
    if (engine == null) return _unavailable();
    _engine = engine;
    final int preview;
    try {
      preview = await engine.createPreview(widget.state.handle);
    } on EngineException {
      return _unavailable();
    }
    _preview = preview;
    if (_disposed || !mounted) return _teardown();
    final size = _targetSize();
    try {
      final info = await _channel.create(
        engine.previewAddress(preview),
        size.$1,
        size.$2,
      );
      _texture = info;
      _outSize = size;
    } on MissingPluginException {
      return _unavailable(destroy: true);
    } on PlatformException {
      return _unavailable(destroy: true);
    }
    if (_disposed || !mounted) return _teardown();
    _seek();
    _playback.attach(engine, preview);
    setState(() => _status = _Status.live);
  }

  void _unavailable({bool destroy = false}) {
    if (destroy) _teardown();
    if (mounted && !_disposed) setState(() => _status = _Status.unavailable);
  }

  void _seek([int? fl]) {
    final p = _preview;
    final e = _engine;
    if (p == null || e == null || _texture == null) return;
    try {
      e.seekPreview(p, fl ?? widget.state.playheadFl);
    } on EngineException {
      // Project closed underneath (leaving the editor).
    }
  }

  @override
  void didUpdateWidget(EnginePreviewView old) {
    super.didUpdateWidget(old);
    final s = widget.state, o = old.state;
    if (s.playheadFl != o.playheadFl && s.playheadFl != _followFl) {
      _followFl = null;
      _seek();
    }
    if (widget.size != old.size || s.canvasSize != o.canvasSize) {
      _resizeTimer?.cancel();
      _resizeTimer = Timer(const Duration(milliseconds: 120), _resize);
    }
  }

  Future<void> _resize() async {
    final t = _texture;
    if (t == null || !mounted || _disposed) return;
    final size = _targetSize();
    if (size == _outSize) return;
    _outSize = size;
    try {
      await _channel.resize(t.textureId, size.$1, size.$2);
      if (!ref.read(playbackControllerProvider(widget.projectId)).playing) {
        _seek();
      }
    } on PlatformException {
      // Keeps the previous output size.
    }
  }

  /// Plugin output first, then the preview (engine-api.md 5 order).
  void _teardown() {
    final engine = _engine;
    final preview = _preview;
    final texture = _texture;
    _preview = null;
    _texture = null;
    if (engine == null || preview == null) return;
    _playback.detach(preview);
    final address = engine.previewAddress(preview);
    unawaited(() async {
      if (texture != null) {
        try {
          await _channel.dispose(texture.textureId);
        } on Object {
          // Plugin gone (app shutting down); destroy anyway.
        }
      }
      try {
        await engine.destroyPreview(preview);
      } on Object {
        // Engine already disposed.
      }
      if (texture != null) {
        try {
          await _channel.releasePreview(address);
        } on Object {
          // Plugin gone.
        }
      }
    }());
  }

  @override
  void dispose() {
    _disposed = true;
    _resizeTimer?.cancel();
    _ticker.dispose();
    _teardown();
    super.dispose();
  }

  void _onTick(Duration _) {
    final ctrl = ref.read(editorControllerProvider(widget.projectId).notifier);
    final cur = ref.read(editorControllerProvider(widget.projectId)).value;
    if (cur == null) return;
    // The user moved the playhead since the last follow (ticks run before
    // the rebuild that would seek): seek first, playback continues there.
    final follow = _followFl;
    if (follow != null && cur.playheadFl != follow) {
      _followFl = cur.playheadFl;
      _seek(cur.playheadFl);
      return;
    }
    final pos = _playback.position();
    if (pos == null) return;
    final fps = widget.state.timeline.fps;
    final flPerFrame = Flicks.perSecond * fps.den / fps.num;
    final dur = widget.state.timeline.durationFl;
    // Frame-quantized; the end position (duration) is kept as is.
    final q = pos >= dur
        ? dur
        : ((pos / flPerFrame).floor() * flPerFrame).round();
    _followFl = q;
    if (q != cur.playheadFl) ctrl.setPlayhead(q);
  }

  void _syncTicker(bool playing) {
    if (playing && !_ticker.isActive) {
      _followFl = null;
      _ticker.start();
    } else if (!playing && _ticker.isActive) {
      _ticker.stop();
      _onTick(Duration.zero); // final position (e.g. the end)
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      playbackControllerProvider(widget.projectId).select((p) => p.playing),
      (_, playing) => _syncTicker(playing),
    );
    final t = _texture;
    return switch (_status) {
      _Status.unavailable => widget.fallback,
      _Status.starting => const ColoredBox(color: Colors.black),
      _Status.live => ColoredBox(
        color: Colors.black,
        child: Texture(
          key: const ValueKey('preview-texture'),
          textureId: t!.textureId,
          filterQuality: FilterQuality.medium,
        ),
      ),
    };
  }
}
