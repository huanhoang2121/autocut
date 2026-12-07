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
      'Fake engine: file import not built yet (FE-5) — use sample clips to try the timeline.';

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
}
