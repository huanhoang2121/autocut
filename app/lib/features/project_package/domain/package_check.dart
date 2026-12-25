// What stands in the way of an export, and what is good to know (F-073 4).

import '../../../core/engine/engine_api.dart';

enum PackageCheckKind {
  /// Files are missing; the package is made without them.
  missingMedia,

  /// Room for the package and 5% more.
  diskOk,
  diskLow,

  /// The drive cannot hold a file of this size.
  fileTooLarge,

  /// The project holds only parts of its media: no full package.
  partialMedia,

  /// Fonts of this machine that stay behind.
  systemFonts,
  projectOpen;

  bool get blocks =>
      this == diskLow || this == fileTooLarge || this == partialMedia;
}

/// Room asked for: the package and 5% more.
int bytesWithReserve(int bytes) => (bytes * 1.05).ceil();

List<PackageCheckKind> checkPackageExport(
  PackageEstimate e,
  PackageKind kind, {
  required bool projectOpen,
}) {
  final to = e.destination;
  return [
    if (!e.bytes.containsKey(kind)) PackageCheckKind.partialMedia,
    if (to != null)
      if (to.tooLarge.contains(kind))
        PackageCheckKind.fileTooLarge
      else if (!to.fits.contains(kind))
        PackageCheckKind.diskLow
      else
        PackageCheckKind.diskOk,
    if (e.missingMedia.isNotEmpty) PackageCheckKind.missingMedia,
    if (e.systemFonts.isNotEmpty) PackageCheckKind.systemFonts,
    if (projectOpen) PackageCheckKind.projectOpen,
  ];
}
