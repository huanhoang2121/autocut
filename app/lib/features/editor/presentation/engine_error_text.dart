// Maps engine error codes (`ac_last_error_message` "<code>: …", engine-api
// 6.2) to Vietnamese/English UI text.

import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';

String engineErrorText(AppLocalizations l, EngineException e) {
  if (e.error == AcError.notImplemented) return l.errNotImplemented;
  if (e.error == AcError.projectLocked) return l.errProjectLocked;
  final code = (e.message ?? '').split(':').first.trim();
  return switch (code) {
    'clip_too_short' || 'min_duration' => l.errClipTooShort,
    'no_clip_at_time' || 'outside_clip' => l.errNoClipAtPlayhead,
    'no_audio' => l.errNoAudio,
    'already_detached' => l.errAlreadyDetached,
    'empty_text' => l.titleEmpty,
    'text_too_long' => l.errTextTooLong,
    'track_limit' => l.errTrackLimit,
    'font_not_found' => l.errFontNotFound,
    'crop_too_small' => l.errCropTooSmall,
    _ => l.actionFailed(code.isEmpty ? e.error.wireName : code),
  };
}

/// Short reason for a file that failed to import (F-002 5).
String importErrorText(AppLocalizations l, AcError error) => switch (error) {
  AcError.unsupportedFormat => l.importErrUnsupported,
  AcError.corruptFile => l.importErrCorrupt,
  AcError.drmProtected => l.importErrDrm,
  AcError.notFound => l.importErrNotFound,
  // Engine built without FFmpeg (AC_WITH_FFMPEG=OFF) cannot read media yet.
  AcError.notImplemented => l.importErrNotImplemented,
  _ => l.importErrRead,
};
