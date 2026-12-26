import '../../../core/engine/engine_api.dart';

/// One row of the project list (F-001 item 3), read from the project
/// summary only (never the full document).
class ProjectSummary {
  const ProjectSummary({
    required this.folder,
    required this.dir,
    required this.name,
    required this.aspect,
    required this.durationFl,
    required this.modifiedAt,
    this.creatorId,
    this.clipCount = 0,
    this.importedFrom,
    this.partialMedia = false,
    this.error,
  });

  /// Folder name under `projects/`; used as the route id.
  final String folder;
  final String dir;
  final String name;
  final ProjectAspect aspect;
  final int durationFl;
  final DateTime modifiedAt;
  final String? creatorId;
  final int clipCount;

  /// Set when the project came with a package (F-073).
  final ImportedFrom? importedFrom;

  /// Some of its media are only partly on this machine; gone once they are
  /// linked to the original files again.
  final bool partialMedia;

  /// Set when the summary could not be read (e.g. VERSION_TOO_NEW,
  /// CORRUPT_FILE); the card shows a locked/error state.
  final AcError? error;

  factory ProjectSummary.fromJson(String folder, String dir, JsonMap j) =>
      ProjectSummary(
        folder: folder,
        dir: dir,
        name: (j['name'] as String?) ?? folder,
        aspect:
            ProjectAspect.tryParse(j['aspect'] as String?) ??
            ProjectAspect.portrait,
        durationFl: (j['durationFl'] as int?) ?? 0,
        modifiedAt:
            DateTime.tryParse(j['modifiedAt'] as String? ?? '')?.toLocal() ??
            DateTime.fromMillisecondsSinceEpoch(0),
        creatorId: j['creatorId'] as String?,
        clipCount: (j['clipCount'] as int?) ?? 0,
        importedFrom: switch (j['importedFrom']) {
          final Map<Object?, Object?> m => ImportedFrom(
            at: DateTime.tryParse('${m['importedAt']}')?.toLocal(),
          ),
          _ => null,
        },
        partialMedia: j['partialMedia'] == true,
      );
}

/// The package a project came with.
class ImportedFrom {
  const ImportedFrom({this.at});

  final DateTime? at;
}
