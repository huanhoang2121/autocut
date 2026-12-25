// UI-only state of the clip inspector (clip-inspector.html): the tab last
// used per clip kind, whether the phone sheet is open, and the crop mode
// on the preview. Not part of the project or undo (F-006).

import 'package:flutter_riverpod/flutter_riverpod.dart';

enum InspectorTab { text, motion, picture, audio, speed }

/// Panel next to the rail.
enum LeftPanel { media, subclips, music, captions, profanity }

/// What the background page changes (F-004).
enum BackgroundScope { clips, project }

class InspectorUi {
  const InspectorUi({
    this.tabByKind = const {},
    this.sheetOpen = false,
    this.cropClipId,
    this.fontPickerClipId,
    this.focusTextClipId,
    this.leftPanel = LeftPanel.media,
    this.focusSpeed = false,
    this.fadeDrag = false,
    this.background,
    this.replaceMusicId,
    this.addedMusic = const {},
    this.focusMusicSearch = false,
    this.voice = false,
    this.motionOut = false,
    this.mediaId,
  });

  /// Motion tab: the way out is shown, not the way in (F-016).
  final bool motionOut;

  /// Item picked in the media pool (Shift+P adds it as a layer).
  final String? mediaId;

  /// The music panel picks the song that takes the place of this clip.
  final String? replaceMusicId;

  /// Music clips just added: the panel points at the quick levels.
  final Set<String> addedMusic;

  /// The music search takes the focus once (Shift+M).
  final bool focusMusicSearch;

  /// The voiceover page is open (F-020); the microphone is on only then.
  final bool voice;

  /// The speed field takes the focus once (Shift+T).
  final bool focusSpeed;

  /// Phone: the edges of the selected clip drag its fades, not its trim.
  final bool fadeDrag;

  /// The background page is open: for the whole project, or for the clips.
  final BackgroundScope? background;

  final LeftPanel leftPanel;

  /// Last tab per clip kind (`video`, `image`, `audio`, `text`).
  final Map<String, InspectorTab> tabByKind;

  /// Phone: the bottom sheet is shown.
  final bool sheetOpen;

  /// Clip whose crop is being edited on the preview, or null.
  final String? cropClipId;

  /// Text clip whose font picker replaces the inspector, or null.
  final String? fontPickerClipId;

  /// Text clip just added: its content field takes the focus once.
  final String? focusTextClipId;

  InspectorUi copyWith({
    Map<String, InspectorTab>? tabByKind,
    bool? sheetOpen,
    String? cropClipId,
    bool clearCrop = false,
    String? Function()? fontPickerClipId,
    String? Function()? focusTextClipId,
    LeftPanel? leftPanel,
    bool? focusSpeed,
    bool? fadeDrag,
    BackgroundScope? Function()? background,
    String? Function()? replaceMusicId,
    Set<String>? addedMusic,
    bool? focusMusicSearch,
    bool? voice,
    bool? motionOut,
    String? mediaId,
  }) => InspectorUi(
    tabByKind: tabByKind ?? this.tabByKind,
    sheetOpen: sheetOpen ?? this.sheetOpen,
    cropClipId: clearCrop ? null : (cropClipId ?? this.cropClipId),
    fontPickerClipId: fontPickerClipId == null
        ? this.fontPickerClipId
        : fontPickerClipId(),
    focusTextClipId: focusTextClipId == null
        ? this.focusTextClipId
        : focusTextClipId(),
    leftPanel: leftPanel ?? this.leftPanel,
    focusSpeed: focusSpeed ?? this.focusSpeed,
    fadeDrag: fadeDrag ?? this.fadeDrag,
    background: background == null ? this.background : background(),
    replaceMusicId: replaceMusicId == null
        ? this.replaceMusicId
        : replaceMusicId(),
    addedMusic: addedMusic ?? this.addedMusic,
    focusMusicSearch: focusMusicSearch ?? this.focusMusicSearch,
    voice: voice ?? this.voice,
    motionOut: motionOut ?? this.motionOut,
    mediaId: mediaId ?? this.mediaId,
  );
}

class InspectorUiController extends Notifier<InspectorUi> {
  InspectorUiController(this.projectFolder);

  final String projectFolder;

  @override
  InspectorUi build() => const InspectorUi();

  /// Tabs that apply to a clip (C7); hidden tabs are not listed.
  static List<InspectorTab> tabsFor(String kind, {required bool hasAudio}) =>
      switch (kind) {
        'audio' => const [InspectorTab.audio, InspectorTab.speed],
        'image' => const [InspectorTab.picture],
        'text' => const [InspectorTab.text, InspectorTab.motion],
        _ =>
          hasAudio
              ? const [
                  InspectorTab.picture,
                  InspectorTab.audio,
                  InspectorTab.speed,
                ]
              : const [InspectorTab.picture, InspectorTab.speed],
      };

  InspectorTab tabFor(String kind, {required bool hasAudio}) {
    final tabs = tabsFor(kind, hasAudio: hasAudio);
    final remembered = state.tabByKind[kind];
    return tabs.contains(remembered) ? remembered! : tabs.first;
  }

  void selectTab(String kind, InspectorTab tab) =>
      state = state.copyWith(tabByKind: {...state.tabByKind, kind: tab});

  /// Opens [tab] for [kind] (context menu "Âm lượng…", phone toolbar).
  void open(String kind, InspectorTab tab) => state = state.copyWith(
    tabByKind: {...state.tabByKind, kind: tab},
    sheetOpen: true,
    voice: false,
  );

  void showMotionOut(bool out) => state = state.copyWith(motionOut: out);

  void pickMedia(String id) {
    if (id != state.mediaId) state = state.copyWith(mediaId: id);
  }

  void showLeft(LeftPanel p) =>
      state = state.copyWith(leftPanel: p, replaceMusicId: () => null);

  void openMusic({String? replaceClipId, bool search = false}) =>
      state = state.copyWith(
        leftPanel: LeftPanel.music,
        replaceMusicId: () => replaceClipId,
        focusMusicSearch: search,
      );

  void musicSearchFocused() {
    if (state.focusMusicSearch) state = state.copyWith(focusMusicSearch: false);
  }

  void endMusicReplace() {
    if (state.replaceMusicId != null) {
      state = state.copyWith(replaceMusicId: () => null);
    }
  }

  /// Songs were just added: show their volume.
  void musicAdded(Set<String> clipIds) {
    open(clipIds.length == 1 ? 'audio' : 'multi', InspectorTab.audio);
    state = state.copyWith(addedMusic: clipIds);
  }

  void musicLevelChosen() {
    if (state.addedMusic.isNotEmpty) {
      state = state.copyWith(addedMusic: const {});
    }
  }

  void openVoice() => state = state.copyWith(
    voice: true,
    background: () => null,
    sheetOpen: false,
    clearCrop: true,
  );

  void closeVoice() {
    if (state.voice) state = state.copyWith(voice: false);
  }

  void closeSheet() =>
      state = state.copyWith(sheetOpen: false, fadeDrag: false);

  void openSpeed(String kind) {
    open(kind, InspectorTab.speed);
    state = state.copyWith(focusSpeed: true);
  }

  void speedFocused() {
    if (state.focusSpeed) state = state.copyWith(focusSpeed: false);
  }

  void setFadeDrag(bool on) {
    if (state.fadeDrag != on) state = state.copyWith(fadeDrag: on);
  }

  void openBackground({required bool project}) => state = state.copyWith(
    background: () => project ? BackgroundScope.project : BackgroundScope.clips,
    voice: false,
  );

  bool get backgroundOpen => state.background != null;

  void closeBackground() {
    if (state.background == null) return;
    state = state.copyWith(background: () => null);
  }

  /// A title was just added: open its panel with the content field focused.
  void editNewText(String clipId) {
    open('text', InspectorTab.text);
    state = state.copyWith(focusTextClipId: () => clipId);
  }

  void textFocused() {
    if (state.focusTextClipId == null) return;
    state = state.copyWith(focusTextClipId: () => null);
  }

  void openFontPicker(String clipId) =>
      state = state.copyWith(fontPickerClipId: () => clipId, sheetOpen: true);

  void closeFontPicker() {
    if (state.fontPickerClipId == null) return;
    state = state.copyWith(fontPickerClipId: () => null);
  }

  void startCrop(String clipId) => state = state.copyWith(cropClipId: clipId);

  void endCrop() => state = state.copyWith(clearCrop: true);
}

final inspectorUiProvider = NotifierProvider.autoDispose
    .family<InspectorUiController, InspectorUi, String>(
      InspectorUiController.new,
    );
