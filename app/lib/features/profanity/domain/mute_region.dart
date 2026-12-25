// Part of a clip whose sound is replaced, silenced or lowered (F-051).

/// `sound` | `mute` | `reduce`, and how loud.
class MuteStyle {
  const MuteStyle({
    this.mode = 'sound',
    this.sound = 'piu',
    this.levelDb = -18,
    this.percent = 10,
  });

  factory MuteStyle.fromJson(Map<Object?, Object?> j) => MuteStyle(
    mode: j['mode'] as String? ?? 'sound',
    sound: j['sound'] as String? ?? 'piu',
    levelDb: (j['levelDb'] as num?)?.toDouble() ?? -18,
    percent: (j['percent'] as num?)?.toDouble() ?? 10,
  );

  static const sounds = ['piu', 'horn', 'duck', 'boing', 'beep'];

  final String mode;
  final String sound;

  /// Peak of the replacement sound, -40..-6 dBFS.
  final double levelDb;

  /// Volume left with `reduce`, 0..50.
  final double percent;

  Map<String, Object?> toJson() => {
    'mode': mode,
    'sound': sound,
    'levelDb': levelDb,
    'percent': percent,
  };

  MuteStyle copyWith({
    String? mode,
    String? sound,
    double? levelDb,
    double? percent,
  }) => MuteStyle(
    mode: mode ?? this.mode,
    sound: sound ?? this.sound,
    levelDb: levelDb ?? this.levelDb,
    percent: percent ?? this.percent,
  );
}

class MuteRegion {
  const MuteRegion({
    required this.id,
    required this.srcStartFl,
    required this.srcEndFl,
    this.style = const MuteStyle(),
    this.count = 1,
    this.label = '',
    this.auto = false,
    this.estimated = false,
    this.isMusic = false,
    this.fadeFl = 0,
    this.musicClipId,
  });

  factory MuteRegion.fromJson(Map<Object?, Object?> j) => MuteRegion(
    id: j['id']! as String,
    srcStartFl: j['srcStartFl']! as int,
    srcEndFl: j['srcEndFl']! as int,
    style: MuteStyle.fromJson(j),
    count: j['count'] as int? ?? 1,
    label: j['label'] as String? ?? '',
    auto: j['source'] == 'auto',
    estimated: j['estimated'] == true,
    isMusic: j['purpose'] == 'music',
    fadeFl: j['fadeFl'] as int? ?? 0,
    musicClipId: j['musicClipId'] as String?,
  );

  static List<MuteRegion> listFrom(Object? json) => [
    if (json is List)
      for (final r in json)
        if (r is Map && r['id'] is String && r['srcStartFl'] is int)
          MuteRegion.fromJson(r),
  ];

  final String id;

  /// Source time, so it follows the clip.
  final int srcStartFl;
  final int srcEndFl;
  final MuteStyle style;

  /// Syllables = replacement sounds.
  final int count;
  final String label;

  /// Found by a scan, not made by hand.
  final bool auto;

  /// The bounds are not sure: worth a listen.
  final bool estimated;

  /// Made because of the music there (F-055), not of a word.
  final bool isMusic;

  /// Music only: fades of the clip's sound, on the timeline, outside both
  /// edges.
  final int fadeFl;

  /// The clip put in place of the music; it may be gone.
  final String? musicClipId;
}

/// A forbidden word heard by a scan (F-053).
class BadWord {
  BadWord(this.json);

  /// As the engine gave it.
  final Map<String, Object?> json;

  String get clipId => json['clipId']! as String;
  int get srcStartFl => json['srcStartFl']! as int;
  int get srcEndFl => json['srcEndFl']! as int;
  String get text => json['text']! as String;
  String get entry => json['entry'] as String? ?? '';

  /// '' | `risky` (often a normal word) | `literal` (meant literally).
  String get reason => json['reason'] as String? ?? '';
  bool get selected => json['selected'] == true;
  bool get estimated => json['estimated'] == true;

  /// Only heard by the second pass, which listens for forbidden words.
  bool get hinted => json['hinted'] == true;

  /// The user left it out after an earlier scan.
  bool get skipped => json['skipped'] == true;
  String get before => json['before'] as String? ?? '';
  String get after => json['after'] as String? ?? '';

  Map<String, Object?> toRegion() => {
    'clipId': clipId,
    'srcStartFl': srcStartFl,
    'srcEndFl': srcEndFl,
    'syllables': json['syllables'],
    'label': entry,
    'estimated': estimated,
    'source': 'auto',
  };
}
