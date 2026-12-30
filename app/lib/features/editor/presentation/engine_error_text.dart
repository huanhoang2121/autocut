// Maps engine error codes (`ac_last_error_message` "<code>: …", engine-api
// 6.2) to Vietnamese/English UI text.

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/media_ranges.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../domain/subclip.dart';

/// [subclips] turns the child-clip id of an overlap into its code.
String engineErrorText(
  AppLocalizations l,
  EngineException e, {
  List<Subclip>? subclips,
}) {
  if (e.error == AcError.notImplemented) return l.errNotImplemented;
  if (e.error == AcError.modelMissing) {
    return e.message?.startsWith('unsupported_platform') ?? false
        ? l.capUnsupported
        : l.capModelMissing(e.message ?? '');
  }
  if (e.error == AcError.projectLocked) return l.errProjectLocked;
  final parts = (e.message ?? '').split(':');
  final code = parts.first.trim();
  final detail = parts.length > 1 ? parts[1].trim() : '';
  return switch (code) {
    'clip_too_short' || 'min_duration' => l.errClipTooShort,
    'no_clip_at_time' || 'outside_clip' => l.errNoClipAtPlayhead,
    'no_audio' => l.errNoAudio,
    'no_speed' => l.errNoSpeed,
    'speed_out_of_range' => l.speedRange,
    'not_main_track' || 'bad_background' => l.errBadBackground,
    'media_not_found' => l.errMediaNotFound,
    partialMediaRange => l.partialMediaLimit,
    'already_detached' => l.errAlreadyDetached,
    'empty_text' => l.titleEmpty,
    'text_too_long' => l.errTextTooLong,
    'track_limit' => l.errTrackLimit,
    'layer_limit' => l.errLayerLimit,
    'not_text' => l.errNotText,
    'not_visual' => l.errNotVisual,
    'not_overlay' => l.errNotOverlay,
    'media_no_video' => l.layerSoundOnly,
    'not_image' => l.errNotImage,
    'bad_value' => l.errBadValue,
    'no_music' => l.errNoMusic,
    'no_main_clip' => l.errNoMainClip,
    'not_audio' || 'bad_role' => l.errNotAudio,
    'music_banned' => l.errMusicBanned,
    'recording_not_found' => l.errRecordingGone,
    'no_output' => l.errNoOutput,
    'recording_in_use' => l.errRecordingInUse,
    'too_short' => l.voiceTooShort,
    'mic_denied' => l.voiceDenied,
    'mic_busy' => l.voiceMicBusy,
    'no_mic' => l.voiceNoMic,
    'font_not_found' => l.errFontNotFound,
    'crop_too_small' => l.errCropTooSmall,
    'subclip_overlap' => l.subclipOverlap(
      subclips?.where((s) => s.id == detail).firstOrNull?.code ?? '',
    ),
    'asr_running' => l.capBusy,
    'caption_overlap' => l.capOverlap,
    'not_adjacent' => l.capNotAdjacent,
    'bad_srt' => l.capSrtBad,
    'bad_entry' => l.badEntryBad,
    'duplicate_entry' => l.badEntryTwice,
    'empty_wordlist' => l.badListEmpty,
    'region_too_short' => l.muteTooShort,
    'region_not_found' => l.errRegionGone,
    'bad_mode' => l.errNoSoundMode,
    'not_music_region' => l.errNotMusicRegion,
    'no_region_music' => l.errNoRegionMusic,
    'too_short_to_loop' => l.errTooShortToLoop,
    'loop_needs_music' => l.errLoopNeedsMusic,
    'scenes_outdated' => l.errAvolOutdated,
    'auto_volume_running' => l.errAvolRunning,
    'bad_gain' => l.errBadGain,
    'point_not_found' => l.errPointGone,
    'no_keyframes' => l.errNoKeyframes,
    'subclip_too_short' => l.subclipTooShort,
    'part_too_short' => l.partTooShort,
    'has_subclips' => l.partHasSubclips,
    'subclip_limit' => l.subclipLimit,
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
