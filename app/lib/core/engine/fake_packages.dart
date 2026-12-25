// Project packages of the fake engine (F-073): a small JSON file stands for
// the package, and every way a real one can go wrong can be asked for.

import 'dart:convert';
import 'dart:io';

import 'engine_api.dart';

const _gb = 1000 * 1000 * 1000;

/// What happens to the next packages; set by tests.
class FakePackages {
  /// False plays an engine from before ABI 0.12.
  bool supported = true;

  /// Time of one of the [steps] of a task.
  Duration step = const Duration(milliseconds: 100);
  static const steps = 10;

  /// Made-up size of each media file.
  int bytesPerMedia = _gb;
  int freeBytes = 120 * _gb;

  /// Largest file of the drive, null = no limit.
  int? maxFileBytes;

  /// Names of media files that are not on this machine.
  Set<String> missing = {};
  List<String> systemFonts = [];

  /// Fails the next export or import halfway.
  EngineException? failNext;

  /// Fails the next inspection.
  EngineException? inspectError;

  /// The next thorough check finds a damaged entry.
  bool verifyMismatch = false;

  /// Names of media files damaged in the packages that are read.
  Set<String> damaged = {};
  List<String> missingFonts = [];
  List<String> unsupported = [];
  bool truncated = false;

  /// A project could not be read: nothing is known to be unused.
  bool ownedIncomplete = false;

  // What the app asked for.
  final exports = <(String, PackageExportRequest)>[];
  final imports = <({String locator, String? name})>[];
  final deletedMedia = <String>[];
  final finished = <bool>[];

  /// Imports waiting for an answer.
  final staging = <String, FakeStaging>{};

  static String nameOf(Map<Object?, Object?> media) {
    final locator = media['locator'];
    final path = locator is Map ? locator['absolute'] : locator;
    return '$path'.replaceAll(r'\', '/').split('/').last;
  }

  static int clipsOf(JsonMap doc, Object? mediaId) => [
    for (final t in (doc['tracks'] as List? ?? const []).cast<Map>())
      for (final c in (t['items'] as List? ?? const []).cast<Map>())
        if (c['mediaId'] == mediaId) c,
  ].length;

  static List<Map<Object?, Object?>> mediaOf(JsonMap doc) =>
      (doc['media'] as List? ?? const []).cast();

  JsonMap _mediaJson(JsonMap doc, Map<Object?, Object?> m) => {
    'mediaId': m['id'],
    'name': nameOf(m),
    'clipCount': clipsOf(doc, m['id']),
  };

  List<JsonMap> missingIn(JsonMap doc) => [
    for (final m in mediaOf(doc))
      if (missing.contains(nameOf(m))) _mediaJson(doc, m),
  ];

  List<JsonMap> damagedIn(JsonMap doc) => [
    for (final m in mediaOf(doc))
      if (damaged.contains(nameOf(m))) _mediaJson(doc, m),
  ];

  int sizeOf(JsonMap doc) =>
      20000 +
      bytesPerMedia *
          mediaOf(doc).where((m) => !missing.contains(nameOf(m))).length;

  JsonMap estimate(JsonMap doc, String? destination) {
    final bytes = sizeOf(doc);
    var clips = 0;
    for (final t in (doc['tracks'] as List).cast<Map>()) {
      clips += (t['items'] as List).length;
    }
    return {
      'project': {
        'name': doc['name'],
        'mediaCount': mediaOf(doc).length,
        'clipCount': clips,
        'missingMedia': missingIn(doc),
        'systemFonts': systemFonts,
        'mediaBytes': bytes - 20000,
      },
      'partialMedia': false,
      'kinds': {
        'full': {'bytes': bytes, 'confidence': 'high'},
      },
      if (destination != null)
        'destination': {
          'freeBytes': freeBytes,
          'fsType': maxFileBytes == null ? 'ntfs' : 'fat32',
          'maxFileBytes': maxFileBytes,
          'seekable': true,
          'fits': {'full': freeBytes >= bytes * 1.05},
          'fileTooLarge': {
            'full': maxFileBytes != null && bytes > maxFileBytes!,
          },
        },
    };
  }

  /// `name.acpkg`, `name (2).acpkg`...: an existing file is never replaced.
  static String freePath(String path) {
    if (!File(path).existsSync()) return path;
    final dot = path.lastIndexOf('.');
    for (var i = 2; ; i++) {
      final next = '${path.substring(0, dot)} ($i)${path.substring(dot)}';
      if (!File(next).existsSync()) return next;
    }
  }

  /// Content of a package file.
  static String pack(JsonMap doc, int bytes) => jsonEncode({
    'format': 'autocut.package.fake',
    'writer': {'app': '0.1.0', 'engine': 'fake', 'platform': 'windows'},
    'createdAt': DateTime.now().toUtc().toIso8601String(),
    'bytes': bytes,
    'project': doc,
  });

  static const notAPackage = EngineException(
    AcError.unsupportedFormat,
    'not_a_package',
  );

  static JsonMap unpack(String locator) {
    try {
      final j = jsonDecode(File(locator).readAsStringSync());
      if (j is Map && j['format'] == 'autocut.package.fake') return j.cast();
    } on FormatException {
      // Not one.
    } on FileSystemException {
      throw const EngineException(AcError.io, 'open_failed');
    }
    throw notAPackage;
  }
}

/// An import whose damaged media wait for an answer.
class FakeStaging {
  const FakeStaging(this.package, this.projectsDir, this.name);

  final JsonMap package;
  final String projectsDir;
  final String? name;
}
