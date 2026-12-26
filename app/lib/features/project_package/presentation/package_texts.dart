// Package errors as sentences (F-073 6, flow 5); the engine's codes stay in
// the log.

import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/media_ranges.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../application/package_job.dart';

String _reason(EngineException e) => (e.message ?? '').split(':').first.trim();

bool isVerifyMismatch(EngineException e) => _reason(e) == 'verify_mismatch';

String packageExportError(AppLocalizations l, EngineException e) {
  switch (_reason(e)) {
    case packageSaveFailed:
      return l.pkgErrSave;
    case partialMediaRange:
      return l.pkgPartial;
    case 'source_changed':
      return l.pkgErrChanged;
    case 'verify_mismatch':
      final path = e.data?['path'];
      final entries = e.data?['entries'];
      return [
        l.pkgErrVerify(path is String ? fileNameOf(path) : ''),
        if (entries is List && entries.isNotEmpty)
          l.pkgErrVerifyParts(someNames([for (final x in entries) '$x'])),
      ].join('\n');
  }
  return switch (e.error) {
    AcError.diskFull => l.pkgErrDisk,
    AcError.fileTooLarge => l.pkgErrTooLarge,
    AcError.io || AcError.notFound => l.pkgErrWrite,
    AcError.mediaOffline => l.pkgErrOffline,
    AcError.invalidArgument => l.pkgErrName,
    AcError.busy => l.pkgBusy,
    AcError.corruptFile || AcError.versionTooNew => l.pkgErrProject,
    AcError.notImplemented => l.pkgNeedUpdate,
    _ => l.pkgErrOther,
  };
}

/// Why the size could not be worked out: the place, or the project.
String packageEstimateError(AppLocalizations l, EngineException e) =>
    switch (e.error) {
      AcError.notImplemented => l.pkgNeedUpdate,
      AcError.corruptFile || AcError.versionTooNew => l.pkgErrProject,
      _ => l.pkgErrPlace,
    };

/// For both the check of a package and the import itself.
String packageImportError(AppLocalizations l, EngineException e) {
  final writer = e.data?['writer'];
  final version = writer is Map ? writer['app'] : null;
  return switch (e.error) {
    AcError.unsupportedFormat => l.pkgNotPackage,
    AcError.versionTooNew => [
      l.pkgTooNew,
      if (version is String && version.isNotEmpty) l.pkgTooNewFrom(version),
    ].join(' '),
    AcError.corruptFile => l.pkgDamaged,
    AcError.diskFull => l.pkgErrImportDisk,
    AcError.io => l.pkgErrImportRead,
    AcError.notFound => l.pkgReadError,
    AcError.busy => l.pkgBusy,
    AcError.notImplemented => l.pkgNeedUpdate,
    _ => l.pkgErrOther,
  };
}

/// The first three names, then "…".
String someNames(List<String> names) =>
    names.take(3).join(', ') + (names.length > 3 ? '…' : '');

int clipsOf(List<PackageMedia> media) =>
    media.fold(0, (n, m) => n + m.clipCount);

String fileNameOf(String path) => p.basename(path.replaceAll(r'\', '/'));

String platformName(String s) => switch (s) {
  'windows' => 'Windows',
  'macos' => 'macOS',
  'ios' => 'iOS',
  'android' => 'Android',
  _ => s,
};
