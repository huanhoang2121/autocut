// Sound in and out next to the project: listening to a file and recording
// the microphone (docs/03-architecture/m2-music-voice.md 3 and 4).

/// State of `ac_audition_get`.
class AuditionState {
  const AuditionState({
    this.playing = false,
    this.positionFl = 0,
    this.durationFl = 0,
    this.error,
  });

  factory AuditionState.fromJson(Map<String, Object?> j) => AuditionState(
    playing: j['playing'] == true,
    positionFl: (j['positionFl'] as num?)?.toInt() ?? 0,
    durationFl: (j['durationFl'] as num?)?.toInt() ?? 0,
    error: j['error'] as String?,
  );

  /// `no_audio` or `no_output` when the file cannot be played.
  final String? error;
  final bool playing;
  final int positionFl;
  final int durationFl;
}

class AudioInput {
  const AudioInput({
    required this.id,
    required this.name,
    this.isDefault = false,
    this.bluetooth = false,
  });

  factory AudioInput.fromJson(Map<Object?, Object?> j) => AudioInput(
    id: j['id'] as String? ?? '',
    name: j['name'] as String? ?? '',
    isDefault: j['isDefault'] == true,
    bluetooth: j['bluetooth'] == true,
  );

  final String id;
  final String name;
  final bool isDefault;
  final bool bluetooth;

  @override
  bool operator ==(Object other) =>
      other is AudioInput &&
      other.id == id &&
      other.name == name &&
      other.isDefault == isDefault &&
      other.bluetooth == bluetooth;

  @override
  int get hashCode => Object.hash(id, name, isDefault, bluetooth);
}

enum MicAccess { granted, denied, unknown }

/// `ac_audio_inputs`: never opens a microphone.
class AudioInputs {
  const AudioInputs({this.inputs = const [], this.access = MicAccess.unknown});

  factory AudioInputs.fromJson(Map<String, Object?> j) => AudioInputs(
    inputs: [
      for (final i in (j['inputs'] as List? ?? const []))
        AudioInput.fromJson(i as Map),
    ],
    access: MicAccess.values.asNameMap()[j['access']] ?? MicAccess.unknown,
  );

  final List<AudioInput> inputs;
  final MicAccess access;
}

enum RecorderState {
  metering,
  recording,
  stopped;

  static RecorderState fromCode(int c) =>
      c >= 0 && c < values.length ? values[c] : stopped;
}

/// Why a recording ended.
enum RecordStop {
  user,
  maxLength,
  micLost,
  diskFull,
  writeError;

  static RecordStop fromCode(int c) =>
      c >= 0 && c < values.length ? values[c] : writeError;
}

/// `ac_recorder_status`.
class RecorderStatus {
  const RecorderStatus({
    required this.state,
    this.elapsedFl = 0,
    this.peakDb = -120,
    this.reason = RecordStop.user,
  });

  final RecorderState state;
  final int elapsedFl;

  /// Peak since the last call, dBFS.
  final double peakDb;
  final RecordStop reason;
}

/// A finished recording, in the project folder but not on the timeline.
class Recording {
  const Recording({
    required this.id,
    required this.atFl,
    required this.durationFl,
    this.peakDb,
    this.reason = RecordStop.user,
  });

  factory Recording.fromJson(Map<Object?, Object?> j) => Recording(
    id: j['recordingId']! as String,
    atFl: (j['atFl'] as num?)?.toInt() ?? 0,
    durationFl: (j['durationFl'] as num?)?.toInt() ?? 0,
    peakDb: (j['peakDb'] as num?)?.toDouble(),
    reason: switch (j['reason']) {
      final num n => RecordStop.fromCode(n.toInt()),
      _ => RecordStop.user,
    },
  );

  final String id;
  final int atFl;
  final int durationFl;

  /// Null when unknown (recovered recordings).
  final double? peakDb;
  final RecordStop reason;
}

/// Part of a file whose sound is taken out (`ac_audio_extract_start`,
/// m2-music-regions.md 3). Times are source time.
class AudioExtractRequest {
  const AudioExtractRequest({
    required this.locator,
    required this.startFl,
    required this.endFl,
    required this.outPath,
    this.fadeInFl = 0,
    this.fadeOutFl = 0,
  });

  final String locator;
  final int startFl;
  final int endFl;
  final int fadeInFl;
  final int fadeOutFl;

  /// Without an extension: the engine picks the format and adds it.
  final String outPath;

  Map<String, Object?> toJson() => {
    'locator': locator,
    'startFl': startFl,
    'endFl': endFl,
    'fadeInFl': fadeInFl,
    'fadeOutFl': fadeOutFl,
    'outPath': outPath,
  };
}

/// Where the picture and the sound of a joined file end; 0 = there is none.
class RemuxResult {
  const RemuxResult({
    required this.path,
    required this.bytes,
    required this.durationFl,
    required this.videoFl,
    required this.audioFl,
  });

  factory RemuxResult.fromJson(Map<String, Object?> j) => RemuxResult(
    path: j['path']! as String,
    bytes: (j['bytes']! as num).toInt(),
    durationFl: (j['durationFl']! as num).toInt(),
    videoFl: (j['videoFl']! as num).toInt(),
    audioFl: (j['audioFl']! as num).toInt(),
  );

  final String path;
  final int bytes;
  final int durationFl;
  final int videoFl;
  final int audioFl;
}

class ExtractedAudio {
  const ExtractedAudio({
    required this.path,
    required this.durationFl,
    required this.fingerprint,
    this.bytes = 0,
  });

  factory ExtractedAudio.fromJson(Map<String, Object?> j) => ExtractedAudio(
    path: j['path']! as String,
    durationFl: (j['durationFl']! as num).toInt(),
    fingerprint: j['fingerprint'] as String? ?? '',
    bytes: (j['bytes'] as num?)?.toInt() ?? 0,
  );

  final String path;
  final int durationFl;
  final String fingerprint;
  final int bytes;
}
