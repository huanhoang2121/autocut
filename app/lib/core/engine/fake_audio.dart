// Music and voiceover of the fake engine (F-018, F-020), as agreed in
// docs/03-architecture/m2-music-voice.md. No microphone and no sound: a
// recording is a number that grows with a timer.

import 'dart:async';
import 'dart:math';

import 'engine_api.dart';
import 'fake_clip_props.dart';

const _maxAudioTracks = 10;
const _roles = {'music', 'voice', 'other'};
final int _fadeIn = Flicks.fromSeconds(0.6);
final int _fadeEnd = Flicks.fromSeconds(3.5);
final int _fadeCut = Flicks.fromSeconds(1);
const int _minClip = Flicks.perSecond ~/ 10;

Never _fail(String m, [AcError e = AcError.invalidArgument]) =>
    throw EngineException(e, m);

List<JsonMap> _tracks(JsonMap doc) => (doc['tracks']! as List).cast<JsonMap>();
List<JsonMap> _items(JsonMap t) => (t['items']! as List).cast<JsonMap>();

int _mainEnd(JsonMap doc) {
  final items = _items(_tracks(doc).firstWhere((t) => t['type'] == 'main'));
  return items.isEmpty ? 0 : fakeEndOf(items.last);
}

JsonMap _sound(JsonMap doc, Object? id) {
  final m = (doc['media']! as List)
      .cast<JsonMap>()
      .where((m) => m['id'] == id)
      .firstOrNull;
  if (m == null) _fail('media_not_found', AcError.notFound);
  if ((m['probe']! as Map)['audio'] == null) _fail('no_audio');
  return m;
}

int _length(JsonMap media) => (media['probe']! as Map)['durationFl'] as int;

(JsonMap, JsonMap) _clip(JsonMap doc, Object? id) {
  for (final t in _tracks(doc)) {
    for (final c in _items(t)) {
      if (c['id'] == id) return (t, c);
    }
  }
  _fail('clip_not_found', AcError.notFound);
}

/// First audio track free from [from] to [to], or a new one.
JsonMap _freeTrack(
  JsonMap doc,
  int from,
  int to,
  String Function(String) newId,
) {
  final audio = _tracks(doc).where((t) => t['type'] == 'audio').toList();
  for (final t in audio) {
    if (!_items(t)
        .any((c) => (c['startFl']! as int) < to && fakeEndOf(c) > from)) {
      return t;
    }
  }
  if (audio.length >= _maxAudioTracks) {
    _fail('track_limit', AcError.invalidState);
  }
  final t = <String, Object?>{
    'id': newId('t'),
    'type': 'audio',
    'items': <Object?>[],
  };
  (doc['tracks']! as List).add(t);
  return t;
}

void _put(JsonMap track, JsonMap clip) => _items(track)
  ..add(clip)
  ..sort((a, b) => (a['startFl']! as int).compareTo(b['startFl']! as int));

JsonMap _newClip(
  String id,
  Object? mediaId,
  int at,
  int length,
  String role, {
  int fadeIn = 0,
  int fadeOut = 0,
}) => {
  'id': id,
  'type': 'audio',
  'role': role,
  'mediaId': mediaId,
  'startFl': at,
  'srcInFl': 0,
  'srcOutFl': length,
  'speed': {'num': 1, 'den': 1, 'keepPitch': true},
  'audio': {
    'volume': 1.0,
    'muted': false,
    'detached': false,
    if (fadeIn > 0) 'fadeInFl': min(fadeIn, length),
    if (fadeOut > 0) 'fadeOutFl': min(fadeOut, max(0, length - fadeIn)),
  },
  'muteRegions': <Object?>[],
  'layout': null,
};

void _setFadeOut(JsonMap clip, int end) {
  final audio = clip['audio']! as Map;
  final want = fakeEndOf(clip) == end ? _fadeEnd : _fadeCut;
  audio['fadeOutFl'] = max(
    0,
    min(want, fakeDurOf(clip) - (audio['fadeInFl'] as int? ?? 0)),
  );
}

/// Runs `clip.set_role`, a `music.*` command or `voice.add` on [doc] and
/// returns the ids of new clips. [recording] finds a finished recording.
List<String> fakeAudioCommand(
  JsonMap doc,
  String cmd,
  JsonMap a,
  JsonMap result, {
  required String Function(String prefix) newId,
  required Recording? Function(Object? id) recording,
}) {
  switch (cmd) {
    case 'clip.set_role':
      final role = a['role'];
      if (!_roles.contains(role)) _fail('bad_role');
      var count = 0, skipped = 0;
      for (final id in a['clipIds']! as List) {
        final (_, c) = _clip(doc, id);
        if (c['type'] != 'audio') {
          skipped++;
          continue;
        }
        role == 'other' ? c.remove('role') : c['role'] = role;
        count++;
      }
      if (count == 0) _fail('not_audio');
      result.addAll({'count': count, 'skipped': skipped});
      return const [];

    case 'music.add':
      final at = a['atFl'];
      if (at is! int || at < 0) _fail('bad_arg:atFl');
      final media = [for (final id in a['mediaIds']! as List) _sound(doc, id)];
      if (media.isEmpty) _fail('bad_arg:mediaIds');
      final end = _mainEnd(doc);
      // Also without any video, or with next to nothing left of it.
      final open = end - at < _minClip;
      final parts = <(JsonMap, int, int)>[];
      var pos = at, skipped = 0, trimmed = 0;
      for (final m in media) {
        if (!open && end - pos < _minClip) {
          skipped++;
          continue;
        }
        var length = _length(m);
        if (!open && pos + length > end) {
          length = end - pos;
          trimmed++;
        }
        parts.add((m, pos, length));
        pos += length;
      }
      final track = _freeTrack(doc, at, pos, newId);
      final ids = <String>[];
      for (final (m, start, length) in parts) {
        final id = newId('c');
        final c = _newClip(
          id,
          m['id'],
          start,
          length,
          'music',
          fadeIn: _fadeIn,
        );
        _setFadeOut(c, end);
        _put(track, c);
        ids.add(id);
      }
      result.addAll({
        'clipIds': ids,
        'trackId': track['id'],
        'skipped': skipped,
        'trimmed': trimmed,
      });
      return ids;

    case 'music.fit_end':
      final end = _mainEnd(doc);
      if (end == 0) _fail('no_main_clip', AcError.invalidState);
      final (JsonMap, JsonMap) found;
      if (a['clipId'] case final id?) {
        found = _clip(doc, id);
        if (found.$2['type'] != 'audio') _fail('not_audio');
      } else {
        found =
            [
              for (final t in _tracks(doc))
                for (final c in _items(t))
                  if (c['role'] == 'music') (t, c),
            ].fold<(JsonMap, JsonMap)?>(
              null,
              (best, x) => best == null || fakeEndOf(x.$2) > fakeEndOf(best.$2)
                  ? x
                  : best,
            ) ??
            _fail('no_music', AcError.notFound);
      }
      final (track, c) = found;
      final start = c['startFl']! as int;
      if (start >= end) _fail('clip_too_short');
      var stop = end;
      for (final o in _items(track)) {
        final s = o['startFl']! as int;
        if (s > start) stop = min(stop, s);
      }
      final room = _length(_sound(doc, c['mediaId'])) - (c['srcInFl']! as int);
      final length = min(stop - start, fakeToLine(c, room));
      c['srcOutFl'] = (c['srcInFl']! as int) + fakeToSrc(c, length);
      _setFadeOut(c, end);
      result.addAll({
        'clipId': c['id'],
        'durationFl': fakeDurOf(c),
        'missingFl': end - fakeEndOf(c),
      });
      return const [];

    case 'music.replace':
      final (_, c) = _clip(doc, a['clipId']);
      if (c['type'] != 'audio') _fail('not_audio');
      final m = _sound(doc, a['mediaId']);
      c
        ..['mediaId'] = m['id']
        ..['srcOutFl'] = min(_length(m), fakeDurOf(c))
        ..['srcInFl'] = 0
        ..['speed'] = {'num': 1, 'den': 1, 'keepPitch': true};
      _setFadeOut(c, _mainEnd(doc));
      result.addAll({'clipId': c['id'], 'durationFl': fakeDurOf(c)});
      return const [];

    case 'voice.add':
      final r = recording(a['recordingId']);
      if (r == null) _fail('recording_not_found', AcError.notFound);
      final at = a['atFl'];
      if (at is! int || at < 0) _fail('bad_arg:atFl');
      final track = _freeTrack(doc, at, at + r.durationFl, newId);
      final mediaId = newId('m'), id = newId('c');
      final name = a['name'] as String? ?? r.id;
      (doc['media']! as List).add({
        'id': mediaId,
        'kind': 'audio',
        'name': name,
        'recordingId': r.id,
        'locator': {
          'relative': 'recordings/${r.id}.wav',
          'absolute': '$name.wav',
          'platformRef': null,
        },
        'fingerprint': 'fake:${r.id}',
        'probe': {
          'durationFl': r.durationFl,
          'audio': {'codec': 'pcm_s16le', 'channels': 1, 'sampleRate': 48000},
        },
        'status': 'online',
      });
      _put(track, _newClip(id, mediaId, at, r.durationFl, 'voice'));
      result.addAll({'clipId': id, 'mediaId': mediaId, 'trackId': track['id']});
      return [id];
  }
  _fail('fake:$cmd', AcError.notImplemented);
}

/// The made-up microphone of [FakeEngine]; tests change it.
class FakeMic {
  List<AudioInput> inputs = const [
    AudioInput(id: 'mic-1', name: 'Fake microphone', isDefault: true),
    AudioInput(id: 'mic-2', name: 'Fake headset', bluetooth: true),
  ];
  MicAccess access = MicAccess.granted;
  double peakDb = -18;

  /// Reason given by the next open, e.g. `mic_busy`.
  String? openError;

  /// How often a microphone was opened, and with which device.
  int openCount = 0;
  String? device;
  FakeRecorder? recorder;

  bool get isOpen => recorder != null;

  /// Ends the running recording as the engine would by itself.
  void stopBecause(RecordStop reason) => recorder?.end(reason);

  /// Unplugged, recording or not.
  void lose() => recorder?.lose();
}

class FakeRecorder {
  FakeRecorder(this.id, this.project);

  static const _tick = Duration(milliseconds: 50);

  final int id;
  final ProjectHandle project;
  RecorderState state = RecorderState.metering;
  RecordStop reason = RecordStop.user;
  int elapsedFl = 0;
  int atFl = 0;
  bool playProject = false;
  int _maxFl = 0;
  Timer? _timer;

  void start(int at, int maxFl, {required bool withProject}) {
    if (state == RecorderState.recording) {
      _fail('recording', AcError.invalidState);
    }
    atFl = at;
    playProject = withProject;
    _maxFl = maxFl;
    elapsedFl = 0;
    reason = RecordStop.user;
    state = RecorderState.recording;
    pending = true;
    _timer = Timer.periodic(_tick, (_) {
      elapsedFl += Flicks.perSecond ~/ 20;
      if (_maxFl > 0 && elapsedFl >= _maxFl) {
        elapsedFl = _maxFl;
        end(RecordStop.maxLength);
      }
    });
  }

  /// The recording was not taken yet.
  bool pending = false;

  void lose() {
    if (state == RecorderState.recording) return end(RecordStop.micLost);
    state = RecorderState.stopped;
    reason = RecordStop.micLost;
  }

  void end(RecordStop why) {
    if (state != RecorderState.recording) return;
    _timer?.cancel();
    state = RecorderState.stopped;
    reason = why;
  }

  void close() => _timer?.cancel();
}
