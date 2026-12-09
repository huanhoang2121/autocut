// Platform file/photo pickers for media import (F-002 1). The rest of the
// app only sees locators (path or platform URI) through [MediaPicker], so
// tests can swap in a fake.

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where to pick from. Desktop only has [files].
enum MediaSource {
  /// iOS/Android photo & video library (PHPicker / Android photo picker).
  library,

  /// System file picker / file dialog.
  files,
}

/// The user (or the OS) refused access to the photo library.
class MediaPermissionDenied implements Exception {
  const MediaPermissionDenied([this.detail]);
  final String? detail;

  @override
  String toString() => 'MediaPermissionDenied($detail)';
}

abstract interface class MediaPicker {
  /// Sources offered on this platform, in menu order.
  List<MediaSource> get sources;

  /// Returns the picked locators in the order the picker returned them
  /// (empty when cancelled). Throws [MediaPermissionDenied].
  Future<List<String>> pick(MediaSource source);
}

class PlatformMediaPicker implements MediaPicker {
  const PlatformMediaPicker();

  static bool get _mobile =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android;

  @override
  List<MediaSource> get sources => _mobile
      ? const [MediaSource.library, MediaSource.files]
      : const [MediaSource.files];

  @override
  Future<List<String>> pick(MediaSource source) async {
    try {
      final files = await FilePicker.pickFiles(
        // The library picker returns photos and videos; music comes from
        // the Files picker. Desktop shows every file so unsupported ones
        // are reported with a reason instead of being hidden (F-002 5).
        type: source == MediaSource.library ? FileType.media : FileType.any,
        darwinOptions: const DarwinOptions(
          // Avoid transcoding HEVC/HDR from the iOS library.
          assetRepresentationMode: DarwinAssetRepresentationMode.current,
        ),
      );
      return [
        for (final f in files)
          // Android SAF / iOS photo picks may have no file path: hand the
          // engine the URI (resolved through platform_open_fn).
          f.path ?? f.uri.toString(),
      ];
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('permission') ||
          code.contains('denied') ||
          code.contains('access')) {
        throw MediaPermissionDenied(e.message);
      }
      rethrow;
    }
  }
}

final mediaPickerProvider = Provider<MediaPicker>(
  (ref) => const PlatformMediaPicker(),
);
