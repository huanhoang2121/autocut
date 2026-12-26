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

  /// The project holds only parts of its media: a package of this kind
  /// cannot be made.
  partialMedia,

  /// The same, but the chosen kind only takes what is there.
  partialKept,

  /// Files that go in whole although only their used parts were asked for.
  wholeMedia,

  /// Fonts of this machine that stay behind.
  systemFonts,
  projectOpen;

  bool get blocks =>
      this == diskLow || this == fileTooLarge || this == partialMedia;
}

/// The kind to export: the one [chosen], unless it cannot be made. Full is
/// always the first choice (F-073 7b).
PackageKind packageKindFor(PackageEstimate? e, PackageKind? chosen) {
  final kind = chosen ?? PackageKind.full;
  if (e == null || e.bytes.isEmpty || e.bytes.containsKey(kind)) return kind;
  return e.bytes.keys.first;
}

/// A smaller kind that fits where [kind] does not; null = none.
PackageKind? packageKindThatFits(PackageEstimate e, PackageKind kind) {
  const other = PackageKind.usedRanges;
  final to = e.destination;
  return kind != other &&
          e.bytes.containsKey(other) &&
          to != null &&
          to.fits.contains(other) &&
          !to.tooLarge.contains(other)
      ? other
      : null;
}

/// Room asked for: the package and 5% more.
int bytesWithReserve(int bytes) => (bytes * 1.05).ceil();

List<PackageCheckKind> checkPackageExport(
  PackageEstimate e,
  PackageKind kind, {
  required bool projectOpen,
}) {
  final to = e.destination;
  final made = e.bytes.containsKey(kind);
  return [
    if (!made)
      PackageCheckKind.partialMedia
    else if (e.partialMedia)
      PackageCheckKind.partialKept,
    if (to != null && made)
      if (to.tooLarge.contains(kind))
        PackageCheckKind.fileTooLarge
      else if (!to.fits.contains(kind))
        PackageCheckKind.diskLow
      else
        PackageCheckKind.diskOk,
    if (e.missingMedia.isNotEmpty) PackageCheckKind.missingMedia,
    if (kind == PackageKind.usedRanges && e.wholeMedia.isNotEmpty)
      PackageCheckKind.wholeMedia,
    if (e.systemFonts.isNotEmpty) PackageCheckKind.systemFonts,
    if (projectOpen) PackageCheckKind.projectOpen,
  ];
}
