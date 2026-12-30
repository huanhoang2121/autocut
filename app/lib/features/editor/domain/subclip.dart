// Child clips (F-074): ranges of the timeline exported as files of their
// own. Read model of the engine's `subclips` view (engine-api.md 6.8).

import '../../../core/engine/engine_api.dart';

enum SubclipStatus {
  never,
  exported,
  modified,
  failed;

  static SubclipStatus parse(String? s) =>
      values.where((v) => v.name == s).firstOrNull ?? never;
}

/// Something the user may want to look at; never blocks the export.
enum SubclipFlag { noTitle, longTitle, fontReplaced, tooShort }

class Subclip {
  const Subclip({
    required this.id,
    required this.startFl,
    required this.endFl,
    required this.code,
    required this.number,
    this.title,
    this.titleText = '',
    this.part = false,
    this.codeLocked = false,
    this.status = SubclipStatus.never,
    this.modified = false,
    this.contentHash = '',
    this.titleClipId,
    this.tooShort = false,
    this.lastFile,
    this.lastVersion = 0,
    this.exportedAt,
    this.error,
  });

  factory Subclip.fromJson(Map<Object?, Object?> j) {
    final last = j['lastExport'];
    return Subclip(
      id: j['id']! as String,
      startFl: j['startFl']! as int,
      endFl: j['endFl']! as int,
      code: j['code'] as String? ?? '',
      number: j['number'] as int? ?? 0,
      title: j['title'] as String?,
      titleText: j['titleText'] as String? ?? '',
      part: j['part'] == true,
      codeLocked: j['codeLocked'] == true,
      status: SubclipStatus.parse(j['status'] as String?),
      modified: j['modified'] == true,
      contentHash: j['contentHash'] as String? ?? '',
      titleClipId: j['titleClipId'] as String?,
      tooShort: j['tooShort'] == true,
      lastFile: last is Map ? last['file'] as String? : null,
      lastVersion: last is Map ? last['version'] as int? ?? 1 : 0,
      exportedAt: last is Map
          ? DateTime.tryParse(last['at'] as String? ?? '')?.toLocal()
          : null,
      error: j['error'] as String?,
    );
  }

  static List<Subclip> listFrom(JsonMap doc) => [
    for (final s in (doc['subclips'] as List? ?? const []).cast<Map>())
      Subclip.fromJson(s),
  ];

  final String id;
  final int startFl;
  final int endFl;

  /// `HL01`: fixed once [codeLocked] (after the first export), else it
  /// follows the order on the timeline.
  final String code;
  final int number;
  final bool codeLocked;

  /// Typed by the user; null = follows the title text on the picture.
  final String? title;

  /// Title to show and to use in file names; empty = none yet.
  final String titleText;

  /// Part of a long talkshow (F-063 14): the parts follow each other without
  /// a gap over the whole timeline, and [code] is just `01`, `02`…
  final bool part;
  final SubclipStatus status;

  /// Picture or sound changed since the last good export (also known when
  /// [status] is failed).
  final bool modified;
  final String contentHash;

  /// Text clip holding the title on the picture.
  final String? titleClipId;
  final bool tooShort;

  /// File name of the last good export.
  final String? lastFile;
  final int lastVersion;
  final DateTime? exportedAt;

  /// Why the last export failed: engine error code, `cancelled`,
  /// `name_taken` or `media_offline`.
  final String? error;

  int get durationFl => endFl - startFl;

  /// Picked by default in the export list (F-074 item 9).
  bool get needsExport => status != SubclipStatus.exported;

  /// [code] as shown: `HL01`, or `_01` for a part.
  String get shownCode => part ? '_$code' : code;

  String get label => titleText.isEmpty ? code : titleText;
}

/// Project options for child clips (engine `highlight` object).
class HighlightOptions {
  const HighlightOptions({
    this.startNumber = 1,
    this.nameTemplate,
    this.liveDate,
    this.createdAt,
  });

  factory HighlightOptions.fromJson(JsonMap doc) {
    final h = doc['highlight'];
    final map = h is Map ? h : const <Object?, Object?>{};
    return HighlightOptions(
      startNumber: map['startNumber'] as int? ?? 1,
      nameTemplate: map['nameTemplate'] as String?,
      liveDate: map['liveDate'] as String?,
      createdAt: DateTime.tryParse(doc['createdAt'] as String? ?? ''),
    );
  }

  final int startNumber;

  /// Null = [defaultNameTemplate].
  final String? nameTemplate;

  /// `MMDDYYYY`; null = the day the project was created.
  final String? liveDate;
  final DateTime? createdAt;
}
