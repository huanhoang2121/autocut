// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Autocut';

  @override
  String get navProjects => 'Projects';

  @override
  String get navDownloads => 'Downloads';

  @override
  String get navMyMusic => 'My music';

  @override
  String get navBannedWords => 'Banned words & learned data';

  @override
  String get navTalkshowAuto => 'Auto talkshow';

  @override
  String get navSettings => 'Settings';

  @override
  String internalBuild(String version) {
    return 'Internal build $version';
  }

  @override
  String get searchProjects => 'Search projects';

  @override
  String get importPackage => 'Import package…';

  @override
  String get newProject => 'New project';

  @override
  String get creatorLabel => 'Creator';

  @override
  String get creatorNone => 'None';

  @override
  String get importFromLink => 'Import from link';

  @override
  String get importFromLinkHint => 'up to 20 links, one per line';

  @override
  String get pasteLinkHint => 'Paste a YouTube link from a team channel…';

  @override
  String get linkRightsNotice =>
      'Only videos from creator channels the team edits or has rights to use.';

  @override
  String get analyze => 'Analyze';

  @override
  String get dropFilesTitle => 'Drop files here';

  @override
  String get dropFilesDescription => 'Creates a 9:16 project and imports them';

  @override
  String get chooseFiles => 'Choose files…';

  @override
  String get recent => 'Recent';

  @override
  String projectCount(int count) {
    return '$count projects';
  }

  @override
  String get noProjectsTitle => 'No projects yet';

  @override
  String get noProjectsDescription =>
      'Pick an aspect ratio above to create your first project.';

  @override
  String get downloadsTitle => 'Downloads';

  @override
  String get noDownloads => 'No downloads yet';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get toggleTheme => 'Toggle light/dark theme';

  @override
  String get backToProjects => 'Projects';

  @override
  String get savedJustNow => 'Saved · just now';

  @override
  String get undo => 'Undo';

  @override
  String get redo => 'Redo';

  @override
  String get export => 'Export';

  @override
  String get railMedia => 'Media';

  @override
  String get railMusic => 'Music';

  @override
  String get railText => 'Text';

  @override
  String get railSubtitles => 'Subtitles';

  @override
  String get railRegions => 'Regions';

  @override
  String get railBannedWords => 'Banned words';

  @override
  String get mediaPanelTitle => 'Media';

  @override
  String get importMedia => 'Import files';

  @override
  String get mediaPanelEmpty => 'No media yet. Import files or drop them here.';

  @override
  String get previewLabel => 'Preview';

  @override
  String get inspectorEmpty => 'Select a clip or region to see its properties';

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get toStart => 'Go to start';

  @override
  String get toEnd => 'Go to end';

  @override
  String get prevFrame => 'Previous frame';

  @override
  String get nextFrame => 'Next frame';

  @override
  String get toolSelect => 'Select';

  @override
  String get toolMuteWord => 'Mute word';

  @override
  String get toolMusicRegion => 'Music region';

  @override
  String get actionSplit => 'Split';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionDuplicate => 'Duplicate';

  @override
  String get snap => 'Snap';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get trackMain => 'Main';

  @override
  String get trackAudio => 'Audio 1';

  @override
  String get trackText => 'Text 1';

  @override
  String get trackSubtitle => 'Subtitles';

  @override
  String get trackOverlay => 'Layer 1';

  @override
  String get timelineEmpty => 'Timeline — drop media here (FE-6)';

  @override
  String get overviewBar => 'Overview bar';

  @override
  String get exportTitle => 'Export video';

  @override
  String get exportFileName => 'File name';

  @override
  String get exportFolder => 'Folder';

  @override
  String get exportResolution => 'Resolution';

  @override
  String get exportFps => 'Frame rate';

  @override
  String get exportQuality => 'Quality';

  @override
  String get qualityLow => 'Low';

  @override
  String get qualityRecommended => 'Recommended';

  @override
  String get qualityHigh => 'High';

  @override
  String get exportEncoder => 'Encoder';

  @override
  String get encoderFast => 'Fast (hardware)';

  @override
  String get encoderFastDescription =>
      'Default. Uses the device encoder, fastest export.';

  @override
  String get encoderQuality => 'High quality (slower)';

  @override
  String get encoderQualityDescription =>
      'Keeps more detail at the same size. Takes longer.';

  @override
  String get preflightTitle => 'Pre-export check';

  @override
  String get preflightPlaceholder => 'The checklist arrives in FE-9.';

  @override
  String get cancel => 'Cancel';

  @override
  String get engineLoading => 'Starting engine…';

  @override
  String engineError(String message) {
    return 'Could not start the engine: $message';
  }

  @override
  String get engineFakeBadge => 'Fake engine';

  @override
  String trackAudioN(int n) {
    return 'Audio $n';
  }

  @override
  String trackOverlayN(int n) {
    return 'Layer $n';
  }

  @override
  String trackTextN(int n) {
    return 'Text $n';
  }

  @override
  String get muteTrack => 'Mute track';

  @override
  String selectedCount(int n) {
    return '$n selected';
  }

  @override
  String get zoomFit => 'Fit';

  @override
  String defaultProjectName(String date) {
    return 'Project $date';
  }

  @override
  String duplicateName(String name) {
    return '$name (copy)';
  }

  @override
  String get menuOpen => 'Open';

  @override
  String get menuRename => 'Rename';

  @override
  String get menuDuplicate => 'Duplicate';

  @override
  String get menuDelete => 'Delete…';

  @override
  String get projectMenu => 'Project options';

  @override
  String get renameTitle => 'Rename project';

  @override
  String get nameEmptyError => 'Project name can\'t be empty';

  @override
  String get save => 'Save';

  @override
  String get deleteTitle => 'Delete project?';

  @override
  String deleteMessage(String name) {
    return 'Delete \"$name\"? Original media files on this device are not deleted.';
  }

  @override
  String get delete => 'Delete';

  @override
  String get timeJustNow => 'just now';

  @override
  String timeMinutesAgo(int n) {
    return '$n min ago';
  }

  @override
  String timeHoursAgo(int n) {
    return '$n h ago';
  }

  @override
  String timeYesterday(String time) {
    return 'Yesterday $time';
  }

  @override
  String get projectNeedsUpdate => 'App update required';

  @override
  String get projectUnreadable => 'Project can\'t be read';

  @override
  String get sampleClips => 'Add 10 sample clips';

  @override
  String get sampleClipsPerf => 'Add 200 sample clips';

  @override
  String get sampleHint =>
      'Fake engine: add sample clips to try the timeline quickly.';

  @override
  String projectOpenError(String message) {
    return 'Could not open the project: $message';
  }

  @override
  String actionFailed(String code) {
    return 'The action could not be completed ($code)';
  }

  @override
  String projectsLoadError(String message) {
    return 'Could not read the project list: $message';
  }

  @override
  String get mediaSearchHint => 'Search media (accents optional)';

  @override
  String get mediaInUse => 'In use';

  @override
  String get mediaKindVideo => 'Video';

  @override
  String get mediaKindImage => 'Image';

  @override
  String get mediaKindAudio => 'Audio';

  @override
  String get mediaOffline => 'File missing';

  @override
  String get mediaAddToTimeline => 'Add to timeline';

  @override
  String get mediaNoMatch => 'No matching media';

  @override
  String importing(int done, int total) {
    return 'Importing $done/$total';
  }

  @override
  String importResultAdded(int n) {
    return 'Imported $n files';
  }

  @override
  String importResultReusedOne(String name) {
    return 'Media already in the project: $name';
  }

  @override
  String importResultReused(int n) {
    return '$n media already in the project';
  }

  @override
  String importResultFailed(int n) {
    return '$n files could not be imported';
  }

  @override
  String importOverLimit(int n) {
    return 'Only 200 files can be imported at once — skipped $n files';
  }

  @override
  String importCancelled(int n) {
    return 'Import cancelled — kept $n finished files';
  }

  @override
  String get importErrUnsupported => 'Unsupported format';

  @override
  String get importErrCorrupt => 'Damaged file';

  @override
  String get importErrDrm => 'Protected file';

  @override
  String get importErrNotFound => 'File not found';

  @override
  String get importErrRead => 'Cannot read the file';

  @override
  String get importFailuresHide => 'Hide';

  @override
  String get importSourceLibrary => 'Photo library';

  @override
  String get importSourceFiles => 'Files';

  @override
  String get permissionPhotosTitle => 'Photo access needed';

  @override
  String get permissionPhotosBody =>
      'Autocut needs access to your photo library to import videos. Open Settings › Autocut › Photos and choose \"All Photos\" or \"Selected Photos\" (only selected items will be shown).';

  @override
  String get gotIt => 'Got it';

  @override
  String get emptyEditorDrop => 'Drop files here to start';

  @override
  String get emptyEditorFormats =>
      'Video MP4/MOV/MKV/FLV · images · audio, up to 200 files';

  @override
  String get dropToImport => 'Drop to import into the media pool';

  @override
  String get dropToTimeline => 'Drop to add to the timeline at the playhead';

  @override
  String get clipKindVideo => 'Video clip';

  @override
  String get clipKindImage => 'Image clip';

  @override
  String get clipKindAudio => 'Audio clip';

  @override
  String get trackMainLong => 'Main track';

  @override
  String inspectorDuration(String duration) {
    return 'length $duration';
  }

  @override
  String inspectorSource(String size) {
    return 'source $size';
  }

  @override
  String get tabPicture => 'Picture';

  @override
  String get tabAudio => 'Audio';

  @override
  String get frameLabel => 'Frame';

  @override
  String get fitContain => 'Fit';

  @override
  String get fitFill => 'Fill';

  @override
  String get positionLabel => 'Position';

  @override
  String get scaleLabel => 'Scale';

  @override
  String get rotationLabel => 'Rotate';

  @override
  String get rotate90 => '90°';

  @override
  String get flipLabel => 'Flip';

  @override
  String get flipHorizontal => 'Horizontal';

  @override
  String get flipVertical => 'Vertical';

  @override
  String get cropLabel => 'Crop';

  @override
  String get cropNone => 'Not cropped';

  @override
  String get cropOpen => 'Crop…';

  @override
  String get opacityLabel => 'Opacity';

  @override
  String get resetTransform => 'Reset';

  @override
  String get applyToMainTrack => 'Apply to all main-track clips';

  @override
  String appliedToClips(int n) {
    return 'Applied to $n clips';
  }

  @override
  String get undoAction => 'Undo';

  @override
  String get volumeLabel => 'Volume';

  @override
  String get volumeHint => '0–400% · 400% ≈ +12 dB';

  @override
  String get volumeReset => 'Reset to 100%';

  @override
  String get muteLabel => 'Mute';

  @override
  String muteKeeps(int percent) {
    return 'Unmuting keeps $percent%';
  }

  @override
  String muteMixed(int n, int total) {
    return '$n/$total muted';
  }

  @override
  String get detachAudio => 'Detach audio to its own track';

  @override
  String get detachAudioHint =>
      'Creates an audio clip with the same position, speed and volume; the video clip becomes silent.';

  @override
  String get detachNoAudio => 'This clip has no audio';

  @override
  String get detachAlready => 'This audio is already detached';

  @override
  String get valuesDiffer => 'Different values';

  @override
  String get multiPictureHint => 'Select one clip to edit the picture';

  @override
  String get chipMuted => 'Muted';

  @override
  String get outsideFrame => 'Outside frame';

  @override
  String get previewHint =>
      'Drag to move · drag a corner to scale · hold Alt to disable snapping';

  @override
  String get previewHintTouch =>
      'One finger: move · pinch: scale · twist: rotate';

  @override
  String get snapCenterH => 'Centre horizontally';

  @override
  String get snapCenterV => 'Centre vertically';

  @override
  String get snapEdgeLeft => 'Left edge';

  @override
  String get snapEdgeRight => 'Right edge';

  @override
  String get snapEdgeTop => 'Top edge';

  @override
  String get snapEdgeBottom => 'Bottom edge';

  @override
  String get cropFree => 'Free';

  @override
  String get cropOriginal => 'Original';

  @override
  String cropKeep(int w, int h, int sw, int sh) {
    return 'Keep $w × $h px · source $sw × $sh';
  }

  @override
  String get cropReset => 'Reset crop';

  @override
  String get cropDone => 'Done';

  @override
  String get menuMute => 'Mute';

  @override
  String get menuUnmute => 'Unmute';

  @override
  String get menuVolume => 'Volume…';

  @override
  String get menuPicture => 'Picture…';

  @override
  String get toolVolume => 'Volume';

  @override
  String get toolDetach => 'Detach';

  @override
  String get toolPicture => 'Picture';

  @override
  String get toolMedia => 'Media';

  @override
  String get toolSpeed => 'Speed';

  @override
  String get closeLabel => 'Close';

  @override
  String get errClipTooShort => 'Segment too short';

  @override
  String get errNoClipAtPlayhead => 'No clip at the playhead';

  @override
  String get errNoAudio => 'This clip has no audio';

  @override
  String get errAlreadyDetached => 'Audio already detached';

  @override
  String get errCropTooSmall => 'Crop must keep at least 5% per side';

  @override
  String get errNotImplemented =>
      'The current engine does not support this yet';

  @override
  String get errProjectLocked => 'The project is open in another window';

  @override
  String get importErrNotImplemented =>
      'The engine cannot read media yet (built without FFmpeg)';

  @override
  String get exportFolderChange => 'Change…';

  @override
  String get exportFolderPick => 'Choose export folder';

  @override
  String exportFileInfo(String size, String bytes) {
    return '$size · MP4 H.264 · AAC 48 kHz · ≈ $bytes';
  }

  @override
  String get exportEstimating => 'Estimating size…';

  @override
  String exportNameTaken(String name) {
    return 'A file with this name exists — will save as $name';
  }

  @override
  String get exportNameInvalid => 'Invalid file name';

  @override
  String get encoderHwUnavailable =>
      'This device has no hardware encoder for the chosen settings.';

  @override
  String get encoderSwUnavailable =>
      'This build has no software encoder (x264).';

  @override
  String get encoderAutoSelected =>
      'Selected automatically for this export. Your default is unchanged.';

  @override
  String encoderSlowEta(String time) {
    return 'About $time (slow mode)';
  }

  @override
  String preflightOffline(String n, String names) {
    return '$n clip(s) missing files: $names';
  }

  @override
  String get preflightOfflineDetail =>
      'Those parts will export as black frames and silence.';

  @override
  String get preflightOfflineAccept => 'Export anyway';

  @override
  String get preflightOk => 'Nothing needs attention';

  @override
  String get preflightLoading => 'Checking…';

  @override
  String exportDiskFree(String drive, String free) {
    return 'Drive $drive has $free free · the computer stays awake while exporting';
  }

  @override
  String exportDiskLow(String drive, String free, String need) {
    return 'Drive $drive has only $free, about $need needed';
  }

  @override
  String get exportEmptyTooltip => 'Add clips to the main track to export';

  @override
  String get exportRunningTitle => 'Exporting…';

  @override
  String get exportEncoding => 'Encoding';

  @override
  String get exportEncodingSoftware => 'Encoding (software)';

  @override
  String exportEta(String time) {
    return '~$time left';
  }

  @override
  String get exportLockedNote =>
      'Editing is locked while exporting. The computer stays awake.';

  @override
  String get exportCancelRun => 'Cancel export';

  @override
  String get exportCancelTitle => 'Cancel export?';

  @override
  String get exportCancelBody =>
      'The partial file will be deleted. The project is unchanged.';

  @override
  String get exportContinue => 'Keep exporting';

  @override
  String get encoderSoftwareLabel => 'Software (High quality)';

  @override
  String exportFallbackRuntime(String pct) {
    return 'The hardware encoder failed at $pct% — switched to the software encoder and restarted. Slower, same quality.';
  }

  @override
  String get exportFallbackInit =>
      'The hardware encoder failed to start — switched to the software encoder. Slower, same quality.';

  @override
  String get exportDoneTitle => 'Export finished';

  @override
  String exportDoneInfo(String file, String size, String time) {
    return '$file · $size · took $time';
  }

  @override
  String get exportDoneFallback =>
      'This export used the software encoder because the hardware encoder failed. If it happens again, choose \"High quality\".';

  @override
  String get exportOpenFile => 'Open file';

  @override
  String get exportOpenFolder => 'Open folder';

  @override
  String get exportBackToEdit => 'Back to editing';

  @override
  String get exportFailedTitle => 'Export failed';

  @override
  String get exportFailedNote =>
      'The partial file was deleted; the project is unaffected.';

  @override
  String get exportChangeFolder => 'Change folder';

  @override
  String get exportRetry => 'Try again';

  @override
  String get exportErrDiskFull => 'The drive is full.';

  @override
  String get exportErrIo => 'Could not write the file to the chosen folder.';

  @override
  String get exportErrEncoder =>
      'The encoder could not export with these settings.';

  @override
  String get exportErrGpu =>
      'The graphics card could not be used to render the video.';

  @override
  String get exportErrBusy => 'Another export is running.';

  @override
  String get exportErrUnsupported =>
      'This device does not support the chosen settings.';

  @override
  String get exportErrNotImplemented =>
      'The engine cannot export on this platform yet.';

  @override
  String durationSeconds(String s) {
    return '$s s';
  }

  @override
  String durationMinutes(String m, String s) {
    return '$m min $s s';
  }

  @override
  String get addTitle => 'Add title';

  @override
  String get titleDefault => 'Enter title';

  @override
  String get tabText => 'Text';

  @override
  String get clipKindTitle => 'Title';

  @override
  String get titleContent => 'Content (max. 2 lines)';

  @override
  String get titleTooLong => 'Title is long — consider shortening it';

  @override
  String get titleEmpty => 'The title cannot be empty';

  @override
  String get errTextTooLong => 'Text is too long (max. 1000 characters)';

  @override
  String get errTrackLimit => 'The maximum number of tracks is reached';

  @override
  String get errFontNotFound => 'Font not found on this machine';

  @override
  String get fontLabel => 'Font';

  @override
  String get weightLabel => 'Weight';

  @override
  String get menuFont => 'Font…';

  @override
  String get fontPickerTitle => 'Choose font';

  @override
  String get fontSearchHint => 'Search fonts by name';

  @override
  String get fontPreviewLabel => 'Preview';

  @override
  String get fontPreviewSample => 'Sample';

  @override
  String get fontPreviewText => 'Selected text';

  @override
  String get fontGroupRecent => 'Recent';

  @override
  String get fontGroupBold => 'Heavy · titles';

  @override
  String get fontGroupSans => 'Sans serif';

  @override
  String get fontGroupSerif => 'Serif';

  @override
  String get fontGroupHand => 'Handwriting';

  @override
  String get fontGroupDecor => 'Decorative · gothic';

  @override
  String get fontSystemScanning => 'Scanning fonts on this machine…';

  @override
  String get fontRescan => 'Refresh';

  @override
  String get fontRescanning => 'Scanning…';

  @override
  String get fontSystemError => 'Could not read the fonts on this machine';

  @override
  String get fontAppError => 'Could not read the app fonts';

  @override
  String get retry => 'Retry';

  @override
  String get fontClearSearch => 'Clear search';

  @override
  String get fontSourceApp => 'App';

  @override
  String get fontSourceSystem => 'System';

  @override
  String get fontNoVietnamese => 'Ă! No Vietnamese';

  @override
  String get fontReplaced => '⇄ Substitute font';

  @override
  String get fontReplacedNote =>
      'Opening the project on a machine with the original font shows it again.';

  @override
  String get fontOneWeight => 'This font has only one weight';

  @override
  String get fontKeysHint => '↑↓ try · Enter choose · Esc cancel';

  @override
  String get fontDone => 'Done';

  @override
  String get missingGlyphTitle => 'Font lacks Vietnamese characters';

  @override
  String get missingGlyphOther => 'Choose another font';

  @override
  String get missingGlyphUse => 'Use anyway';

  @override
  String get missingFontsView => 'View';

  @override
  String get missingFontsTitle => 'Project fonts missing on this machine';

  @override
  String get weight100 => 'Thin';

  @override
  String get weight200 => 'Extra light';

  @override
  String get weight300 => 'Light';

  @override
  String get weight400 => 'Regular';

  @override
  String get weight500 => 'Medium';

  @override
  String get weight600 => 'Semi bold';

  @override
  String get weight700 => 'Bold';

  @override
  String get weight800 => 'Extra bold';

  @override
  String get weight900 => 'Black';

  @override
  String fontGroupApp(int n) {
    return 'App fonts · $n';
  }

  @override
  String fontGroupSystem(int n) {
    return 'Fonts on this machine · $n';
  }

  @override
  String fontWeights(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n weights',
      one: '1 weight',
    );
    return '$_temp0';
  }

  @override
  String fontNoResult(String q) {
    return 'No font named “$q”';
  }

  @override
  String fontTrying(String font) {
    return 'Trying: $font';
  }

  @override
  String fontWeightChanged(int from, int to) {
    return 'Weight changed $from → $to (the font has no $from)';
  }

  @override
  String missingGlyphBody(String font) {
    return '“$font” does not have every Vietnamese character. Missing ones may look wrong or show as empty boxes in the video.';
  }

  @override
  String missingFontsNotice(int n, String names, int m) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n project fonts are',
      one: '1 project font is',
    );
    String _temp1 = intl.Intl.pluralLogic(
      m,
      locale: localeName,
      other: '$m text layers use',
      one: '1 text layer uses',
    );
    return '$_temp0 not on this machine: $names — $_temp1 a substitute font';
  }

  @override
  String missingFontsLayers(int m) {
    String _temp0 = intl.Intl.pluralLogic(
      m,
      locale: localeName,
      other: '$m text layers',
      one: '1 text layer',
    );
    return '$_temp0';
  }

  @override
  String get aiTitle => 'AI control channel';

  @override
  String get aiIntro =>
      'Lets an AI assistant or a script on this computer read and edit the open project. Changes show at once and can be undone.';

  @override
  String get aiModeOff => 'Off';

  @override
  String get aiModeRead => 'Read only';

  @override
  String get aiModeEdit => 'Read and edit';

  @override
  String get aiPrivacy =>
      'The assistant you connect may send what it reads (clip names, captions, preview pictures) to its own service — only connect one you trust.';

  @override
  String get aiStarting => 'Starting…';

  @override
  String aiOn(int n) {
    return 'On · $n connected';
  }

  @override
  String aiFailed(String error) {
    return 'Could not start: $error';
  }

  @override
  String get aiAskOnConnect => 'Ask before a new connection';

  @override
  String get aiToken => 'Access code';

  @override
  String get aiTokenHint =>
      'The autocut tool on this computer reads it by itself. You only need it for a tool of your own.';

  @override
  String get aiShow => 'Show';

  @override
  String get aiHide => 'Hide';

  @override
  String get aiCopy => 'Copy';

  @override
  String get aiCopied => 'Copied';

  @override
  String get aiNewToken => 'New code';

  @override
  String get aiConnectHow => 'Connect';

  @override
  String get aiConnectClaude => 'Claude Code — run once in a terminal:';

  @override
  String get aiConnectJson => 'Another assistant with MCP — configuration:';

  @override
  String get aiConnectCli => 'Scripts — try in a terminal:';

  @override
  String aiCliMissing(String path) {
    return 'This build does not include the autocut tool ($path).';
  }

  @override
  String get aiLog => 'Log';

  @override
  String get aiLogEmpty => 'No commands yet';

  @override
  String get aiLogExport => 'Export log…';

  @override
  String aiLogExported(String path) {
    return 'Saved $path';
  }

  @override
  String aiActive(String names) {
    return 'AI in control: $names';
  }

  @override
  String get aiDisconnect => 'Disconnect';

  @override
  String aiExporting(String name, int percent) {
    return 'AI exporting $name · $percent%';
  }

  @override
  String get aiExportFallback => 'hardware encoder failed, using software';

  @override
  String aiConfirmTitle(String client) {
    return '$client wants to:';
  }

  @override
  String get aiConfirmConnect => 'Connect to Autocut';

  @override
  String aiConfirmDelete(int n, String duration, int percent) {
    return 'Delete $n clips ($duration, $percent% of the duration)';
  }

  @override
  String aiConfirmAspect(String value) {
    return 'Change the aspect ratio to $value';
  }

  @override
  String aiConfirmFps(String value) {
    return 'Change the frame rate to $value';
  }

  @override
  String get aiConfirmRelink =>
      'Relink media to a file of another duration (clips may be cut)';

  @override
  String aiConfirmOpen(String value) {
    return 'Close the current project and open “$value”';
  }

  @override
  String aiConfirmClose(String value) {
    return 'Save and close the project “$value”';
  }

  @override
  String get aiConfirmExporting => 'The running AI export will be stopped.';

  @override
  String get aiConfirmUndo =>
      'You can undo it later. Refused by itself after 60 seconds.';

  @override
  String get aiConfirmTimeout => 'Refused by itself after 60 seconds.';

  @override
  String get aiConfirmRemember => 'Allow this kind until the app closes';

  @override
  String get aiAllow => 'Allow';

  @override
  String get aiDeny => 'Refuse';

  @override
  String get subclips => 'Child clips';

  @override
  String get subclipCreate => 'Create child clip';

  @override
  String get subclipAutocut => 'Autocut highlight';

  @override
  String get subclipAutocutShort => 'Autocut';

  @override
  String get subclipExport => 'Export…';

  @override
  String get subclipExportOne => 'Export this clip';

  @override
  String get subclipRemove => 'Remove child clip';

  @override
  String get subclipRemoveHint =>
      'Only the mark is removed, the timeline stays';

  @override
  String get subclipRename => 'Rename';

  @override
  String get subclipTitle => 'Title';

  @override
  String get subclipTitleAuto => 'Follows the title on the picture';

  @override
  String get subclipPosition => 'Position';

  @override
  String get subclipDuration => 'Duration';

  @override
  String get subclipStatus => 'Status';

  @override
  String get subclipEmpty => 'No child clips yet';

  @override
  String get subclipEmptyHint =>
      'Drag on the “Child clips” strip of the timeline (or set the in point with I and the out point with O), then press “Create child clip”.';

  @override
  String get subclipStripHint => 'Drag here to mark a range';

  @override
  String get subclipNeedRange => 'Mark a range on the timeline first';

  @override
  String get subclipNotAdjacent =>
      'Select clips that follow one another without gaps';

  @override
  String get subclipRange => 'Marked range';

  @override
  String get subclipRangeClear => 'Clear range';

  @override
  String subclipOverlap(String code) {
    return 'The range overlaps child clip $code';
  }

  @override
  String get subclipTooShort => 'A child clip must be at least 1 second long';

  @override
  String get subclipLimit => 'At most 200 child clips per project';

  @override
  String subclipGone(String count) {
    return '$count child clips were removed: nothing is left in them';
  }

  @override
  String get subclipLocked => 'Code fixed since the first export';

  @override
  String get subclipUnlocked => 'Temporary code, follows the timeline order';

  @override
  String get subclipRenumber => 'Renumber in timeline order';

  @override
  String get subclipRenumberBody =>
      'Fixed HL codes change to the current order and no longer match exported file names. This cannot be undone.';

  @override
  String get subclipRenumberDo => 'Renumber';

  @override
  String get statusNever => 'Not exported';

  @override
  String get statusExported => 'Exported';

  @override
  String get statusModified => 'Changed since export';

  @override
  String get statusFailed => 'Failed last time';

  @override
  String get flagNoTitle => 'No title yet';

  @override
  String get flagTooShort => 'Shorter than 1 second';

  @override
  String get flagFontReplaced => 'Replaced font';

  @override
  String get autocutDialogBody =>
      'Puts this range into the 9:16 highlight format (16:9 picture centred on black) and sets the title. Nothing is exported.';

  @override
  String get autocutTitleLabel => 'Title (up to 2 lines, blank if none yet)';

  @override
  String get autocutNewProjectTitle => 'Create a new highlight project?';

  @override
  String autocutNewProjectBody(String name) {
    return 'This project is not 9:16. Autocut creates “$name” with only the marked range; this project stays as it is.';
  }

  @override
  String get autocutNewProjectDo => 'Create and open';

  @override
  String autocutDone(String code) {
    return 'Autocut done: $code';
  }

  @override
  String get titleFontAll =>
      'Use this font for all child-clip titles in the project';

  @override
  String titleFontAllDone(String count) {
    return 'Changed the font of $count titles';
  }

  @override
  String get exportWhole => 'Whole project as 1 file';

  @override
  String exportSubclips(String count) {
    return 'Child clips ($count)';
  }

  @override
  String exportPickNeeded(String count) {
    return 'To export ($count)';
  }

  @override
  String exportPickAll(String count) {
    return 'All ($count)';
  }

  @override
  String get exportPickNone => 'None';

  @override
  String exportPicked(String n, String total, String time) {
    return '$n/$total selected · $time';
  }

  @override
  String get exportNameTemplate => 'File name';

  @override
  String exportNameTemplateHelp(String vars) {
    return 'Variables: $vars';
  }

  @override
  String exportNameUnknown(String name) {
    return 'There is no variable $name';
  }

  @override
  String exportNameUnclosed(String brace) {
    return '“$brace” has no matching brace';
  }

  @override
  String get exportNameNoClip =>
      'The name needs HL or title, or all clips get the same name';

  @override
  String exportNameExample(String name) {
    return 'Example: $name';
  }

  @override
  String get exportStartNumber => 'First number';

  @override
  String get exportLiveDate => 'Live date';

  @override
  String get exportLiveDateBad => 'MMDDYYYY, for example 12232026';

  @override
  String exportNClips(String count) {
    return 'Export $count clips';
  }

  @override
  String exportNewVersion(String name) {
    return '→ saved as a new version $name (nothing is overwritten)';
  }

  @override
  String exportOfflineClips(String codes) {
    return '$codes: media files are missing, these clips will fail; the others are exported';
  }

  @override
  String batchTitle(String i, String n) {
    return 'Exporting clip $i/$n';
  }

  @override
  String batchOverall(String pct) {
    return '$pct% of the batch';
  }

  @override
  String get batchWaiting => 'Waiting';

  @override
  String get batchSkipClip => 'Cancel this clip';

  @override
  String get batchDrop => 'Drop';

  @override
  String get batchCancelAll => 'Cancel all';

  @override
  String get batchCancelBody =>
      'The unfinished file is deleted. Finished clips keep their files.';

  @override
  String get batchNote =>
      'What is exported is the project as it was when you pressed Export.';

  @override
  String batchDone(String ok, String total) {
    return 'Exported $ok/$total clips';
  }

  @override
  String batchSummary(
    String ok,
    String skipped,
    String failed,
    String cancelled,
  ) {
    return '$ok done · $skipped skipped · $failed failed · $cancelled cancelled';
  }

  @override
  String batchRetry(String count) {
    return 'Export the failed clips again ($count)';
  }

  @override
  String get batchSkipped => 'Skipped: already exported, unchanged';

  @override
  String get batchCancelled => 'Cancelled';

  @override
  String get batchNotRun => 'Not exported: the batch stopped';

  @override
  String get batchNameTaken =>
      'A file with this name already exists — change the title or template, or move the file';

  @override
  String get batchMediaOffline => 'Media files of this clip are missing';

  @override
  String get capAuto => 'Automatic captions';

  @override
  String get capAutoShort => 'Generate';

  @override
  String get capAdd => 'Add';

  @override
  String get capNewText => 'New caption';

  @override
  String get capIntro =>
      'Recognises Vietnamese on this machine; the sound is not sent anywhere. You can keep editing meanwhile.';

  @override
  String get capScope => 'Scope';

  @override
  String capScopeClips(String n) {
    return 'Selected clips ($n)';
  }

  @override
  String get capScopeRange => 'Marked range / child clip';

  @override
  String get capScopeAll => 'Whole project';

  @override
  String get capWords => 'Words per caption (at most)';

  @override
  String capWillReplace(String n) {
    return '$n captions in this scope will be replaced.';
  }

  @override
  String capKeepEdited(String n) {
    return 'Keep $n captions written or changed by hand';
  }

  @override
  String get capCreate => 'Create captions';

  @override
  String get capReplaceDo => 'Replace';

  @override
  String get capLoading => 'Loading the speech model…';

  @override
  String capRunning(String percent) {
    return 'Recognising $percent';
  }

  @override
  String capRunningEta(String percent, String sec) {
    return 'Recognising $percent · about $sec s left';
  }

  @override
  String capDone(String n) {
    return '$n captions created.';
  }

  @override
  String capStale(String n) {
    return '$n clips changed meanwhile and got no captions.';
  }

  @override
  String get capNoSpeech => 'No speech found in this scope.';

  @override
  String capQuestion(String q) {
    return 'Question heard: “$q”';
  }

  @override
  String get capUseAsTitle => 'Use as title';

  @override
  String capModelMissing(String reason) {
    return 'The speech model is missing ($reason). Reinstall or update the app.';
  }

  @override
  String get capUnsupported =>
      'Automatic captions are not supported on this device yet.';

  @override
  String get capBusy => 'Another recognition is running.';

  @override
  String get capOverlap => 'Another caption is already there';

  @override
  String get capNotAdjacent => 'The captions must be next to each other';

  @override
  String get capEmpty => 'No captions yet';

  @override
  String get capEmptyHint =>
      'Generate them from speech, import an SRT file, or add one at the playhead.';

  @override
  String get capImport => 'Import SRT';

  @override
  String get capExport => 'Export SRT';

  @override
  String capImportReplace(String n) {
    return 'The project has $n captions. The file replaces all of them.';
  }

  @override
  String capImported(String n) {
    return '$n captions imported.';
  }

  @override
  String capImportedSkipped(String n, String bad, String lines) {
    return '$n captions imported, $bad faulty places skipped (lines $lines).';
  }

  @override
  String get capSrtBad =>
      'Not a UTF-8 SRT file, or not readable. The captions are unchanged.';

  @override
  String capExported(String name) {
    return 'Saved $name';
  }

  @override
  String get capFindReplace => 'Find and replace';

  @override
  String get capFind => 'Find';

  @override
  String get capReplaceWith => 'Replace with';

  @override
  String get capReplaceAll => 'Replace all';

  @override
  String get capMatchCase => 'Match case';

  @override
  String get capIgnoreAccents => 'Ignore accents when searching';

  @override
  String capReplaced(String hits, String n) {
    return '$hits places replaced in $n captions.';
  }

  @override
  String get capClear => 'Delete all captions';

  @override
  String capClearBody(String n) {
    return 'Delete $n captions on the timeline. This can be undone.';
  }

  @override
  String get capSplit => 'Split at cursor';

  @override
  String get capMerge => 'Merge with next';

  @override
  String get capEditTimes => 'Edit times';

  @override
  String get capStart => 'Start';

  @override
  String get capEnd => 'End';

  @override
  String get capTooWide => 'wider than one line, split it';

  @override
  String get capFontAll => 'Use this font for all captions';

  @override
  String get capEditInPanel => 'Edit the text in the Captions panel';

  @override
  String get capWithAutocut => 'Create automatic captions';

  @override
  String get capWithAutocutReplace =>
      'This part has captions. Turn on to create them again; those changed by hand are kept.';

  @override
  String get capCacheTitle => 'Stored recognition results';

  @override
  String capCache(String mb) {
    return '$mb MB used';
  }

  @override
  String get capCacheHint =>
      'Kept so that captions can be created again without recognising from scratch.';

  @override
  String get capCacheClear => 'Delete all';

  @override
  String get capCacheClearBody =>
      'Delete the recognition results of all projects. Captions on the timeline stay; the next run starts from scratch. This cannot be undone.';

  @override
  String get badScan => 'Scan for swear words';

  @override
  String get badMuteHere => 'Mute here';

  @override
  String get badIntro =>
      'Listens on this computer for swear words. Nothing changes until you mute them.';

  @override
  String get badLoading => 'Loading the speech model…';

  @override
  String badRunning(String percent) {
    return 'Scanning $percent';
  }

  @override
  String get badNone => 'No swear words found.';

  @override
  String badFound(String n) {
    return '$n found. Listen to the ones to check, then mute.';
  }

  @override
  String badPending(String n) {
    return 'Found ($n)';
  }

  @override
  String get badRisky => 'check: often a normal word';

  @override
  String get badHinted => 'only heard when listening again';

  @override
  String get badSkipped => 'left out last time';

  @override
  String get badLiteral => 'check: maybe literal';

  @override
  String get badEstimated => 'estimated edges';

  @override
  String badApply(String n) {
    return 'Mute $n';
  }

  @override
  String badApplied(String n) {
    return '$n muted.';
  }

  @override
  String get badAll => 'Select all';

  @override
  String get badNoneChecked => 'Select none';

  @override
  String badHeavy(String range) {
    return 'A lot of swearing in $range; some may be missed. Listen to all of it.';
  }

  @override
  String get badListen => 'Listen';

  @override
  String get badEmpty => 'Nothing muted yet';

  @override
  String get badEmptyHint =>
      'Scan for swear words, or put the playhead on a word and press M.';

  @override
  String mutesTitle(String n) {
    return 'Muted ($n)';
  }

  @override
  String get muteStyle => 'Style';

  @override
  String get muteSound => '\"Piu\" sound';

  @override
  String get muteSilence => 'Silence';

  @override
  String get muteReduce => 'Lower';

  @override
  String get muteWhich => 'Sound';

  @override
  String muteLevel(String db) {
    return 'Level $db dB';
  }

  @override
  String mutePercent(String percent) {
    return '$percent% left';
  }

  @override
  String get soundPiu => 'Piu';

  @override
  String get soundHorn => 'Horn';

  @override
  String get soundDuck => 'Duck';

  @override
  String get soundBoing => 'Boing';

  @override
  String get soundBeep => 'Beep';

  @override
  String get muteRestyle => 'Use this style everywhere';

  @override
  String muteRestyled(String n) {
    return '$n changed.';
  }

  @override
  String get muteRemoveAll => 'Unmute all';

  @override
  String muteRemoveAllBody(String n) {
    return 'Unmute $n places on the timeline. Can be undone.';
  }

  @override
  String get muteRemove => 'Unmute';

  @override
  String get muteLeft => 'Add the syllable before';

  @override
  String get muteRight => 'Add the syllable after';

  @override
  String get muteByHand => 'by hand';

  @override
  String get muteNoSpeech => 'No speech heard here.';

  @override
  String get muteAlready => 'Already muted here.';

  @override
  String get muteTooShort => 'Too short to mute (at least 20 ms).';

  @override
  String get muteNoClip => 'No clip with sound at the playhead.';

  @override
  String get muteWholeSound =>
      'All sound of the clip is treated, music and game included. Voice only comes later.';

  @override
  String get mregStart => 'Start';

  @override
  String get mregEnd => 'End';

  @override
  String get mregMusic => 'Music';

  @override
  String get mregPurpose => 'Purpose';

  @override
  String get mregStyle => 'Style';

  @override
  String get mregReduce => 'Lower';

  @override
  String get mregLeft => 'Left';

  @override
  String get mregFade => 'Fade';

  @override
  String get mregFadeNote => '0–2000 ms, outside both edges';

  @override
  String get mregReplace => '⇄ Replace music';

  @override
  String get mregListen => '▶ Listen';

  @override
  String get mregListenHint => 'From 2 s before to 2 s after';

  @override
  String get mregOriginalHint => 'hold for the original';

  @override
  String get mregDelete => 'Delete region';

  @override
  String mregDeleteMany(String n) {
    return 'Delete $n regions';
  }

  @override
  String mregMany(String n) {
    return '$n music regions';
  }

  @override
  String mregManyMixed(String n) {
    return '$n regions';
  }

  @override
  String get mregMixed =>
      'Music and swear words are both selected: only the purpose can be changed, or delete them.';

  @override
  String get mregWordNote =>
      'How swear words are muted is set in their own panel.';

  @override
  String get mregPickOne => 'Select one region to replace its music';

  @override
  String mregOverlap(String n) {
    return '$n muted words are inside this region';
  }

  @override
  String get mregVoice =>
      'A music region also silences voices and game sound there. Need the voice?';

  @override
  String get mregSplit => 'Separate the music';

  @override
  String get mregSoon => 'Coming';

  @override
  String get mregReduceRisk =>
      'Lowered music can still be recognised by the platform.';

  @override
  String get mregNoSound => 'This clip has no sound';

  @override
  String get mregWidened => 'Music regions are at least 0.5 seconds long';

  @override
  String mregMerged(String n) {
    return '$n music regions joined';
  }

  @override
  String get mregNowMuted =>
      'Changed to silence: music regions have no replacement sound';

  @override
  String get mregNoSoundStyle => 'Music regions have no replacement sound';

  @override
  String get mregNeedRange => 'Mark the start with I and the end with O first.';

  @override
  String get mregCreate => '♫ Make music region';

  @override
  String get mregCreateNow => 'Create';

  @override
  String get mregToMusic => 'Turn into a music region';

  @override
  String get mregToWord => 'Turn into a muted word';

  @override
  String get mregChange => 'Change…';

  @override
  String get mregClear => 'Remove';

  @override
  String get mregLoop => 'Repeat to fill the region';

  @override
  String get mregDrift => 'The replacement is off the region';

  @override
  String get mregRealign => 'Align with the region';

  @override
  String get mregFilterAll => 'All';

  @override
  String get mregEmpty =>
      'No music regions yet. Press G, then drag over the waveform where the music is.';

  @override
  String get mregReplaceTitle => 'Replace music';

  @override
  String mregPickerRegion(String seconds, String ms) {
    return 'Region $seconds s · fade $ms ms';
  }

  @override
  String get mregMySongs => 'My music';

  @override
  String get mregFromClip => 'From a clip…';

  @override
  String get mregOnline => 'Online · Coming';

  @override
  String get mregImport => 'Import file…';

  @override
  String get mregSourceNote => 'Opens with the source used last.';

  @override
  String get mregSongLonger => 'Longer than the region';

  @override
  String mregSongShorter(String seconds) {
    return '$seconds s shorter than the region';
  }

  @override
  String get mregLoopFill => 'Repeat to fill the region';

  @override
  String get mregTryIn => 'Listen in the region';

  @override
  String get mregUseSong => 'Use this song';

  @override
  String mregReplaced(String seconds) {
    return 'Music of the $seconds s region replaced';
  }

  @override
  String get mregNoticeTitle => 'Before you replace music';

  @override
  String get mregNoticeRisk =>
      'Silencing or replacing music makes it less likely that a platform recognises copyrighted music, but does not guarantee that the video will not be flagged. Music left in it, even lowered, can still be found.';

  @override
  String get mregNoticeRights =>
      'Only use replacement music that you have the right to use. Autocut does not check the rights of songs you add or take from a clip.';

  @override
  String get mregNoticeHide => 'Do not show again';

  @override
  String get mregNoticeOk => 'Understood';

  @override
  String get musicLoop => 'Repeat to the end of the video';

  @override
  String get errTooShortToLoop => 'Songs under 1 second cannot repeat';

  @override
  String get errLoopNeedsMusic =>
      'A repeating clip has to stay music. Turn the repeat off before changing its role.';

  @override
  String get errNoSoundMode => 'Music regions can only be silenced or lowered.';

  @override
  String get errNotMusicRegion => 'This is not a music region';

  @override
  String get errNoRegionMusic => 'This region has no replacement music';

  @override
  String get errRegionGone => 'This region is gone';

  @override
  String get badList => 'Swear word list';

  @override
  String get badListHint =>
      'Used for every project on this computer. Upper and lower case match.';

  @override
  String get badListAdd => 'Add a word or phrase (up to 5 syllables)';

  @override
  String get badListRisky => 'Often normal';

  @override
  String get badListRiskyHint =>
      'Only marked to check, never selected by itself';

  @override
  String get badListReset => 'Reset';

  @override
  String get badListResetBody =>
      'Drops every change to the word list on this computer. Cannot be undone.';

  @override
  String badListSpellings(String list) {
    return 'also: $list';
  }

  @override
  String get badEntryBad =>
      'Not valid: letters and digits only, up to 5 syllables.';

  @override
  String get badEntryTwice => 'Already in the list.';

  @override
  String get badListEmpty =>
      'Every word in the list is off. Switch one on and scan again.';

  @override
  String capShown(String text) {
    return 'shown: $text';
  }

  @override
  String get layoutFlip => 'Mirror';

  @override
  String get layoutMenu => 'Layout…';

  @override
  String get layoutLabel => 'Layout';

  @override
  String get layoutOpen => 'Regions…';

  @override
  String layoutCount(String n) {
    return '$n regions';
  }

  @override
  String get layoutTitle => 'Layout';

  @override
  String get layoutSource => 'Source';

  @override
  String get layoutSourceHint =>
      'Drag to mark a region · drag a region to move it · edges resize';

  @override
  String layoutCanvas(String aspect) {
    return 'Canvas $aspect';
  }

  @override
  String get layoutCanvasHint =>
      'Drag to place · corners resize · Alt turns snapping off';

  @override
  String get layoutTemplates => 'Templates';

  @override
  String get layoutSplit11 => 'Half and half';

  @override
  String get layoutSplit12 => 'One third above';

  @override
  String get layoutSideBySide => 'Side by side';

  @override
  String get layoutPip => 'Corner picture';

  @override
  String get layoutWhole => 'Whole canvas';

  @override
  String get layoutRegions => 'Regions';

  @override
  String layoutRegionN(int n) {
    return 'Region $n';
  }

  @override
  String get layoutEmpty =>
      'No regions yet. Drag on the source picture, or pick a template.';

  @override
  String get layoutDraw => 'Draw region';

  @override
  String get layoutDrawHint => 'Also over existing regions (R)';

  @override
  String get layoutFull => 'At most 5 regions per clip';

  @override
  String get layoutSwap => 'Swap the top two';

  @override
  String get layoutRename => 'Rename';

  @override
  String get layoutUp => 'Move up';

  @override
  String get layoutDown => 'Move down';

  @override
  String get layoutShow => 'Show';

  @override
  String get layoutHide => 'Hide';

  @override
  String get layoutRegionPart => 'Part of the source (px)';

  @override
  String get layoutLayerPart => 'Place on the canvas';

  @override
  String get layoutRatioSlot => 'As the slot';

  @override
  String get layoutRadius => 'Corners';

  @override
  String get layoutBorder => 'Border';

  @override
  String get layoutPresets => 'Saved layouts';

  @override
  String get layoutAllCreators => 'All';

  @override
  String get layoutNoPresets => 'Nothing saved yet.';

  @override
  String get layoutPresetSave => 'Save this layout';

  @override
  String get layoutPresetName => 'Name';

  @override
  String layoutPresetSaved(String name) {
    return 'Saved “$name”';
  }

  @override
  String get layoutPresetUpdate => 'Update from this clip';

  @override
  String get layoutNameTaken => 'This creator already has one with that name.';

  @override
  String layoutDeleteTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get layoutDeleteBody => 'Clips that use it stay as they are.';

  @override
  String get layoutMayShift =>
      'This video has another shape than the one the layout was made on; check the regions.';

  @override
  String layoutAspectTitle(String aspect) {
    return 'This layout is for $aspect';
  }

  @override
  String layoutAspectBody(String aspect) {
    return 'The project is $aspect. Change the whole project, or keep it?';
  }

  @override
  String get layoutAspectKeep => 'Keep';

  @override
  String layoutAspectChange(String aspect) {
    return 'Change to $aspect';
  }

  @override
  String get layoutOthers => 'Other clips';

  @override
  String layoutCopySelected(String n) {
    return '$n selected clips';
  }

  @override
  String get layoutCopyMain => 'Every clip on the main track';

  @override
  String layoutCopied(String n, String skipped) {
    return 'Applied to $n clips · $skipped without a picture left out';
  }

  @override
  String get layoutClear => 'Remove the layout';

  @override
  String get layoutNeedClip => 'Select a clip with a picture first.';

  @override
  String get layoutReplaceTitle => 'Replace position and crop?';

  @override
  String get layoutReplaceBody =>
      'The layout takes the place of position, size, rotation, mirroring and crop. The cropped part becomes the first region. Can be undone.';

  @override
  String get layoutReplaceOk => 'Continue';

  @override
  String get tabSpeed => 'Speed';

  @override
  String get menuSpeed => 'Speed…';

  @override
  String get speedRange => 'Speed from 0.1x to 100x';

  @override
  String speedLimited(String speed) {
    return 'At most ${speed}x so the clip stays ≥ 0.1 seconds';
  }

  @override
  String get speedSlower => 'Slower';

  @override
  String get speedFaster => 'Faster';

  @override
  String get speedKeepPitch => 'Keep voice pitch';

  @override
  String get speedDistorts => 'Outside 0.5x–2x the sound may be distorted';

  @override
  String speedRepeats(String fps) {
    return '$fps fps source: slow motion repeats frames';
  }

  @override
  String get speedFit => 'Fit to duration';

  @override
  String speedFitRange(String from, String to) {
    return 'This clip can last from $from to $to';
  }

  @override
  String get speedApply => 'Apply';

  @override
  String speedLasts(String from, String to) {
    return '$from s → $to s long';
  }

  @override
  String speedLastsSame(String from) {
    return '$from s long';
  }

  @override
  String speedMoved(String track) {
    return 'The longer clip moved to $track';
  }

  @override
  String get speedNeedClip =>
      'Select a video or audio clip to change its speed';

  @override
  String get fadeTitle => 'Fade';

  @override
  String get fadeIn => 'Fade in';

  @override
  String get fadeOut => 'Fade out';

  @override
  String fadeInChip(String s) {
    return 'In $s s';
  }

  @override
  String fadeOutChip(String s) {
    return 'Out $s s';
  }

  @override
  String fadeInLimited(String s) {
    return 'Fade in limited to $s seconds';
  }

  @override
  String fadeOutLimited(String s) {
    return 'Fade out limited to $s seconds';
  }

  @override
  String fadeRunning(String s) {
    return '$s s in use because the clip is short';
  }

  @override
  String get fadeMuted => 'The clip is muted';

  @override
  String get fadeMeet => 'The sound drops to 0 where the two clips meet';

  @override
  String get fadePastEnd =>
      'The fade out is after the end of the video and is not heard';

  @override
  String get fadeMatchEnd => 'Match the end of the video';

  @override
  String fadeDone(String n) {
    return 'Fade set on $n clips';
  }

  @override
  String fadeDoneSkipped(String n, String skipped) {
    return 'Fade set on $n clips · skipped $skipped without sound';
  }

  @override
  String get fadeDrag => 'Drag on the clip';

  @override
  String get fadeDragZoom => 'Zoom in on the timeline to drag';

  @override
  String get bgTitle => 'Canvas background';

  @override
  String get menuBackground => 'Canvas background…';

  @override
  String get bgShort => 'Background';

  @override
  String get bgChange => 'Change…';

  @override
  String get bgScopeClip => 'This clip';

  @override
  String bgScopeClips(String n) {
    return '$n clips';
  }

  @override
  String get bgScopeProject => 'Whole project';

  @override
  String get bgApplyTo => 'Apply to';

  @override
  String get bgColor => 'Colour';

  @override
  String get bgBlur => 'Blur';

  @override
  String get bgImage => 'Picture';

  @override
  String get bgHex => 'Colour code';

  @override
  String get bgHexBad => 'Enter a code like #RRGGBB';

  @override
  String get bgBlurAmount => 'Blur';

  @override
  String get bgBlurHint => 'Taken from the whole source picture of the clip.';

  @override
  String get bgBlurNoClip => 'Add a clip to the main track to see the blur';

  @override
  String get bgUsesProject => 'Using the project background';

  @override
  String get bgUseProject => 'Use the project background';

  @override
  String get bgEverywhere => 'Apply to every clip';

  @override
  String get bgEverywhereDone => 'Background applied to every clip';

  @override
  String bgOwnCount(String n) {
    return '$n clips have their own background';
  }

  @override
  String bgOwn(String what) {
    return 'Own: $what';
  }

  @override
  String bgOfProject(String what) {
    return 'Project: $what';
  }

  @override
  String bgBlurOf(String px) {
    return 'Blur $px px';
  }

  @override
  String get bgCovered =>
      'This clip fills the canvas, so its background is not seen.';

  @override
  String get bgPick => 'Choose a background picture';

  @override
  String get bgFromPool => 'Pictures in the project';

  @override
  String get bgImport => 'Import a picture…';

  @override
  String get bgMissing => 'Background picture not found';

  @override
  String bgPresetMissing(String name) {
    return 'The preset’s background picture is missing: $name. Using black.';
  }

  @override
  String get errNoSpeed => 'The speed of this clip cannot be changed.';

  @override
  String get errBadBackground => 'Invalid background.';

  @override
  String get errMediaNotFound => 'The file is not in the project.';

  @override
  String get roleMusic => 'Music';

  @override
  String get roleVoice => 'Voice';

  @override
  String get roleOther => 'Other';

  @override
  String get roleTooltip => 'Audio role';

  @override
  String get roleNote =>
      'The bad word scan and automatic captions skip Music clips.';

  @override
  String get musicPanelTitle => 'Music';

  @override
  String get musicImport => 'Import music';

  @override
  String musicImporting(String done, String total) {
    return 'Importing $done/$total';
  }

  @override
  String get musicSearchHint => 'Search songs';

  @override
  String get musicEmpty =>
      'No music yet. Import files or take it from a video.';

  @override
  String get musicExtract => 'From a clip';

  @override
  String musicNoMatch(String query) {
    return 'No song called “$query”';
  }

  @override
  String get musicNoneHere => 'No songs here yet.';

  @override
  String get musicClearSearch => 'Clear search';

  @override
  String get musicRecent => 'Recent';

  @override
  String get musicFavorites => 'Favourites';

  @override
  String get musicAll => 'All';

  @override
  String get musicPlay => 'Listen';

  @override
  String get musicStop => 'Stop';

  @override
  String get musicPick => 'Pick song';

  @override
  String get musicMore => 'More actions';

  @override
  String get musicFavorite => 'Add to favourites';

  @override
  String get musicUnfavorite => 'Remove from favourites';

  @override
  String get musicRename => 'Rename…';

  @override
  String get musicRenameTitle => 'Rename song';

  @override
  String get musicDelete => 'Delete from My music…';

  @override
  String musicDeleteTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get musicDeleteBody =>
      'Projects that use this song still play and export.';

  @override
  String get musicAdd => 'Add at playhead';

  @override
  String musicAddMany(String count) {
    return 'Add $count songs in a row';
  }

  @override
  String get musicReplaceNow => 'Use this song instead';

  @override
  String musicReplaceFor(String name) {
    return 'Pick a song instead of “$name”';
  }

  @override
  String musicAdded(String count) {
    return 'Added $count songs';
  }

  @override
  String musicAddedSkipped(String count, String skipped) {
    return 'Added $count songs, left out $skipped because the video had ended';
  }

  @override
  String musicIsBanned(String name) {
    return '“$name” is banned. It was not added to the project.';
  }

  @override
  String musicImportBanned(String name) {
    return '“$name” is banned. It was not imported.';
  }

  @override
  String musicImported(String count) {
    return 'Imported $count songs';
  }

  @override
  String musicExisting(String count) {
    return '$count already there';
  }

  @override
  String musicFileFailed(String name, String reason) {
    return '$name: $reason';
  }

  @override
  String get musicDrm => 'This file is protected and cannot be used';

  @override
  String get musicNoSound => 'This file has no sound';

  @override
  String get musicVideoFile => 'This is a video. Use From a clip.';

  @override
  String get musicCopyright =>
      'Taking music out of a video does not give you the right to use it. Only use music you have the right to use.';

  @override
  String get musicGroup => 'Background music';

  @override
  String get musicLevels => 'Quick levels';

  @override
  String levelMusicOnly(String percent) {
    return 'Music only $percent%';
  }

  @override
  String levelNoSpeech(String percent) {
    return 'No speech $percent%';
  }

  @override
  String levelUnderVoice(String percent) {
    return 'Under speech $percent%';
  }

  @override
  String levelKeepOriginal(String percent) {
    return 'Keep original sound $percent%';
  }

  @override
  String get musicLevelsNote =>
      'Several levels in one song: split the clip and set each part.';

  @override
  String get musicVoiceHint => 'Is there speech here? Pick Under speech 20%.';

  @override
  String get musicFit => 'Fit to video end';

  @override
  String get musicReplace => 'Replace song…';

  @override
  String get musicScenes => 'Volume by scene…';

  @override
  String musicLonger(String seconds) {
    return 'The music is $seconds seconds longer than the video';
  }

  @override
  String musicShorter(String seconds) {
    return 'The music ends $seconds seconds before the video';
  }

  @override
  String musicFitShort(String seconds) {
    return 'The whole song is used, still $seconds seconds short';
  }

  @override
  String musicChipLonger(String seconds) {
    return '$seconds s longer';
  }

  @override
  String get musicChipBanned => 'Banned';

  @override
  String get musicClipBanned =>
      'This song is banned. Replace it before you export.';

  @override
  String get extractTitle => 'Extract music from a clip';

  @override
  String get extractIntro => 'Keep the sound of a video as a song in My music';

  @override
  String get extractSource => 'Source';

  @override
  String get extractFromProject => 'Clip in the project';

  @override
  String get extractOtherFile => 'Another video file…';

  @override
  String get extractPickSource =>
      'Choose a clip in the project or a video file.';

  @override
  String get extractNoClips => 'No clip in the project has sound.';

  @override
  String get extractWholeFile => 'whole file';

  @override
  String get extractIn => 'Start';

  @override
  String get extractOut => 'End';

  @override
  String get extractSetIn => 'Set I';

  @override
  String get extractSetOut => 'Set O';

  @override
  String get extractBadTime =>
      'Type minutes:seconds.milliseconds, for example 01:05.000';

  @override
  String extractLength(String seconds) {
    return '$seconds s long';
  }

  @override
  String get extractTooShort => 'At least 1 second';

  @override
  String get extractTooLong => 'At most 60 minutes';

  @override
  String get extractListen => 'Listen';

  @override
  String get extractListenEnd => 'Last 3 s';

  @override
  String extractFadeIn(String ms) {
    return 'Fade in $ms ms';
  }

  @override
  String extractFadeOut(String ms) {
    return 'Fade out $ms ms';
  }

  @override
  String get extractName => 'Song name';

  @override
  String get extractNote =>
      'The original sound at 1x speed, without muted parts or other edits of the project. The song is kept on its own: deleting the video does not remove it.';

  @override
  String get extractHint =>
      'Drag on the waveform to choose a part. Ctrl + scroll to zoom.';

  @override
  String get extractHintTouch =>
      'Drag the two flags to choose a part, drag elsewhere to scroll.';

  @override
  String get extractZoomIn => 'Zoom in';

  @override
  String get extractZoomOut => 'Zoom out';

  @override
  String get extractZoomFit => 'Fit';

  @override
  String get extractHideNotice => 'Do not show again';

  @override
  String get extractSave => 'Save to My music';

  @override
  String get extractSaveProject => 'Save & add to the project';

  @override
  String get extractSaveReplace => 'Save & use as replacement music';

  @override
  String extractRunning(String percent) {
    return 'Extracting… $percent%';
  }

  @override
  String extractRunningEta(String percent, String seconds) {
    return 'Extracting… $percent% · about $seconds s left';
  }

  @override
  String get extractUpdate => 'Update the app to extract music';

  @override
  String get extractNoAudio =>
      'This video has no sound. Choose another source.';

  @override
  String get extractDisk =>
      'The disk is full, so it stopped. No broken song was made.';

  @override
  String extractFailed(String reason) {
    return 'Could not extract: $reason';
  }

  @override
  String extractSaved(String name) {
    return 'Saved “$name”';
  }

  @override
  String extractSourceName(String name) {
    return 'From a clip: $name';
  }

  @override
  String get musicTabMine => 'My music';

  @override
  String get musicTabLog => 'Log & bans';

  @override
  String get musicFilterFiles => 'Imported';

  @override
  String get musicFilterClips => 'From clips';

  @override
  String get musicSort => 'Sort';

  @override
  String get musicSortAdded => 'Newest';

  @override
  String get musicSortTitle => 'Name';

  @override
  String get musicSortDuration => 'Length';

  @override
  String musicTotal(String count, String size) {
    return '$count songs · $size';
  }

  @override
  String musicTotalKept(String size) {
    return '$size still kept for projects';
  }

  @override
  String get musicLicense => 'Licence note…';

  @override
  String get musicLicenseTitle => 'Licence note';

  @override
  String get musicLicenseHint => 'For example: bought, may be monetised';

  @override
  String get musicSource => 'Source and link…';

  @override
  String get musicSourceTitle => 'Source of the song';

  @override
  String get musicSourceName => 'Source name';

  @override
  String get musicSourceUrl => 'Link to the song page';

  @override
  String get mlogTitle => 'Banned music & source log';

  @override
  String get mlogTitleShort => 'Log & banned music';

  @override
  String get mlogShared => 'Shared with the team';

  @override
  String mlogYou(String name, String device) {
    return 'You: $name · $device';
  }

  @override
  String mlogYouUnconfirmed(String name, String device) {
    return 'You: $name (not confirmed) · $device';
  }

  @override
  String get mlogNoName => 'No name yet';

  @override
  String get mlogImport => 'Import file…';

  @override
  String get mlogExport => 'Export file…';

  @override
  String mlogLastImport(String time, String name) {
    return 'Last import: $time (from $name). It may be out of date: import the newest file before posting a video.';
  }

  @override
  String mlogLastImportShort(String time) {
    return 'Last import $time';
  }

  @override
  String get mlogNeverImported => 'No file of the team imported yet.';

  @override
  String get mlogSearch => 'Search title, artist, source';

  @override
  String mlogAll(String count) {
    return 'All $count';
  }

  @override
  String mlogFilter(String status, String count) {
    return '$status $count';
  }

  @override
  String get mlogBanned => 'Banned';

  @override
  String get mlogUnbanned => 'Ban lifted';

  @override
  String get mlogNormal => 'Normal';

  @override
  String get mlogColStatus => 'Status';

  @override
  String get mlogColSong => 'Song · artist';

  @override
  String get mlogColSource => 'Source';

  @override
  String get mlogColChange => 'Last change';

  @override
  String get mlogColHere => 'Here';

  @override
  String get mlogHasFile => 'has file';

  @override
  String get mlogNoMatch => 'No matching song';

  @override
  String get mlogOpenFull => 'Open in full';

  @override
  String get mlogClaim => 'Claim';

  @override
  String get mlogNote => 'Note';

  @override
  String get mlogDownloaded => 'Downloaded';

  @override
  String get mlogHere => 'On this machine';

  @override
  String get mlogFileHere => 'Has the file';

  @override
  String get mlogFileGone => 'No file';

  @override
  String get mlogProjects => 'Used in projects';

  @override
  String get mlogNone => 'None';

  @override
  String get mlogBan => 'Mark as claimed…';

  @override
  String get mlogUnban => 'Lift the ban…';

  @override
  String get mlogEdit => 'Edit source and note…';

  @override
  String get mlogOpenLog => 'Open the log & banned music';

  @override
  String get mlogHistory => 'History';

  @override
  String get mlogHistoryNote =>
      'Vietnam time. History is only added to, never edited or deleted.';

  @override
  String get mlogHistoryEmpty => 'No status change yet';

  @override
  String get mlogLifted => 'Ban lifted';

  @override
  String get mlogCheckClock => 'check the clock';

  @override
  String get mlogTeamNote =>
      'Lifting a ban reaches the team when they import the file.';

  @override
  String mlogUnbanTitle(String name) {
    return 'Lift the ban on “$name”?';
  }

  @override
  String get mlogUnbanWarning =>
      'The ban will be lifted for the whole team once their machines import the file or sync. This song has been claimed before.';

  @override
  String mlogLastBan(String who) {
    return 'Last banned by $who';
  }

  @override
  String get mlogUnbanAction => 'Lift the ban';

  @override
  String mlogBanTitle(String name) {
    return 'Mark “$name” as claimed';
  }

  @override
  String get mlogPlatform => 'Claimed on';

  @override
  String get mlogBanDate => 'Date of the claim';

  @override
  String get mlogBanWarning =>
      'The song will be hidden from the music pickers and its file deleted from My music on this machine. Projects that use it keep the file.';

  @override
  String mlogBanProjects(String count) {
    return '$count projects using it will show a warning.';
  }

  @override
  String get mlogBanAction => 'Ban this song';

  @override
  String get mlogReason => 'Reason (optional)';

  @override
  String get mlogYourName => 'Your name';

  @override
  String get mlogYourNameFrom =>
      'Taken from the account of this machine, you can change it. Written to the history, the team sees it.';

  @override
  String get mlogYourNameNeeded => 'Enter a name once, 1–50 characters';

  @override
  String get mlogDevice => 'Machine name';

  @override
  String mlogSignedBy(String who) {
    return 'Written to the history: $who';
  }

  @override
  String get mlogIdentityTitle => 'Your name and machine';

  @override
  String get mlogIdentityNote =>
      'Used for changes from now on. History already written stays as it is.';

  @override
  String mlogUnbanDone(String name) {
    return 'Ban lifted: “$name”';
  }

  @override
  String mlogBanDone(String name) {
    return 'Banned “$name”';
  }

  @override
  String get mlogBlockedTitle => 'This song is banned';

  @override
  String mlogBlockedBody(String file, String song, String claim) {
    return '“$file” matches a banned song: $song ($claim).';
  }

  @override
  String get mlogBlockedSame =>
      'The sound is exactly that of the banned song, so it cannot be added. Lift the ban in the list to use it again.';

  @override
  String get mlogBlockedName =>
      'Add it only if it is another song of the same name.';

  @override
  String get mlogShowHistory => 'Show history';

  @override
  String get mlogAddAnyway => 'Add anyway';

  @override
  String get mlogDoNotAdd => 'Do not add';

  @override
  String get mlogSumTitle => 'Team list imported';

  @override
  String get mlogSumNothing => 'Nothing new';

  @override
  String get mlogSumAdded => 'Records added';

  @override
  String get mlogSumUpdated => 'Records updated';

  @override
  String get mlogSumBanned => 'Newly banned';

  @override
  String get mlogSumUnbanned => 'Bans lifted';

  @override
  String get mlogSumConflicts => 'Conflicts settled';

  @override
  String get mlogSumBad => 'Bad lines (skipped)';

  @override
  String mlogSumLines(String count, String lines) {
    return '$count · line $lines';
  }

  @override
  String mlogSumOdd(String count) {
    return '$count records are dated more than 24 hours after this machine\'s clock. Check the clock of the other machine:';
  }

  @override
  String get mlogSumDone => 'Done';

  @override
  String get mlogErrText => 'The file is not UTF-8 text. Nothing was changed.';

  @override
  String get mlogErrHeader =>
      'This is not a music list of Autocut. Nothing was changed.';

  @override
  String get mlogErrNewer =>
      'This file is from a newer Autocut. Update the app. Nothing was changed.';

  @override
  String get mlogErrRead => 'Could not read or save. The list was not changed.';

  @override
  String get mlogErrSave => 'Could not write the file.';

  @override
  String mlogExported(String name) {
    return 'Exported $name';
  }

  @override
  String bannedInProject(String names) {
    return 'The project uses music that was claimed: $names';
  }

  @override
  String get bannedReplace => 'Replace';

  @override
  String get errNoMusic => 'There is no music clip to fit.';

  @override
  String get errNoMainClip => 'Add a video to the main track first.';

  @override
  String get errNotAudio => 'Only audio clips have a role.';

  @override
  String get errMusicBanned => 'This song is banned.';

  @override
  String get errMusicTracks => 'There are already 10 audio tracks here.';

  @override
  String get errRecordingGone => 'The recording was not found.';

  @override
  String get voiceTitle => 'Record voice';

  @override
  String get voiceMic => 'Microphone';

  @override
  String get voiceSystemMic => 'System default';

  @override
  String get voiceLevel => 'Level';

  @override
  String get voiceLevelOk => 'Good level';

  @override
  String get voiceLevelHigh => 'Too loud';

  @override
  String get voiceLevelTry => 'Say something to see the level';

  @override
  String get voiceCountIn => 'Count down 3 seconds';

  @override
  String get voiceCountShort => '3 s countdown';

  @override
  String get voiceHear => 'Hear the project (use headphones)';

  @override
  String get voiceHearShort => 'Hear project';

  @override
  String get voiceOn => 'On';

  @override
  String get voiceOff => 'Off';

  @override
  String voiceRecordAt(String time) {
    return 'Record from playhead $time';
  }

  @override
  String get voiceRecord => 'Record';

  @override
  String get voiceRecordAgain => 'Record another';

  @override
  String get voiceStop => 'Stop';

  @override
  String voiceRecording(String time) {
    return 'Recording $time';
  }

  @override
  String get voiceCounting => 'Get ready. Esc cancels.';

  @override
  String get voiceCancel => 'Cancel countdown';

  @override
  String voiceDone(String name, String time) {
    return 'Recorded “$name” ($time)';
  }

  @override
  String get voiceListen => 'Listen';

  @override
  String get voiceRedo => 'Discard and redo';

  @override
  String get voiceFinish => 'Done';

  @override
  String voiceClipName(String number) {
    return 'Voice $number';
  }

  @override
  String get voiceBusyEditing => 'Recording. Press Stop first.';

  @override
  String get voicePastEnd =>
      'Past the end of the video. This part will not be exported.';

  @override
  String get voiceNoClips =>
      'Add a video to the main track to be able to export';

  @override
  String get voiceDenied => 'The microphone is blocked.';

  @override
  String get voiceDeniedWindows => 'Settings › Privacy › Microphone';

  @override
  String get voiceDeniedMac =>
      'System Settings › Privacy & Security › Microphone';

  @override
  String get voiceDeniedIos => 'Settings › Autocut › Microphone';

  @override
  String get voiceDeniedOther =>
      'Settings › Apps › Autocut › Permissions › Microphone';

  @override
  String get voiceOpenSettings => 'Open settings';

  @override
  String get voiceNoMic => 'No microphone found. Plug one in to start.';

  @override
  String get voiceMicBusy => 'Another app is using the microphone.';

  @override
  String get voiceOpenFailed => 'The microphone could not be opened.';

  @override
  String get voiceUnsupported => 'This engine version cannot record yet.';

  @override
  String voiceLowDisk(String size, String minutes) {
    return '$size MB left, enough for about $minutes minutes.';
  }

  @override
  String get voiceStopDisk =>
      'Stopped because the disk is full. What was recorded is kept.';

  @override
  String get voiceStopWrite =>
      'Stopped because the file could not be written. What was recorded is kept.';

  @override
  String voiceStopMic(String time) {
    return 'The microphone was disconnected at $time. What was recorded is kept.';
  }

  @override
  String get voiceStopInterrupted =>
      'Recording stopped because the app was interrupted. What was recorded is kept.';

  @override
  String get voiceStopMax => 'Stopped at 60 minutes. Press Record to go on.';

  @override
  String get voiceBluetooth =>
      'Bluetooth headphones can delay the sound or make it less clear. Drag the clip if it is off.';

  @override
  String get voiceSilent =>
      'The recording is almost silent. Check the microphone.';

  @override
  String get voiceTooShort => 'The recording was too short and was dropped.';

  @override
  String voiceLost(String time) {
    return 'Recovered an unsaved recording ($time).';
  }

  @override
  String get voiceLostAdd => 'Add to timeline';

  @override
  String get voiceLostDrop => 'Discard';

  @override
  String get errNoOutput => 'The speakers could not be opened.';

  @override
  String get errRecordingInUse => 'This recording is still on the timeline.';

  @override
  String get tabMotion => 'Motion';

  @override
  String motionIn(String name) {
    return 'In · $name';
  }

  @override
  String motionOut(String name) {
    return 'Out · $name';
  }

  @override
  String get motionNone => 'None';

  @override
  String get motionFade => 'Fade';

  @override
  String get motionSlide => 'Slide';

  @override
  String get motionSlideUp => 'Slide up';

  @override
  String get motionSlideDown => 'Slide down';

  @override
  String get motionSlideLeft => 'Slide left';

  @override
  String get motionSlideRight => 'Slide right';

  @override
  String get motionZoom => 'Zoom';

  @override
  String get motionType => 'Typewriter';

  @override
  String get motionOther => 'Other';

  @override
  String get motionDirection => 'Direction';

  @override
  String get motionUp => 'Up';

  @override
  String get motionDown => 'Down';

  @override
  String get motionLeft => 'Left';

  @override
  String get motionRight => 'Right';

  @override
  String get motionLength => 'Duration';

  @override
  String get motionTry => 'Preview';

  @override
  String get motionApplyToTrack => 'Apply to all text on this track';

  @override
  String motionDone(String count) {
    return 'Applied to $count text clips';
  }

  @override
  String motionDoneLimited(String count, String limited) {
    return 'Applied to $count text clips; $limited got a shorter duration';
  }

  @override
  String motionLimited(String length, String now) {
    return 'The text clip lasts $length s. Limited to $now s.';
  }

  @override
  String motionRunning(String seconds) {
    return 'Runs $seconds s because the clip is short';
  }

  @override
  String get motionTitleStill =>
      'The yellow highlight title stands still for the whole clip.';

  @override
  String get motionNewer => 'This motion needs a newer version of the app';

  @override
  String motionForTexts(String count) {
    return 'Applies to $count text clips';
  }

  @override
  String get layerTitle => 'Layer';

  @override
  String layerOf(String n, String total) {
    return 'Layer $n / $total';
  }

  @override
  String get layerUp => 'Up one';

  @override
  String get layerDown => 'Down one';

  @override
  String get layerTop => 'To the top';

  @override
  String get layerBottom => 'To the bottom';

  @override
  String get layerSize => 'Size';

  @override
  String get layerCover => 'Cover the whole video';

  @override
  String layerEndsBefore(String seconds) {
    return 'The layer ends $seconds seconds before the video';
  }

  @override
  String layerEndsAfter(String seconds) {
    return 'The layer ends $seconds seconds after the video';
  }

  @override
  String get layerPastEnd =>
      'The part after the end of the video is not exported';

  @override
  String get layerNeedsMain =>
      'Add a clip to the main track to export the video';

  @override
  String get layerUseLayout => 'Several parts of the same clip? Use';

  @override
  String get layerGoto => 'Go to this layer';

  @override
  String get layerPickOne =>
      'Select one layer to edit its position, rotation, crop and order';

  @override
  String get layerNew => 'New layer';

  @override
  String get layerGapChip => 'ends apart from the video';

  @override
  String get layerSoundOnly => 'This file has sound only.';

  @override
  String get layerAddToAudio => 'Add to an audio track';

  @override
  String get layerPoolEmpty =>
      'No media yet. Import a picture or a video to lay over.';

  @override
  String get layerPickMedia =>
      'Pick a picture or a video in the media pool first.';

  @override
  String get layerAdd => 'Add a layer';

  @override
  String get layerMenuPlace => 'Place at…';

  @override
  String get layerToMain => 'Move to the main track';

  @override
  String get mediaAddAsLayer => 'Add as a layer';

  @override
  String get toolLayer => 'Layer';

  @override
  String get opacityHidden => 'The picture is hidden; the sound still plays';

  @override
  String get anchorTopLeft => 'Top left corner';

  @override
  String get anchorTop => 'Top edge';

  @override
  String get anchorTopRight => 'Top right corner';

  @override
  String get anchorLeft => 'Left edge';

  @override
  String get anchorCenter => 'Centre';

  @override
  String get anchorRight => 'Right edge';

  @override
  String get anchorBottomLeft => 'Bottom left corner';

  @override
  String get anchorBottom => 'Bottom edge';

  @override
  String get anchorBottomRight => 'Bottom right corner';

  @override
  String get errLayerLimit => 'There are already 10 layers here.';

  @override
  String get errNotText => 'Only text clips can do this';

  @override
  String get errNotVisual => 'This clip has no picture';

  @override
  String get errNotOverlay => 'Only layers can do this';

  @override
  String get errNotImage => 'Only pictures can do this';

  @override
  String get errBadValue => 'Invalid value';

  @override
  String get pkgExport => 'Export project package…';

  @override
  String get pkgExportTitle => 'Export project package';

  @override
  String get pkgExportSubtitle =>
      'One file with the project and its media, to open on another device';

  @override
  String get pkgImport => 'Import project package…';

  @override
  String get pkgImportTitle => 'Import project package';

  @override
  String get pkgNeedUpdate => 'Update the app to use project packages';

  @override
  String pkgContents(int clips, int media) {
    return '$clips clips · $media media files';
  }

  @override
  String get pkgKind => 'Package type';

  @override
  String get pkgFull => 'Complete';

  @override
  String get pkgFullNote =>
      'Original media, untouched. Edit and export on the other device as on this one.';

  @override
  String get pkgUsed => 'Used parts only';

  @override
  String get pkgUsedNote =>
      'Only what the timeline uses, plus 2 seconds on each side. On the other device clips cannot get longer than that, and auto editing cannot run again.';

  @override
  String get pkgNotYet => 'Not in this version yet';

  @override
  String pkgAbout(String size) {
    return '≈ $size';
  }

  @override
  String get pkgFolder => 'Save to';

  @override
  String get pkgPickFolder => 'Choose where to save the package';

  @override
  String pkgFree(String size) {
    return '$size free';
  }

  @override
  String get pkgFileName => 'File name';

  @override
  String get pkgNameReplaced =>
      'Characters a file name cannot have were changed to “_”';

  @override
  String get pkgNameEmpty => 'Enter a file name';

  @override
  String get pkgThorough => 'Check the whole package after export';

  @override
  String get pkgThoroughNote =>
      'Reads the whole package again to be sure; takes almost twice as long';

  @override
  String get pkgChecks => 'Before you export';

  @override
  String get pkgEstimating => 'Working out the size…';

  @override
  String pkgMissing(int count, int clips, String names) {
    return '$count media files not found ($clips clips): $names';
  }

  @override
  String get pkgMissingNote =>
      'If you go on, these clips are marked “missing file”; they can be relinked on the other device.';

  @override
  String pkgDiskOk(String need, String free) {
    return 'Enough space: $need needed (with 5% to spare), $free free';
  }

  @override
  String pkgDiskLow(String need, String free) {
    return 'Not enough space here: $need needed (with 5% to spare), $free free. Choose another place.';
  }

  @override
  String pkgTooLarge(String max, String size) {
    return 'This drive holds files up to $max; the package is $size. The app does not split packages, choose another place.';
  }

  @override
  String get pkgPartial =>
      'This project has only parts of its media, so a complete package cannot be made.';

  @override
  String get pkgFullGone =>
      'The complete original media are not on this device';

  @override
  String get pkgUsedHere => 'The parts of the media that are on this device';

  @override
  String get pkgPartialKept =>
      'This project has only parts of its media, and so will the package. Relink the original media on a device that has them to lift the limit.';

  @override
  String pkgWhole(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files still go in whole',
      one: '1 file still goes in whole',
    );
    return '$_temp0, because nearly all of it is used or its format cannot be split: $names';
  }

  @override
  String pkgSwitchUsed(String size) {
    return 'Use “Used parts only” ($size)';
  }

  @override
  String get pkgDonePartial =>
      'The package has only the media around the used parts. Making a clip longer than that needs the original media.';

  @override
  String get pkgDoneWhole =>
      'Every file went in whole, so the package has all the media.';

  @override
  String get partialMedia => 'Partial media';

  @override
  String get partialMediaTip =>
      'Imported from a “Used parts only” package: only the media around the used parts are here';

  @override
  String get partialMediaLimit =>
      'The package holds only part of the media. This needs the original media.';

  @override
  String get trimPackageEnd => 'end of the media in the package';

  @override
  String trimPackageEndBy(String seconds) {
    return '+$seconds s · end of the media in the package';
  }

  @override
  String pkgFonts(int count, String names) {
    return 'The project uses $count fonts of this computer ($names). Fonts are not in the package; a device without them shows a replacement.';
  }

  @override
  String get pkgOpenNote => 'The project is open and will be saved first';

  @override
  String get pkgPrivacy =>
      'The package holds all media and captions of the project; think about where you send it. It has no password.';

  @override
  String get pkgDoExport => 'Export';

  @override
  String get pkgErrPlace => 'This place cannot be used. Choose another folder.';

  @override
  String get pkgErrProject =>
      'The project could not be read. Open it to check, then try again.';

  @override
  String get pkgBusy =>
      'Only one package can be exported or imported at a time. Wait for it or cancel it, then try again.';

  @override
  String get pkgStepSave => 'Save the project';

  @override
  String get pkgStepCopy => 'Project data and media';

  @override
  String get pkgStepFinalize => 'Quick check';

  @override
  String get pkgStepVerify => 'Full check';

  @override
  String get pkgSaving => 'Saving the project…';

  @override
  String pkgPacking(int pct) {
    return 'Packing… $pct%';
  }

  @override
  String pkgVerifying(int pct) {
    return 'Checking the package… $pct%';
  }

  @override
  String pkgImporting(int pct) {
    return 'Importing… $pct%';
  }

  @override
  String get pkgCancelling => 'Cancelling…';

  @override
  String get pkgFinishing => 'Finishing…';

  @override
  String pkgOf(String done, String total) {
    return '$done / $total';
  }

  @override
  String pkgSpeed(String size) {
    return '$size/s';
  }

  @override
  String get pkgBackground => 'Run in background';

  @override
  String get pkgKeepOpen => 'Keep the app open until it is done.';

  @override
  String get pkgCancelNote =>
      'Cancelling deletes the unfinished file; the project stays as it is.';

  @override
  String get pkgCancelCheckNote =>
      'The package is written. Cancelling the check keeps it.';

  @override
  String get pkgCancelImportNote =>
      'Cancelling deletes everything written; no unfinished project is left.';

  @override
  String get pkgCancelled => 'Cancelled, nothing unfinished was left behind';

  @override
  String pkgDone(String size) {
    return 'Package exported · $size';
  }

  @override
  String pkgDoneRenamed(String name) {
    return 'The name was taken, so it was saved as “$name”.';
  }

  @override
  String get pkgVerified => 'The whole package was checked.';

  @override
  String get pkgVerifySkipped =>
      'The package was not fully checked because you stopped the check.';

  @override
  String get pkgFinish => 'Done';

  @override
  String get pkgExportFailed => 'The package was not exported';

  @override
  String get pkgImportFailed => 'The package was not imported';

  @override
  String get pkgExportAgain => 'Export again';

  @override
  String get pkgErrSave =>
      'The project could not be saved, so no package was made. Check the free space and try again.';

  @override
  String get pkgErrDisk =>
      'The drive ran out of space. The unfinished file was deleted; the project is not affected.';

  @override
  String get pkgErrTooLarge =>
      'This drive cannot hold a file this large. The unfinished file was deleted; choose another place.';

  @override
  String get pkgErrChanged =>
      'A media file changed while it was being packed, so the export stopped. Wait until that file is finished, then export again.';

  @override
  String get pkgErrWrite =>
      'A file could not be read or written. Check the drive and the place, then try again.';

  @override
  String get pkgErrOffline =>
      'A media file has just gone missing. Go back to see which one.';

  @override
  String get pkgErrName =>
      'This name belongs to a media file of the project. Choose another name or place.';

  @override
  String pkgErrVerify(String name) {
    return 'The package was damaged when read again. It was renamed “$name” so nobody uses it; export again.';
  }

  @override
  String pkgErrVerifyParts(String names) {
    return 'Damaged: $names';
  }

  @override
  String get pkgErrOther => 'Something went wrong with the package. Try again.';

  @override
  String get pkgInspecting => 'Checking the package…';

  @override
  String get pkgNotPackage =>
      'This is not a valid project package. Choose one exported from Autocut.';

  @override
  String get pkgTooNew =>
      'The package was made by a newer version of the app. Update the app to open it.';

  @override
  String pkgTooNewFrom(String version) {
    return 'Exported from Autocut $version.';
  }

  @override
  String get pkgDamaged =>
      'The package is damaged or was not fully copied. No project was made. Copy the file again.';

  @override
  String get pkgReadError =>
      'This file could not be read. Check the drive or the permission, then try again.';

  @override
  String get pkgFrom => 'Exported from';

  @override
  String get pkgMediaLabel => 'Media';

  @override
  String pkgFiles(int count) {
    return '$count files';
  }

  @override
  String get pkgNeed => 'Needed after import';

  @override
  String pkgRoomOk(String need, String free) {
    return 'Enough space: $need and 1 GB to spare needed, $free free';
  }

  @override
  String pkgRoomLow(String need, String free) {
    return '$need needed (with 1 GB to spare), $free free. Free up some space and try again.';
  }

  @override
  String pkgExists(String name) {
    return 'This project is already here. A new project “$name” will be made; the one you have stays as it is.';
  }

  @override
  String pkgImportSuffix(String date) {
    return 'imported $date';
  }

  @override
  String pkgSourceMissing(int count) {
    return '$count media files were already missing on the other device; they can be relinked after the import.';
  }

  @override
  String get pkgTruncated =>
      'The package was not fully copied, media may be missing. It is better to copy the file again.';

  @override
  String get pkgUnsupported =>
      'Parts of the project cannot be used in this version of the app. Their data is kept.';

  @override
  String get pkgDoImport => 'Import';

  @override
  String get pkgOtherFile => 'Choose another file…';

  @override
  String pkgAskTitle(int count) {
    return '$count media files in the package are damaged';
  }

  @override
  String pkgAskNote(int clips) {
    return '$clips clips will show “missing file” and can be relinked later.';
  }

  @override
  String get pkgAskCancel => 'Cancel the import';

  @override
  String get pkgAskRest => 'Import the rest';

  @override
  String pkgImported(String name) {
    return 'Imported “$name”';
  }

  @override
  String pkgSummaryMedia(int count, String size) {
    return '$count media files · $size';
  }

  @override
  String pkgReused(int count) {
    return '$count files were already here and are used again';
  }

  @override
  String pkgStillMissing(int count, int clips, String names) {
    return '$count media files missing ($clips clips): $names';
  }

  @override
  String pkgFontsMissing(int count, String names) {
    return '$count fonts are not on this device: $names. Texts use a replacement.';
  }

  @override
  String get pkgOpenProject => 'Open project';

  @override
  String pkgDeleteAsk(String size) {
    return 'Delete the package file to free up $size?';
  }

  @override
  String get pkgDeleteNote =>
      'The app has everything it needs; the package file is no longer needed on this device.';

  @override
  String get pkgKeep => 'Keep';

  @override
  String get pkgDelete => 'Delete the package';

  @override
  String pkgDeleted(String size) {
    return 'Package deleted, $size freed. If the original is still in the Files app, delete it there.';
  }

  @override
  String get pkgDeleteFailed =>
      'The package could not be deleted. Delete it in the Files app.';

  @override
  String get pkgErrImportDisk =>
      'The device ran out of space. What was written was deleted; no project was made.';

  @override
  String get pkgErrImportRead =>
      'The package could not be read or the copy not written. What was written was deleted; try again.';

  @override
  String pkgBarExport(String name, int pct) {
    return 'Exporting “$name” · $pct%';
  }

  @override
  String pkgBarImport(String name, int pct) {
    return 'Importing “$name” · $pct%';
  }

  @override
  String pkgBarAsk(String name) {
    return 'Import of “$name”: damaged media, your choice is needed';
  }

  @override
  String pkgBarExported(String name) {
    return 'Exported “$name”';
  }

  @override
  String pkgBarFailed(String name) {
    return 'Problem with the package “$name”';
  }

  @override
  String get pkgView => 'View';

  @override
  String pkgOpenAsk(String name) {
    return 'Open “$name”?';
  }

  @override
  String pkgOpenAskNote(String current) {
    return 'The open project “$current” will be saved and closed.';
  }

  @override
  String get pkgOpenExporting =>
      'A video of the open project is being exported. Wait for it, then open this project from the list.';

  @override
  String get pkgDrop => 'Drop to import a project package';

  @override
  String get pkgDropNote =>
      'Makes a new project; the ones you have stay as they are';

  @override
  String get pkgDropOnly =>
      'Only project packages (.acpkg) can be dropped here';

  @override
  String get pkgDropOne => 'One package at a time; this is the first one';

  @override
  String get pkgDeleteMedia =>
      'Also delete the media imported with the package';

  @override
  String pkgDeleteMediaNote(String size) {
    return 'Frees up $size. These are copies the app made on import, not your originals.';
  }

  @override
  String get pkgDeleteChecking => 'Checking the media of the project…';

  @override
  String get pkgDeletePacking =>
      'This project is being packed. Wait for it or cancel it, then delete.';

  @override
  String get pkgFromPackage => 'From a package';

  @override
  String pkgImportedAt(String time) {
    return 'Imported from a package $time';
  }

  @override
  String get projectInfo => 'Project info';

  @override
  String get relink => 'Relink';

  @override
  String get relinkMenu => 'Relink…';

  @override
  String get relinkTitle => 'Relink media files';

  @override
  String get relinkHint =>
      'Pick the original file of each media. Others whose original is in the same folder are linked too.';

  @override
  String get relinkPick => 'Choose file…';

  @override
  String get relinkRowDone => 'Linked';

  @override
  String relinkDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files linked',
      one: '1 file linked',
    );
    return '$_temp0';
  }

  @override
  String relinkCut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count clips were cut because the new file is shorter: check them',
      one: '1 clip was cut because the new file is shorter: check it',
    );
    return '$_temp0';
  }

  @override
  String get relinkReading => 'Checking the file…';

  @override
  String get relinkFailed => 'Could not relink';

  @override
  String relinkUnreadable(String name, String reason) {
    return '$name: $reason.';
  }

  @override
  String get relinkOtherLengthTitle => 'Different length';

  @override
  String relinkOtherLength(String now, String was, String seconds) {
    return 'The new file is $now long, the old one $was ($seconds s apart). Cuts may no longer match the content.';
  }

  @override
  String get relinkOtherFileTitle => 'This is another file';

  @override
  String relinkOtherFile(String file, String name) {
    return '$file is not the original of $name; only the length matches. Picture and sound may differ from what was edited.';
  }

  @override
  String relinkOtherKind(String name, String want, String file, String got) {
    return '$name is $want, but $file is $got. Choose a file of the same kind.';
  }

  @override
  String get relinkUse => 'Use anyway';

  @override
  String get relinkOther => 'Choose another file';

  @override
  String get relinkExporting =>
      'A video is being exported. Wait for it or cancel it, then relink.';

  @override
  String get relinkPacking =>
      'This project is being packed. Wait for it or cancel it, then relink.';

  @override
  String missingMediaBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips are missing their files',
      one: '1 clip is missing its file',
      zero: 'Media files are missing',
    );
    return '$_temp0';
  }

  @override
  String get avolVoice => 'Lower music under speech';

  @override
  String avolVoiceHint(String level) {
    return 'While someone speaks the music is at $level';
  }

  @override
  String get avolTitle => 'Volume by scene';

  @override
  String get avolModeVoice => 'Under speech';

  @override
  String get avolModeScenes => 'By scene';

  @override
  String get avolNeedUpdate =>
      'Update the app to adjust the music automatically';

  @override
  String avolSearching(String percent) {
    return 'Looking for speech… $percent%';
  }

  @override
  String avolApplied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count points',
      one: '1 point',
    );
    return '✓ Applied · $_temp0';
  }

  @override
  String avolManual(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count points',
      one: '1 point',
    );
    return '$_temp0 by hand';
  }

  @override
  String get avolEdited => 'edited by hand';

  @override
  String get avolIntroVoice =>
      'The app finds where someone speaks and lowers the music there. It runs on this device; you can keep editing.';

  @override
  String get avolIntroScenes =>
      'The app divides the video into speech, timelapse and b-roll and sets the music level of each. It runs on this device; you can keep editing.';

  @override
  String get avolApply => 'Apply levels';

  @override
  String get avolReapply => 'Apply again';

  @override
  String get avolClear => 'Delete all points';

  @override
  String get avolStale => 'The scenes changed';

  @override
  String get avolStepNote => 'Applying is one undo step';

  @override
  String get avolLevels => 'Levels';

  @override
  String get avolLevelsEdit => 'Edit ›';

  @override
  String get avolLevelsTitle => 'Music levels by scene';

  @override
  String get avolLevelsNote => 'Multiplied by the volume of the clip.';

  @override
  String get avolLevelsScope =>
      'Shared by all projects. Clips keep their old levels until you apply again.';

  @override
  String get avolLevelsDefault => 'Restore defaults';

  @override
  String avolLevelsLow(String level) {
    return 'The level under speech, $level, is below 0.1: the music is almost gone. The app does not apply less than 0.1.';
  }

  @override
  String get avolRowSpeech => 'Under speech';

  @override
  String get avolRowBroll => 'B-roll without speech';

  @override
  String get avolRowQuiet => 'No speech';

  @override
  String get avolRowFilm => 'Film scene';

  @override
  String get avolKindSpeech => 'Speech';

  @override
  String get avolKindQuiet => 'No speech';

  @override
  String get avolKindBroll => 'B-roll';

  @override
  String get avolKindTimelapse => 'Timelapse';

  @override
  String get avolKindTeaser => 'Teaser';

  @override
  String get avolKindMontage => 'Montage';

  @override
  String get avolKindMagic => 'Magic';

  @override
  String get avolKindFilm => 'Film';

  @override
  String get avolStrip => 'Scenes';

  @override
  String get avolSceneHere => 'Scene at the playhead';

  @override
  String get avolSceneAuto => 'found';

  @override
  String get avolSceneManual => 'by hand';

  @override
  String get avolSceneReset => 'As found';

  @override
  String get avolSceneNote =>
      'Changing it sets this part by hand (◤ on the Scenes strip). Apply again for the music to follow.';

  @override
  String get avolSceneNone => 'No scene at the playhead yet';

  @override
  String get avolPoint => 'Selected point';

  @override
  String get avolPointNone =>
      'Click a point on the volume line to change it. Alt+click adds one.';

  @override
  String get avolPointNoneTouch =>
      'Tap a point on the volume line to change it. Press and hold the line to add one.';

  @override
  String get avolPointTime => 'Time';

  @override
  String get avolPointLevel => 'Level';

  @override
  String get avolPointDelete => 'Delete point';

  @override
  String get avolPointSet => 'Set level…';

  @override
  String get avolPointScene => 'Back to the scene level';

  @override
  String get avolPointPrev => 'Previous point';

  @override
  String get avolPointNext => 'Next point';

  @override
  String get avolPointAdd => 'Add a point at the playhead';

  @override
  String get avolLess => '0.05 lower';

  @override
  String get avolMore => '0.05 higher';

  @override
  String get avolSilent => 'silent';

  @override
  String avolLevelAt(String level) {
    return 'Music level at the playhead: $level';
  }

  @override
  String avolChipScenes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count points',
      one: '1 point',
    );
    return 'by scene · $_temp0';
  }

  @override
  String avolChipVoice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count points',
      one: '1 point',
    );
    return 'under speech · $_temp0';
  }

  @override
  String avolChipManual(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count points',
      one: '1 point',
    );
    return '$_temp0';
  }

  @override
  String get avolChipStale => 'scenes changed';

  @override
  String avolDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count volume points',
      one: '1 volume point',
    );
    return '$_temp0 set';
  }

  @override
  String get avolNoSpeech => 'No speech found';

  @override
  String avolUnheard(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips',
      one: '1 clip',
    );
    return '$_temp0 could not be listened to (missing or unreadable), taken as silent: $names';
  }

  @override
  String avolSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count replacement songs',
      one: '1 replacement song',
    );
    return '$_temp0 of regions left alone';
  }

  @override
  String avolKept(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count points',
      one: '1 point',
    );
    return '$_temp0 made by hand kept';
  }

  @override
  String get avolClamped => 'the level under speech was raised to 0.1';

  @override
  String get avolCleared => 'Volume points deleted';

  @override
  String get avolResetTitle => 'Set the music clip to 100%?';

  @override
  String avolResetBody(String percent) {
    return 'The music clip is at $percent%. Applied levels are multiplied by it, so the music would be lower than the table says.';
  }

  @override
  String get avolResetYes => 'Set to 100%';

  @override
  String avolResetNo(String percent) {
    return 'Keep $percent%';
  }

  @override
  String get avolKeepTitle => 'Apply to the current scenes again?';

  @override
  String avolKeepBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count points',
      one: '1 point',
    );
    return 'You changed $_temp0 by hand. Keep them, or make all points again?';
  }

  @override
  String get avolOverwrite => 'Overwrite all';

  @override
  String get avolKeep => 'Keep my points';

  @override
  String get avolEnabled => 'Use the volume line';

  @override
  String get avolAll => 'Apply to all music clips';

  @override
  String avolSceneItem(String kind, String level) {
    return '$kind · level $level';
  }

  @override
  String get errAvolOutdated =>
      'The video keeps changing. Stop editing, then apply again.';

  @override
  String get errAvolRunning => 'Still looking for speech for the last run';

  @override
  String get errBadGain => 'The level must be between 0 and 2';

  @override
  String get errPointGone => 'This volume point is gone';

  @override
  String get errNoKeyframes => 'The clip has no volume points';

  @override
  String get tsPhone =>
      'Automatic talkshow editing is only available on computers (Windows, macOS)';

  @override
  String get tsNeedUpdate => 'Update the app to use automatic talkshow editing';

  @override
  String get tsSessions => 'Lives';

  @override
  String get tsNew => 'New live';

  @override
  String get tsPickFiles => 'Choose files…';

  @override
  String get tsDrop => 'Drop files to add lives';

  @override
  String get tsDropNote =>
      'Drop one or more files on the window. Each file is one live.';

  @override
  String get tsEmptyTitle => 'No lives yet';

  @override
  String get tsEmptyBody =>
      'Choose a recording of a live (4 hours at most). The app finds each question and answer; you review them before any project is made.';

  @override
  String get tsAdding => 'Reading the file…';

  @override
  String tsAddFailed(String name, String reason) {
    return 'Could not add $name: $reason';
  }

  @override
  String get tsKnown => 'This source is already in the list';

  @override
  String get tsNoVideo => 'the file has no picture';

  @override
  String get tsNoAudio => 'the file has no sound';

  @override
  String get tsUnreadable => 'the file cannot be read';

  @override
  String get tsStWaiting => 'Not started';

  @override
  String get tsStQueued => 'Waiting';

  @override
  String get tsStAnalyzing => 'Analysing';

  @override
  String get tsStInterrupted => 'Interrupted';

  @override
  String get tsStReady => 'Ready to review';

  @override
  String get tsStCreated => 'Projects made';

  @override
  String get tsStNoQuestions => 'No questions';

  @override
  String get tsStNoSpeech => 'No speech';

  @override
  String get tsStFailed => 'Failed';

  @override
  String get tsStDamaged => 'Damaged data';

  @override
  String get tsStTooLong => 'Longer than 4 hours';

  @override
  String tsQueuedNote(int count) {
    return 'Runs after $count other(s)';
  }

  @override
  String tsReadyNote(int count, int flagged) {
    return '$count proposals · $flagged to check';
  }

  @override
  String get tsRunNext => 'Run this one next';

  @override
  String get tsRelink => 'Relink the source…';

  @override
  String get tsDelete => 'Delete the live';

  @override
  String tsDeleteTitle(String name) {
    return 'Delete live $name?';
  }

  @override
  String get tsDeleteBody =>
      'Its proposals and your changes are lost. The source file and the projects made from it stay.';

  @override
  String get tsDamagedBody =>
      'The review data of this live cannot be read. Other lives are not affected. Delete it and add the source again.';

  @override
  String get tsDamagedDelete => 'Delete the damaged data';

  @override
  String get tsSource => 'Source';

  @override
  String get tsLiveDate => 'Day of the live (Vietnam time)';

  @override
  String get tsDateFromName => 'From the file name. You can change it.';

  @override
  String get tsDateFromFile =>
      'From the date of the file: please check it. You can change it.';

  @override
  String get tsDateTyped => 'Typed by you';

  @override
  String get tsDateBad => 'Type the day as MM/DD/YYYY';

  @override
  String tsNames(String project, String file) {
    return 'Names: $project and $file…';
  }

  @override
  String get tsFrame => 'Source frame';

  @override
  String tsFrameWhole(String size) {
    return 'Source $size: the whole frame is used.';
  }

  @override
  String tsFrameCrop(String size, String left, String right) {
    return 'Source $size: $left–$right% of the width is kept, nothing is encoded again.';
  }

  @override
  String get tsRules => 'Rules…';

  @override
  String get tsRulesChanged => 'Using changed rules';

  @override
  String get tsRulesDefault => 'Using the default rules';

  @override
  String get tsPreflight => 'Before it starts';

  @override
  String get tsModelOk => 'The Vietnamese speech model is installed';

  @override
  String get tsModelMissing => 'The Vietnamese speech model is missing';

  @override
  String tsDiskOk(String free) {
    return 'Free space: $free';
  }

  @override
  String tsDiskLow(String free, String need) {
    return 'Only $free left: the analysis needs at least $need';
  }

  @override
  String tsTooLong(String length) {
    return 'The source is $length long: 4 hours at most are supported. Cut it into parts of 4 hours or less and run each part.';
  }

  @override
  String get tsLocalNote =>
      'Runs in the background on this machine. Nothing is sent anywhere, and you can go on editing.';

  @override
  String get tsStart => 'Start the analysis';

  @override
  String get tsResume => 'Continue';

  @override
  String tsStartAll(int count) {
    return 'Start all ($count)';
  }

  @override
  String get tsInterruptedNote =>
      'The app was closed during the analysis. What was recognised is kept, so continuing is faster.';

  @override
  String tsAnalyzingTitle(String name) {
    return 'Analysing live $name';
  }

  @override
  String tsQueuedTitle(String name) {
    return 'Live $name is waiting';
  }

  @override
  String get tsBusyNote =>
      'Waiting for another speech recognition of the app to finish.';

  @override
  String tsEtaMin(int count) {
    return 'About $count min left';
  }

  @override
  String get tsEtaSoon => 'Less than a minute left';

  @override
  String get tsStepSpeech => 'Recognising speech, word by word';

  @override
  String get tsStepMeasure => 'Measuring loudness and brightness';

  @override
  String get tsStepSave => 'Saving';

  @override
  String get tsStepFind => 'Finding questions with the rules';

  @override
  String get tsCancel => 'Cancel the analysis';

  @override
  String get tsCancelNote =>
      'Nothing is made when you cancel, and unfinished results are not used.';

  @override
  String get tsCancelling => 'Cancelling…';

  @override
  String tsCancelTitle(String name) {
    return 'Cancel the analysis of live $name?';
  }

  @override
  String get tsCancelBody =>
      'Nothing is made. Speech that was recognised is kept, so that the next time is faster.';

  @override
  String get tsKeepGoing => 'Keep analysing';

  @override
  String get tsBackground => 'Run in the background';

  @override
  String tsFailed(String reason) {
    return 'The analysis stopped: $reason. Unfinished results are not used.';
  }

  @override
  String get tsRetry => 'Try again';

  @override
  String get tsErrMissing => 'the source file was not found';

  @override
  String get tsErrDisk => 'the disk is full';

  @override
  String get tsErrModel => 'the Vietnamese speech model is missing';

  @override
  String tsErrOther(String code) {
    return 'the source could not be read ($code)';
  }

  @override
  String get tsOtherSource =>
      'This file is not the source that was analysed, so it cannot be linked.';

  @override
  String tsNoSpeechTitle(String name) {
    return 'No speech in live $name';
  }

  @override
  String get tsNoSpeechBody =>
      'No clips. You can make a 16:9 project with the whole source and edit it yourself.';

  @override
  String tsNoQTitle(String name) {
    return 'No question was heard in live $name';
  }

  @override
  String get tsNoQBody =>
      'There is speech, but nothing that sounds like a question.';

  @override
  String get tsWholeProject => 'Make a project of the whole source';

  @override
  String tsSeeDropped(int count) {
    return 'See the dropped ones ($count)';
  }

  @override
  String get tsManualClip => 'Clip by hand';

  @override
  String tsReadyTitle(String name) {
    return 'Live $name is ready';
  }

  @override
  String get tsReview => 'Review';

  @override
  String get tsOpenHighlight => 'Open the highlight project';

  @override
  String get tsOpenLong => 'Open the long talkshow';

  @override
  String get tsOpenLive => 'Back to the live';

  @override
  String get tsFromMedia => 'Make a talkshow from this file';

  @override
  String tsSharedMutes(int count) {
    return 'Another project of this live mutes $count place(s) that are still heard here.';
  }

  @override
  String get tsSharedTake => 'Mute them here too';

  @override
  String get tsSharedLater => 'Later';

  @override
  String tsSharedMenu(int count) {
    return 'Mute like the other project of this live ($count)';
  }

  @override
  String get tsOpenSource => 'Open the whole-source project';

  @override
  String tsMadeNames(String names) {
    return 'Made: $names';
  }

  @override
  String get tsProjectGone => 'This project is no longer in the list';

  @override
  String tsBarRunning(String name, int percent) {
    return 'Analysing live $name: $percent%';
  }

  @override
  String tsBarReady(String name, int count) {
    return 'Live $name is ready · $count proposals';
  }

  @override
  String tsBarNone(String name) {
    return 'Live $name: no questions';
  }

  @override
  String tsBarFailed(String name) {
    return 'The analysis of live $name failed';
  }

  @override
  String get tsOpen => 'Open';

  @override
  String get tsRulesTitle => 'Rules';

  @override
  String get tsRulesNote =>
      'Used for every live on this machine. A reviewed live only changes when you run the rules again.';

  @override
  String get tsRBrightness => 'Tell talk from the rest by brightness';

  @override
  String get tsRDark => 'It is talk when the brightness is below';

  @override
  String get tsRMin => 'Shortest (seconds)';

  @override
  String get tsRShort => '“Short” below (seconds)';

  @override
  String get tsRMax => 'Flagged as long above (seconds)';

  @override
  String get tsRHead => 'Room before the first word (seconds)';

  @override
  String get tsRTail => 'Room after the last word (seconds)';

  @override
  String get tsRLimit => 'Limit the clips that are selected';

  @override
  String get tsRLimitN => 'At most';

  @override
  String get tsRCrop => 'Crop of landscape sources wider than 16:9';

  @override
  String get tsRCropAuto => '16:9 from the middle';

  @override
  String get tsRCropHand => 'Keep from … to … % of the width';

  @override
  String get tsRWords => 'Word lists';

  @override
  String get tsRWordsNote => 'One per line. * stands for 0–3 words.';

  @override
  String get tsRNames => 'Names';

  @override
  String get tsRNamesNote =>
      'One per line: heard = right. Example: Bi Bo, Bee Bo = BiBo';

  @override
  String tsRNamesBad(int line) {
    return 'Line $line is not “heard = right”';
  }

  @override
  String get tsROrder => 'Needed: shortest ≤ “Short” ≤ long';

  @override
  String get tsRReset => 'Defaults';

  @override
  String get tsRSave => 'Save';

  @override
  String get tsWStrong => 'Sure signs of a question';

  @override
  String get tsWWeak => 'Weak signs of a question';

  @override
  String get tsWLead => 'Openings that are dropped';

  @override
  String get tsWTrail => 'Endings that are dropped';

  @override
  String get tsWAnswerEnd => 'Moves on (ends the answer)';

  @override
  String get tsWSong => 'Answers with a song';

  @override
  String get tsWDrop => 'Dropped (words that come together, joined by +)';

  @override
  String get tsWSuggest => 'Suggested to drop';

  @override
  String get tsWPhone => 'Phone calls';

  @override
  String get tsWEnd => 'End of the talk';

  @override
  String get tsWLong => 'Left out of the long version';

  @override
  String get tsProposals => 'Proposals';

  @override
  String tsTabMain(int count) {
    return 'Proposals $count';
  }

  @override
  String tsTabShort(int count) {
    return 'Short $count';
  }

  @override
  String tsTabDropped(int count) {
    return 'Dropped $count';
  }

  @override
  String get tsTabShortTip => 'Short: your call';

  @override
  String get tsFAll => 'All';

  @override
  String tsFFlagged(int count) {
    return 'Flagged $count';
  }

  @override
  String tsFUnseen(int count) {
    return 'Not opened $count';
  }

  @override
  String tsPicked(int count, String length) {
    return '$count selected · $length in all';
  }

  @override
  String get tsPickAll => 'Select all';

  @override
  String get tsPickNone => 'Select none';

  @override
  String get tsNoneHere => 'Nothing here';

  @override
  String get tsNoneFilter => 'Nothing matches the filter';

  @override
  String get tsRestore => 'Restore';

  @override
  String tsFlOver(String length) {
    return 'Longer than $length';
  }

  @override
  String get tsFlNext => 'The end touches the next question';

  @override
  String get tsFlSong => 'Answered with a song';

  @override
  String get tsFlUnclear => 'Unclear question';

  @override
  String get tsFlAnti => 'Suggested to drop: anti';

  @override
  String get tsFlOne => 'Suggested to drop: one-line answer';

  @override
  String get tsFlPhone => 'Suggested to drop: phone call';

  @override
  String get tsFlEdge => 'Estimated edge: listen to it';

  @override
  String get tsFlTitle => 'Long title: shorten it';

  @override
  String tsFlCuts(int count) {
    return '$count cut(s)';
  }

  @override
  String get tsFlEdited => 'Changed by hand';

  @override
  String get tsFlManual => 'By hand';

  @override
  String get tsFlNoTitle => 'No title';

  @override
  String get tsFlStale => 'Not in the new result';

  @override
  String tsFlLimit(int count) {
    return 'Over the limit of $count clips';
  }

  @override
  String get tsWhyGame => 'Outside the talk part';

  @override
  String get tsWhyBefore => 'Before the first question';

  @override
  String get tsWhyAfter => 'After the end of the talk';

  @override
  String get tsWhyShort => 'Too short';

  @override
  String get tsWhyRecruit => 'Recruiting';

  @override
  String get tsWhySong => 'Music that answers nothing';

  @override
  String get tsWhyNoQ => 'No question';

  @override
  String get tsWhyOther => 'Dropped by the rules';

  @override
  String get tsModeHl => 'Highlight 9:16';

  @override
  String get tsModeSrc => 'Source 16:9';

  @override
  String tsPiece(int n, int count, int cuts) {
    return 'Part $n/$count · $cuts cut(s) are skipped';
  }

  @override
  String get tsBuilding => 'Preparing the preview…';

  @override
  String tsPreviewFailed(String reason) {
    return 'No preview: $reason';
  }

  @override
  String get tsNoPicture => 'No picture can be shown on this machine';

  @override
  String get tsPlay => 'Play / pause';

  @override
  String get tsToStart => 'To the start of the clip';

  @override
  String get tsToEnd => 'To the end of the clip';

  @override
  String get tsFrameBack => 'One frame back';

  @override
  String get tsFrameNext => 'One frame on';

  @override
  String tsPos(String time) {
    return 'source $time';
  }

  @override
  String tsDetail(int n, int count) {
    return 'Proposal $n / $count';
  }

  @override
  String get tsDetailNone =>
      'Open a proposal, or set I and O on the source to make a clip by hand.';

  @override
  String get tsPrev => 'Previous proposal';

  @override
  String get tsNext => 'Next proposal';

  @override
  String get tsTitleLabel => 'Question on the screen';

  @override
  String get tsTitleHint => 'Leave empty if there is none yet';

  @override
  String get tsTitleReset => 'As proposed';

  @override
  String get tsTitleAuto => 'Take the question from the clip';

  @override
  String get tsTitleNone => 'No question was heard in this clip';

  @override
  String tsHeard(String text) {
    return 'Heard: “$text”';
  }

  @override
  String get tsEdgeStart => 'Start';

  @override
  String get tsEdgeEnd => 'End';

  @override
  String get tsEdgeBad => 'Type the time as 0:44:05.240';

  @override
  String get tsMinus10 => '10 ms back';

  @override
  String get tsPlus10 => '10 ms on';

  @override
  String get tsHear => 'Listen to the edge';

  @override
  String get tsAtPlayhead => 'Set at the playhead';

  @override
  String tsCuts(int count) {
    return 'Cuts ($count)';
  }

  @override
  String get tsCutsHint =>
      'Drag over the waveform, then press Del to cut a part.';

  @override
  String get tsCutDonate => 'another donation';

  @override
  String get tsCutSide => 'side question';

  @override
  String get tsCutReplay => 'donation read again';

  @override
  String get tsCutHand => 'by hand';

  @override
  String get tsCutRemove => 'Keep this part';

  @override
  String get tsCutDo => 'Cut the selection';

  @override
  String tsCutAdded(String seconds, String length) {
    return 'Cut $seconds s · $length left';
  }

  @override
  String get tsLength => 'Length';

  @override
  String tsLengthNote(String source, String cut) {
    return '$source of the source − $cut s cut';
  }

  @override
  String get tsRemoveManual => 'Delete this clip';

  @override
  String tsManualAdded(String length) {
    return 'Clip added · $length';
  }

  @override
  String tsMarkIn(String time) {
    return 'Start set at $time. Go to the end and press O.';
  }

  @override
  String tsMarkOut(String time) {
    return 'End set at $time. Go to the start and press I.';
  }

  @override
  String get tsWholeLive => 'Whole live';

  @override
  String get tsTierDetail => 'Detail';

  @override
  String get tsTalk => 'Talk';

  @override
  String get tsGame => 'Not talking';

  @override
  String tsTalkRange(String start, String end) {
    return 'Main talk $start → $end';
  }

  @override
  String get tsTalkRangeNote => 'Drag the brackets. Used for the long version.';

  @override
  String get tsNoTalk =>
      'No dark picture was found, so the whole live counts as talk.';

  @override
  String get tsSnap => 'Edges keep words whole';

  @override
  String get tsZoomIn => 'Zoom in';

  @override
  String get tsZoomOut => 'Zoom out';

  @override
  String get tsZoomClip => 'Fit the clip';

  @override
  String tsPadStart(String word, String seconds) {
    return '$seconds s before the first word “$word”';
  }

  @override
  String tsPadEnd(String word, String seconds) {
    return '$seconds s after the last word “$word”';
  }

  @override
  String tsGapNext(String seconds) {
    return '$seconds s to the next word';
  }

  @override
  String tsCutsWord(String word) {
    return 'The edge cuts into “$word”';
  }

  @override
  String get tsTouches => 'The end is in the next question.';

  @override
  String tsMoveBefore(String word) {
    return 'Move before “$word”';
  }

  @override
  String tsMoveAfter(String word) {
    return 'Move after “$word”';
  }

  @override
  String get tsNoWords => 'No words around here';

  @override
  String get tsGone =>
      'The analysis of this live was cleared. Run it again to see words and sound; your changes are kept.';

  @override
  String get tsAgain => 'Analyse again';

  @override
  String get tsNarrow => 'Make the window wider to review';

  @override
  String get tsPaneList => 'List';

  @override
  String get tsPaneDetail => 'Detail';

  @override
  String get tsRerun => 'Run the rules again…';

  @override
  String get tsRerunTitle => 'Run the rules again';

  @override
  String get tsRerunBody =>
      'Uses the stored analysis; the source is not analysed again. It is one undo step.';

  @override
  String tsRerunEdited(int count) {
    return '$count proposal(s) you changed';
  }

  @override
  String get tsRerunKeep => 'Keep my changes (recommended)';

  @override
  String get tsRerunReplace => 'Replace with the new result';

  @override
  String get tsRerunManual => 'Clips made by hand always stay.';

  @override
  String get tsRerunDo => 'Run again';

  @override
  String tsRerunDone(int count) {
    return 'Done: $count proposals';
  }

  @override
  String tsCreate(int count) {
    return 'Make projects ($count)';
  }

  @override
  String tsCreateTitle(String name) {
    return 'Make projects from live $name';
  }

  @override
  String tsCreateHl(String name) {
    return 'Highlight 9:16 · $name';
  }

  @override
  String tsCreateHlNote(int count, String length) {
    return '$count clips · $length in all · 1080×1920 30 fps · title and captions of the highlight look';
  }

  @override
  String tsCreateLong(String name) {
    return 'Long talkshow 16:9 · $name';
  }

  @override
  String tsCreateLongNote(String start, String end, String length) {
    return '$start → $end · $length without parts that are no talk, passwords, waiting and calls · no text';
  }

  @override
  String get tsCreateNoHl => 'No proposal is selected';

  @override
  String get tsCreateNoLong => 'There is no talk for the long version';

  @override
  String tsCreateMany(int count) {
    return 'A project holds $count clips at most. Unselect some.';
  }

  @override
  String tsCreateUnseen(int count) {
    return '$count flagged proposal(s) not opened';
  }

  @override
  String get tsCreateSee => 'See them';

  @override
  String tsCreateTaken(String wanted, String name) {
    return '$wanted is taken → $name is used';
  }

  @override
  String tsCreateUntitled(int count) {
    return '$count clip(s) by hand have no title: the app looks for the question (nothing is blocked)';
  }

  @override
  String get tsCreateCopy => 'The media is not copied';

  @override
  String get tsCreateScan =>
      'The first time the highlight project is opened, swear words are looked for and shown. Nothing is applied by itself.';

  @override
  String tsCreateDo(int count) {
    return 'Make $count project(s)';
  }

  @override
  String get tsCreating => 'Making the projects…';

  @override
  String tsDone(int count) {
    return '$count project(s) made';
  }

  @override
  String tsDoneHl(String name, int count) {
    return '$name · $count highlights';
  }

  @override
  String tsDoneLong(String name, String length) {
    return '$name · $length · 16:9';
  }

  @override
  String tsDoneRenamed(String wanted, String name) {
    return 'Renamed, the name was taken: $wanted → $name';
  }

  @override
  String tsDoneUntitled(String codes) {
    return 'Without a title: $codes';
  }

  @override
  String get tsDoneBack => 'Back to the lives';

  @override
  String tsCreateError(String reason) {
    return 'The project could not be made: $reason';
  }

  @override
  String get tsSaveError =>
      'Your changes could not be saved. The app tries again with the next change.';

  @override
  String get tsKeys => 'Shortcuts';

  @override
  String get tsKeysBody =>
      '↑ ↓ change proposal · X select · Space play · ← → one frame (Shift 1 second) · I O set edges · E switch edge · Alt ← → 10 ms (Alt Shift 50 ms) · P listen to the edge · Del cut · F2 title · Mod Enter make projects';

  @override
  String get tsCutSong => 'music';

  @override
  String get parts => 'Parts';

  @override
  String get partOne => 'Part';

  @override
  String partN(String n) {
    return 'Part $n';
  }

  @override
  String get partSplit => 'Split part at playhead';

  @override
  String get partSplitHint =>
      'Divides the long version in two parts, each exported as a file. The timeline stays as it is.';

  @override
  String get partMerge => 'Merge with previous part';

  @override
  String get partMergeNext => 'Merge with next part';

  @override
  String partSource(String range) {
    return 'source $range';
  }

  @override
  String get partSourceLabel => 'In the source';

  @override
  String get partCodeHint => 'Numbered in order';

  @override
  String get partExportOne => 'Export this part';

  @override
  String get partTooShort =>
      'Each part needs at least 1 second: move the playhead away from the border';

  @override
  String get partHasSubclips =>
      'This project has child clips, so it cannot be divided into parts';

  @override
  String exportParts(String count) {
    return 'Parts ($count)';
  }

  @override
  String exportNParts(String count) {
    return 'Export $count parts';
  }

  @override
  String get thTitle => 'Thumbnail';

  @override
  String get thOpenTip => 'Make thumbnails for this project';

  @override
  String get thFromMedia => 'Make a thumbnail';

  @override
  String get thFromMediaAsk =>
      'This video is in the open project. Where should the thumbnail go?';

  @override
  String get thHere => 'The open project';

  @override
  String get thNewProject => 'A new project';

  @override
  String get thPart => 'Thumbnail of this part';

  @override
  String thPartName(String n) {
    return 'Part $n';
  }

  @override
  String get thBack => 'Project';

  @override
  String get thVariants => 'Variants';

  @override
  String thVariantName(String n) {
    return 'Variant $n';
  }

  @override
  String thCopyName(String n) {
    return '$n (copy)';
  }

  @override
  String get thAddVariant => 'Add an empty variant';

  @override
  String get thVariantsFull => 'There are 12 variants already';

  @override
  String get thLayersFull => 'This variant has 20 layers already';

  @override
  String get thChoose => 'Mark as the chosen one';

  @override
  String get thDuplicate => 'Duplicate';

  @override
  String get thRename => 'Rename';

  @override
  String get thDelete => 'Delete';

  @override
  String get thTemplates => 'Layouts';

  @override
  String get thTemplateApply => 'Use for this variant';

  @override
  String get thTemplateNew => 'Make a new variant';

  @override
  String get thTemplateSave => 'Save as a layout…';

  @override
  String get thTemplateSaveTitle => 'Save the variant as a layout';

  @override
  String get thTemplateSaveHint =>
      'Frames and words become places to fill. Logos and shapes stay.';

  @override
  String get thTemplateKeepText => 'Keep the words';

  @override
  String get thTemplateName => 'Layout name';

  @override
  String get thTemplateNameTaken => 'This name is taken';

  @override
  String thTemplateDeleteAsk(String n) {
    return 'Delete the layout “$n”? This cannot be undone. Variants made from it stay.';
  }

  @override
  String thTemplateBlank(String n) {
    return 'Empty page $n';
  }

  @override
  String get thCreator => 'Creator';

  @override
  String get thAll => 'All';

  @override
  String thNoTemplates(String n) {
    return 'No layouts for $n yet. Save the current variant as one.';
  }

  @override
  String get thAuto => 'Automatic suggestions · coming later';

  @override
  String get thEmptyTitle => 'No variants yet';

  @override
  String get thEmptyText => 'Pick a layout below or begin with an empty page.';

  @override
  String get thStartBlank => 'Begin empty';

  @override
  String get thTooNew =>
      'These thumbnails were made with a newer app. Update the app to open them.';

  @override
  String get thAddText => 'Text';

  @override
  String get thAddImage => 'Logo / picture';

  @override
  String get thAddShape => 'Shape';

  @override
  String get thShapeRect => 'Rectangle';

  @override
  String get thShapeRound => 'Rounded';

  @override
  String get thShapeEllipse => 'Ellipse';

  @override
  String get thNewText => 'Your words';

  @override
  String get thSnap => 'Snap to edges and middle (hold Alt to pause)';

  @override
  String get thGrid => 'Grid';

  @override
  String get thCovered => 'Often covered area';

  @override
  String get thCoveredTime => 'Video length';

  @override
  String get thEmptyPhoto => 'Choose a frame';

  @override
  String get thEmptyWords => 'Your words';

  @override
  String get thLayers => 'Layers';

  @override
  String get thLayerPhoto => 'Frame';

  @override
  String get thLayerPerson => 'Person';

  @override
  String get thLayerImage => 'Picture';

  @override
  String get thLayerShape => 'Shape';

  @override
  String get thLayerFade => 'Dark fade';

  @override
  String get thLayerText => 'Text';

  @override
  String get thHide => 'Hide / show';

  @override
  String get thLock => 'Lock';

  @override
  String get thUnlock => 'Unlock';

  @override
  String get thUp => 'Up';

  @override
  String get thDown => 'Down';

  @override
  String get thTop => 'To the top';

  @override
  String get thBottom => 'To the bottom';

  @override
  String get thNothing =>
      'Select a layer to change it, or set the background below.';

  @override
  String get thPlace => 'Place and size';

  @override
  String get thWidth => 'Width';

  @override
  String get thHeight => 'Height';

  @override
  String get thRatio => 'Keep the shape';

  @override
  String get thScale => 'Scale';

  @override
  String get thRotate => 'Angle';

  @override
  String get thOpacity => 'Opacity';

  @override
  String get thFlipX => 'Flip sideways';

  @override
  String get thFlipY => 'Flip upside down';

  @override
  String get thCrop => 'Crop';

  @override
  String get thLeft => 'Left';

  @override
  String get thRight => 'Right';

  @override
  String get thTopSide => 'Top';

  @override
  String get thBottomSide => 'Bottom';

  @override
  String get thFadeEdges => 'Soft edges';

  @override
  String get thUpscaled =>
      'The picture may look rough: more than twice its own size';

  @override
  String get thFrameLost =>
      'The frame cannot be changed: the source file is not there any more';

  @override
  String get thContent => 'Words';

  @override
  String get thWordColours => 'Colour of single words';

  @override
  String get thWordHint => 'Click a word to give it its own colour';

  @override
  String get thWordReset => 'Same as the rest';

  @override
  String get thFont => 'Font';

  @override
  String get thFontMissing =>
      'This machine does not have this font, the app font is used';

  @override
  String get thFontSearch => 'Find a font';

  @override
  String get thSize => 'Size';

  @override
  String get thUpper => 'Capitals';

  @override
  String get thAlignLeft => 'Left';

  @override
  String get thAlignCenter => 'Middle';

  @override
  String get thAlignRight => 'Right';

  @override
  String get thColour => 'Colour';

  @override
  String get thGradient => 'Blend';

  @override
  String get thAngle => 'Direction';

  @override
  String get thOutline => 'Outline';

  @override
  String get thShadow => 'Soft shadow';

  @override
  String get thBlock => 'Solid shadow';

  @override
  String get thPlate => 'Behind the words';

  @override
  String get thBlur => 'Blur';

  @override
  String get thRadius => 'Corners';

  @override
  String get thPad => 'Margin';

  @override
  String get thLineHeight => 'Lines';

  @override
  String get thSpacing => 'Spacing';

  @override
  String get thCurve => 'Curve';

  @override
  String get thSameWidth => 'All lines equally wide';

  @override
  String get thBox => 'Text box';

  @override
  String get thBoxFree => 'Free';

  @override
  String get thBoxWrap => 'Wrap';

  @override
  String get thBoxShrink => 'Shrink to fit';

  @override
  String get thBadWord => 'There are words from the banned list';

  @override
  String get thCover => 'Change to “piu”';

  @override
  String get thIgnore => 'Leave it';

  @override
  String get thBackground => 'Background';

  @override
  String get thBgColour => 'Colour';

  @override
  String get thBgGradient => 'Blend';

  @override
  String get thBgImage => 'Picture';

  @override
  String get thBgBlur => 'Blurred picture';

  @override
  String get thPickImage => 'Choose a picture…';

  @override
  String get thFrames => 'Take a frame';

  @override
  String get thRaw => 'Source frame';

  @override
  String get thRawTip =>
      'The picture of the source video at its own size, without text and subtitles';

  @override
  String get thBuilt => 'Finished frame';

  @override
  String get thBuiltTip =>
      'As the preview shows it, with text, subtitles and layout';

  @override
  String get thVideo => 'Video';

  @override
  String get thNoVideo => 'The project has no video to take a frame from';

  @override
  String get thFrameBack => 'One frame back';

  @override
  String get thFrameNext => 'One frame on';

  @override
  String get thSecondBack => 'One second back';

  @override
  String get thSecondNext => 'One second on';

  @override
  String get thTake => 'Add as a layer';

  @override
  String get thSwap => 'Change the selected layer';

  @override
  String get thPicture => 'Picture from this machine…';

  @override
  String get thPictureSwap => 'Change the picture…';

  @override
  String get thCutoutHint =>
      'For the person only: bring a PNG that is already cut out.';

  @override
  String get thCompare => 'Compare';

  @override
  String get thCompareHint => 'Pick 2 to 6 variants';

  @override
  String get thFullSize => 'Full size';

  @override
  String get thExport => 'Export…';

  @override
  String get thExportTitle => 'Export thumbnails';

  @override
  String thExportDo(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Export $n pictures',
      one: 'Export 1 picture',
    );
    return '$_temp0';
  }

  @override
  String get thFormat => 'Format';

  @override
  String get thQuality => 'Quality';

  @override
  String get thLimit => 'Limit';

  @override
  String get thFolder => 'Folder';

  @override
  String get thFolderPick => 'Change…';

  @override
  String thEmptyWarn(int n) {
    return '$n places are still empty';
  }

  @override
  String get thEmptyVariant => 'This variant is empty';

  @override
  String thOverPng(String a, String b) {
    return 'The PNG is $a MB, over the limit of $b MB';
  }

  @override
  String thOverJpg(String a, String b) {
    return 'The JPG is still $a MB at the lowest quality, over the limit of $b MB. Use less detail or a smaller size.';
  }

  @override
  String get thSavePng => 'Save the PNG';

  @override
  String get thToJpg => 'Use JPG';

  @override
  String get thSaveAnyway => 'Save anyway';

  @override
  String get thSkip => 'Skip';

  @override
  String thDone(String a, String b) {
    return 'Saved $a · $b';
  }

  @override
  String thLowered(int n) {
    return 'quality lowered to $n';
  }

  @override
  String thExportFailed(String n) {
    return '“$n” could not be saved. Check the folder and the free space.';
  }

  @override
  String get thReveal => 'Open the folder';

  @override
  String get thClose => 'Close';

  @override
  String get thFailFrame => 'This frame could not be read';

  @override
  String get thFailPicture => 'This picture could not be opened';

  @override
  String get thFailSave =>
      'The thumbnails could not be saved. The app tries again with the next change.';

  @override
  String get dlDialogTitle => 'Download videos from links';

  @override
  String get dlPhone =>
      'Downloading from links works on computers only for now. Download there and send the project package to the phone.';

  @override
  String get dlNeedUpdate => 'This build has no video downloader.';

  @override
  String get dlFromLink => 'From link';

  @override
  String get dlReading => 'Reading the video…';

  @override
  String dlSkipped(int n) {
    return '20 links at a time — $n were left out.';
  }

  @override
  String get dlNoLinks => 'No links yet. One YouTube video per line.';

  @override
  String get dlLive => 'Recorded live';

  @override
  String get dlQuality => 'Quality';

  @override
  String dlAbout(String size) {
    return 'about $size';
  }

  @override
  String dlHigher(int h) {
    return 'The app cannot open the ${h}p version of this video yet, so it is not listed.';
  }

  @override
  String get dlSoundOnly => 'Sound only';

  @override
  String get dlSubtitles => 'Also get the Vietnamese subtitles';

  @override
  String get dlAfter => 'When done';

  @override
  String get dlAfterNew => 'New project (9:16)';

  @override
  String get dlAfterThis => 'Add to the open project';

  @override
  String get dlAfterTalkshow => 'Automatic talkshow';

  @override
  String get dlAfterThumbnail => 'Make a thumbnail';

  @override
  String get dlAfterSave => 'Only save';

  @override
  String get dlRights =>
      'I confirm that this video is from a channel of a creator the team edits for, or that the team may use it. Autocut is an internal tool and is not for downloading other people’s videos.';

  @override
  String dlMarkTeam(String name) {
    return '$name: channel of the team (do not ask again)';
  }

  @override
  String get dlTeamChannel => 'Team channel';

  @override
  String dlFolderFree(String folder, String size) {
    return '$folder · $size free';
  }

  @override
  String dlLowSpace(String need, String free) {
    return 'The disk may be too full: about $need needed, $free free.';
  }

  @override
  String dlStart(int n) {
    return 'Download $n';
  }

  @override
  String get dlUse => 'Use the file';

  @override
  String get dlAgain => 'Download again';

  @override
  String dlExists(String q, String date) {
    return 'Downloaded in $q on $date; the file is still there.';
  }

  @override
  String get dlPending => 'This video is in the queue already.';

  @override
  String get dlQueued => 'Waiting';

  @override
  String get dlPaused => 'Paused';

  @override
  String dlMerging(int n) {
    return 'Joining picture and sound… $n%';
  }

  @override
  String get dlStarting => 'Starting…';

  @override
  String dlOf(String a, String b) {
    return '$a/$b';
  }

  @override
  String dlSpeed(String size) {
    return '$size/s';
  }

  @override
  String dlLeft(String time) {
    return '$time left';
  }

  @override
  String dlLeftSeconds(int n) {
    return '$n s';
  }

  @override
  String dlLeftMinutes(int n) {
    return '$n min';
  }

  @override
  String dlLeftHours(int h, int m) {
    return '$h h $m min';
  }

  @override
  String get dlWaitNetwork => 'Waiting for the network. It goes on by itself.';

  @override
  String dlRetrySoon(int n, int all) {
    return 'Connection lost, trying again ($n/$all)…';
  }

  @override
  String get dlWaitUpdate => 'Paused — waiting for an app update';

  @override
  String get dlPause => 'Pause';

  @override
  String get dlResume => 'Resume';

  @override
  String get dlFirst => 'Download first';

  @override
  String dlCancelTitle(String name) {
    return 'Cancel “$name”?';
  }

  @override
  String get dlCancelBody => 'What was downloaded is removed.';

  @override
  String get dlCancelYes => 'Cancel download';

  @override
  String get dlHide => 'Remove from the list';

  @override
  String get dlOpenFolder => 'Open folder';

  @override
  String get dlMore => 'More';

  @override
  String get dlDone => 'Done';

  @override
  String get dlDoneAdded => 'Added to the project';

  @override
  String get dlDoneTalkshow => 'Added to the automatic talkshow';

  @override
  String get dlNoSubtitles => 'No subtitles';

  @override
  String get dlActNew => 'New project';

  @override
  String get dlActThis => 'Add to project';

  @override
  String get dlNotOpen =>
      'That project is not open. Open it and try again, or make a new one.';

  @override
  String get dlGone => 'The file is no longer there.';

  @override
  String get dlHistory => 'History';

  @override
  String get dlHistoryEmpty => 'Nothing was downloaded yet.';

  @override
  String dlHistoryAt(String at) {
    return 'Downloaded $at';
  }

  @override
  String get dlTraceTeam => 'team channel';

  @override
  String dlTraceUser(String at) {
    return 'right confirmed $at';
  }

  @override
  String dlTraceLive(String date) {
    return 'live on $date';
  }

  @override
  String dlTracePublished(String date) {
    return 'published $date';
  }

  @override
  String get dlDeleteFile => 'Delete the file…';

  @override
  String dlDeleteTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get dlDeleteBody =>
      'The file is deleted from this computer for good. Projects that use it will miss it.';

  @override
  String get dlDeleteYes => 'Delete';

  @override
  String get dlDeleteFailed =>
      'The file could not be deleted. It may be in use.';

  @override
  String get dlCopyLink => 'Copy link';

  @override
  String get dlSettings => 'Download settings';

  @override
  String get dlSetQuality => 'Default quality';

  @override
  String dlSetUpTo(int h) {
    return 'Best up to ${h}p';
  }

  @override
  String get dlSetAtOnce => 'Downloads at the same time';

  @override
  String get dlSetFolder => 'Download folder';

  @override
  String get dlSetChange => 'Change…';

  @override
  String get dlSetNames => 'File names';

  @override
  String get dlSetByDate => 'By day of the live';

  @override
  String get dlSetByTitle => 'By title';

  @override
  String get dlSetTeam => 'Team channels';

  @override
  String get dlSetTeamEmpty => 'No channel is marked yet.';

  @override
  String dlSetTool(String v) {
    return 'Downloader: yt-dlp $v';
  }

  @override
  String get dlErrNetwork => 'No network.';

  @override
  String get dlErrPrivate =>
      'This video is private. Autocut downloads public videos only.';

  @override
  String get dlErrMembers =>
      'This video is for members of the channel. Autocut downloads public videos only.';

  @override
  String get dlErrAge =>
      'This video is age-restricted. Autocut downloads public videos only.';

  @override
  String get dlErrLogin =>
      'The video is not public or needs a login. Autocut downloads public videos only.';

  @override
  String get dlErrUnavailable => 'The video does not exist or was removed.';

  @override
  String get dlErrRegion => 'The video is not available in this region.';

  @override
  String get dlErrLive =>
      'The live is still on, or its recording is not ready. Try again when it has ended.';

  @override
  String get dlErrUpcoming =>
      'The video has not started yet. Try again when it has ended.';

  @override
  String get dlErrBlocked =>
      'YouTube is holding back this computer because of too many requests. Try again in a few minutes.';

  @override
  String get dlErrFormat => 'This video has no H.264 version the app can open.';

  @override
  String get dlErrAudio => 'The file has no sound, or not all of it.';

  @override
  String get dlErrShort => 'The file is shorter than the video.';

  @override
  String get dlErrDisk => 'The disk is full. Make room and press Resume.';

  @override
  String get dlErrFolder => 'The download folder cannot be written to.';

  @override
  String get dlErrOutdated =>
      'The video downloader needs an update — please update the app or contact whoever looks after it';

  @override
  String get dlErrSource =>
      'This video cannot be read, while others can. Try again later, or get the file another way and import it.';

  @override
  String get dlErrMerge => 'Picture and sound could not be joined.';

  @override
  String get dlErrInvalid => 'Not a valid link to a YouTube video.';

  @override
  String get dlErrPlaylist =>
      'Playlists and channels are not supported. Paste links of single videos.';

  @override
  String get dlOutdatedHint =>
      'Until then, get the file another way and import it.';

  @override
  String get dlCopyReport => 'Copy error details';

  @override
  String get dlCopied => 'Copied';

  @override
  String dlBarActive(int n) {
    return 'Downloading $n';
  }

  @override
  String dlBarActivePct(int n, int pct) {
    return 'Downloading $n · $pct%';
  }

  @override
  String get dlBarShow => 'Show';

  @override
  String get mgenOpen => 'Create music from a description';

  @override
  String get mgenFilter => 'Created';

  @override
  String get mgenTitle => 'Create background music';

  @override
  String get mgenDescribe => 'Describe the music you want';

  @override
  String get mgenHint => 'For example: cheerful, guitar, summer beach trip';

  @override
  String get mgenMood => 'Kind of vlog music';

  @override
  String get mgenTravel => 'Travel, upbeat';

  @override
  String get mgenChill => 'Relaxed lo-fi';

  @override
  String get mgenFood => 'Food, playful';

  @override
  String get mgenCinematic => 'Cinematic, emotional';

  @override
  String get mgenReview => 'Review, funky';

  @override
  String get mgenCalm => 'Gentle, family';

  @override
  String get mgenLength => 'Length';

  @override
  String get mgenLocal =>
      'Instrumental, made on this computer; your description is not sent anywhere. The computer is busy while it works.';

  @override
  String get mgenMake => 'Create';

  @override
  String get mgenMakeAnother => 'Create another';

  @override
  String get mgenStop => 'Stop';

  @override
  String get mgenBackground => 'Run in background';

  @override
  String get mgenMade => 'Just created (saved in My music)';

  @override
  String get mgenCompose => 'Composing';

  @override
  String get mgenSound => 'Making the sound';

  @override
  String get mgenFinish => 'Finishing';

  @override
  String get mgenLeftSeconds => 'less than a minute left';

  @override
  String get mgenBlockMissing =>
      'This computer does not have the music generator yet.';

  @override
  String get mgenBlockMemory =>
      'This computer has too little memory to create music (8 GB RAM needed).';

  @override
  String get mgenErrorMemory =>
      'Not enough free memory. Close other apps and try again.';

  @override
  String get mgenErrorDisk =>
      'The file could not be written; the disk may be full.';

  @override
  String get mgenErrorFailed =>
      'The music could not be created. Try again, or choose a shorter length.';

  @override
  String mgenSeconds(int n) {
    return '$n seconds';
  }

  @override
  String mgenMinutes(int n) {
    return '$n min';
  }

  @override
  String mgenLeftMinutes(int n) {
    return 'about $n min left';
  }

  @override
  String mgenEstimate(int n) {
    return 'This computer needs about $n min for the chosen length.';
  }

  @override
  String get mgenAbout =>
      'The length is only a guide: the generator on this computer decides how long the piece gets.';

  @override
  String get mgenSlow =>
      'The first time there is no estimate. Each minute of music takes about 3 minutes when the graphics card can be used, 10 when not; leave it running in the background.';

  @override
  String get musicImportShort => 'Import';

  @override
  String get musicExtractShort => 'Extract';
}
