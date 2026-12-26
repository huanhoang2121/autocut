// Project packages `.acpkg` (F-073): requests and results of the
// `ac_package_*` tasks (m3-project-package.md, engine-api.md 13).

Map<String, Object?> _map(Object? v) =>
    (v as Map?)?.cast<String, Object?>() ?? const {};
int _int(Object? v) => (v as num?)?.toInt() ?? 0;
List<Map<String, Object?>> _maps(Object? v) => [
  for (final e in (v as List?) ?? const [])
    if (e is Map) e.cast<String, Object?>(),
];
List<String> _strings(Object? v) => [
  for (final e in (v as List?) ?? const [])
    if (e is String) e,
];

/// What a package holds: the whole media, or only the used parts (part 2).
enum PackageKind {
  full('full'),
  usedRanges('used_ranges');

  const PackageKind(this.wire);
  final String wire;

  static PackageKind fromWire(Object? s) => tryParse(s) ?? full;

  /// Null for a kind this app does not know.
  static PackageKind? tryParse(Object? s) =>
      values.where((k) => k.wire == s).firstOrNull;
}

/// A media file that is not there, or damaged inside a package.
class PackageMedia {
  const PackageMedia({
    required this.mediaId,
    required this.name,
    this.clipCount = 0,
    this.bytes = 0,
  });

  factory PackageMedia.fromJson(Map<String, Object?> j) => PackageMedia(
    mediaId: j['mediaId'] as String? ?? '',
    name: j['name'] as String? ?? '',
    clipCount: _int(j['clipCount']),
    bytes: _int(j['bytes']),
  );

  final String mediaId;
  final String name;
  final int clipCount;
  final int bytes;
}

/// Why a file goes into a "used parts only" package whole.
enum WholeMediaReason {
  /// The format does not tell where its parts are.
  noIndex('no_index'),

  /// Nearly all of it is used.
  mostlyUsed('mostly_used'),
  unsupported('unsupported');

  const WholeMediaReason(this.wire);
  final String wire;

  static WholeMediaReason fromWire(Object? s) =>
      values.firstWhere((r) => r.wire == s, orElse: () => unsupported);
}

class WholeMedia {
  const WholeMedia({
    required this.mediaId,
    required this.name,
    required this.reason,
  });

  factory WholeMedia.fromJson(Map<String, Object?> j) => WholeMedia(
    mediaId: j['mediaId'] as String? ?? '',
    name: j['name'] as String? ?? '',
    reason: WholeMediaReason.fromWire(j['reason']),
  );

  final String mediaId;
  final String name;
  final WholeMediaReason reason;
}

/// Where the package goes, as measured by the engine.
class PackageDestination {
  const PackageDestination({
    required this.freeBytes,
    required this.fits,
    required this.tooLarge,
    this.maxFileBytes,
  });

  factory PackageDestination.fromJson(Map<String, Object?> j) {
    Set<PackageKind> kinds(Object? v, bool want) => {
      for (final MapEntry(:key, :value) in _map(v).entries)
        if (value == want) ?PackageKind.tryParse(key),
    };
    return PackageDestination(
      freeBytes: (j['freeBytes'] as num?)?.toInt(),
      fits: {...PackageKind.values}..removeAll(kinds(j['fits'], false)),
      tooLarge: kinds(j['fileTooLarge'], true),
      maxFileBytes: (j['maxFileBytes'] as num?)?.toInt(),
    );
  }

  final int? freeBytes;

  /// Kinds with room for the package and 5% more.
  final Set<PackageKind> fits;

  /// Kinds over the largest file this drive can hold.
  final Set<PackageKind> tooLarge;
  final int? maxFileBytes;
}

/// `ac_package_export_estimate_start`.
class PackageEstimate {
  const PackageEstimate({
    required this.bytes,
    this.mediaCount = 0,
    this.clipCount = 0,
    this.missingMedia = const [],
    this.systemFonts = const [],
    this.partialMedia = false,
    this.wholeMedia = const [],
    this.destination,
  });

  factory PackageEstimate.fromJson(Map<String, Object?> j) {
    final project = _map(j['project']);
    final kinds = _map(j['kinds']);
    return PackageEstimate(
      bytes: {
        for (final kind in PackageKind.values)
          if (kinds[kind.wire] case final Map<Object?, Object?> m)
            kind: _int(m['bytes']),
      },
      mediaCount: _int(project['mediaCount']),
      clipCount: _int(project['clipCount']),
      missingMedia: [
        for (final m in _maps(project['missingMedia']))
          PackageMedia.fromJson(m),
      ],
      systemFonts: _strings(project['systemFonts']),
      partialMedia: j['partialMedia'] == true,
      wholeMedia: [
        for (final m in _maps(
          _map(kinds[PackageKind.usedRanges.wire])['wholeMedia'],
        ))
          WholeMedia.fromJson(m),
      ],
      destination: j['destination'] is Map
          ? PackageDestination.fromJson(_map(j['destination']))
          : null,
    );
  }

  /// Size by kind; a kind that is not here cannot be made.
  final Map<PackageKind, int> bytes;
  final int mediaCount;
  final int clipCount;
  final List<PackageMedia> missingMedia;

  /// Fonts of this machine the texts use; they do not go into the package.
  final List<String> systemFonts;

  /// The project itself has only parts of some media.
  final bool partialMedia;

  /// Files a [PackageKind.usedRanges] package still takes whole (pictures
  /// are not listed).
  final List<WholeMedia> wholeMedia;
  final PackageDestination? destination;
}

/// `ac_package_export_start`.
class PackageExportRequest {
  const PackageExportRequest({
    required this.outputPath,
    this.kind = PackageKind.full,
    this.acceptMissing = false,
    this.thorough = false,
    this.appVersion,
  });

  final String outputPath;
  final PackageKind kind;

  /// Go on without the files that are missing.
  final bool acceptMissing;

  /// "Kiểm kỹ": read the whole package again.
  final bool thorough;

  /// Shown by an app that is too old for the package.
  final String? appVersion;

  Map<String, Object?> toJson() => {
    'kind': kind.wire,
    'includeStems': false,
    'missingMedia': acceptMissing ? 'mark_missing' : 'fail',
    'uniqueName': true,
    'verify': thorough ? 'full' : 'structure',
    'appVersion': ?appVersion,
  };
}

enum PackageVerified {
  /// Quick check only.
  structure,
  full,

  /// The thorough check was cancelled; the package was kept.
  skipped,
}

class PackageExportResult {
  const PackageExportResult({
    required this.path,
    required this.bytes,
    this.verified = PackageVerified.structure,
    this.partialMedia = false,
  });

  factory PackageExportResult.fromJson(Map<String, Object?> j) =>
      PackageExportResult(
        path: j['path'] as String? ?? '',
        bytes: _int(j['bytes']),
        verified: PackageVerified.values.firstWhere(
          (v) => v.name == j['verified'],
          orElse: () => PackageVerified.structure,
        ),
        partialMedia: j['partialMedia'] == true,
      );

  final String path;
  final int bytes;
  final PackageVerified verified;

  /// Some media are not in it whole. False also for a "used parts only"
  /// package when every file had to be taken whole.
  final bool partialMedia;
}

/// `ac_package_inspect_start`: what is in a package, before anything is
/// written.
class PackageInspection {
  const PackageInspection({
    required this.projectName,
    this.kind = PackageKind.full,
    this.partialMedia = false,
    this.writerApp = '',
    this.writerPlatform = '',
    this.createdAt,
    this.mediaCount = 0,
    this.missingMedia = 0,
    this.packageBytes = 0,
    this.requiredBytes = 0,
    this.freeBytes,
    this.fits = true,
    this.existingProjects = const [],
    this.unsupportedFeatures = const [],
    this.truncated = false,
  });

  factory PackageInspection.fromJson(Map<String, Object?> j) {
    final writer = _map(j['writer']);
    return PackageInspection(
      projectName: _map(j['project'])['name'] as String? ?? '',
      kind: PackageKind.fromWire(j['kind']),
      partialMedia: j['partialMedia'] == true,
      writerApp: writer['app'] as String? ?? '',
      writerPlatform: writer['platform'] as String? ?? '',
      createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '')?.toLocal(),
      mediaCount: _int(j['mediaCount']),
      missingMedia: _int(j['missingMedia']),
      packageBytes: _int(j['packageBytes']),
      requiredBytes: _int(j['requiredBytes']),
      freeBytes: (j['freeBytes'] as num?)?.toInt(),
      fits: j['fits'] != false,
      existingProjects: [
        for (final e in _maps(j['existingProjects']))
          e['name'] as String? ?? '',
      ],
      unsupportedFeatures: _strings(j['unsupportedFeatures']),
      truncated: j['integrity'] == 'truncated',
    );
  }

  final String projectName;
  final PackageKind kind;
  final bool partialMedia;
  final String writerApp;
  final String writerPlatform;
  final DateTime? createdAt;
  final int mediaCount;

  /// Files the package was already made without.
  final int missingMedia;
  final int packageBytes;

  /// Without the media this machine already has.
  final int requiredBytes;
  final int? freeBytes;
  final bool fits;

  /// Names of the projects here that come from the same one.
  final List<String> existingProjects;
  final List<String> unsupportedFeatures;

  /// Part of the file is not there (copy not finished).
  final bool truncated;
}

/// `ac_package_import_start` / `ac_package_import_finish`: the new project,
/// or a question ([stagingId] is set) about [damaged] media.
class PackageImportResult {
  const PackageImportResult({
    this.projectDir = '',
    this.name = '',
    this.stagingId,
    this.damaged = const [],
    this.importedBytes = 0,
    this.reusedMedia = 0,
    this.missingMedia = const [],
    this.missingFonts = const [],
    this.packageBytes = 0,
    this.packageReleased = false,
    this.partialMedia = false,
  });

  factory PackageImportResult.fromJson(Map<String, Object?> j) =>
      PackageImportResult(
        projectDir: j['projectDir'] as String? ?? '',
        name: j['name'] as String? ?? '',
        stagingId: j['state'] == 'awaiting_confirmation'
            ? j['stagingId'] as String? ?? ''
            : null,
        damaged: [
          for (final m in _maps(j['damaged'])) PackageMedia.fromJson(m),
        ],
        importedBytes: _int(j['importedBytes']),
        reusedMedia: (j['reusedMedia'] as List?)?.length ?? 0,
        missingMedia: [
          for (final m in _maps(j['missingMedia'])) PackageMedia.fromJson(m),
        ],
        missingFonts: _strings(j['missingFonts']),
        packageBytes: _int(j['packageBytes']),
        packageReleased: j['packageReleased'] == true,
        partialMedia: j['partialMedia'] == true,
      );

  final String projectDir;
  final String name;
  final String? stagingId;
  final List<PackageMedia> damaged;
  final int importedBytes;

  /// Media this machine already had.
  final int reusedMedia;
  final List<PackageMedia> missingMedia;
  final List<String> missingFonts;
  final int packageBytes;

  /// The engine does not read the package any more: it may be deleted.
  final bool packageReleased;

  /// The new project has only parts of some media.
  final bool partialMedia;

  bool get awaiting => stagingId != null;
}

/// `ac_project_query_owned_media`: media of the app's store that only this
/// project uses.
class OwnedMedia {
  const OwnedMedia({this.bytes = 0, this.count = 0, this.complete = true});

  factory OwnedMedia.fromJson(Map<String, Object?> j) => OwnedMedia(
    bytes: _int(j['exclusiveBytes']),
    count: (j['items'] as List?)?.length ?? 0,
    complete: j['complete'] != false,
  );

  final int bytes;
  final int count;

  /// False when a project could not be read: it may use any of the media.
  final bool complete;

  bool get deletable => complete && count > 0;
}
