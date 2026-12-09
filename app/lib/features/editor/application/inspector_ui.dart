// UI-only state of the clip inspector (clip-inspector.html): the tab last
// used per clip kind, whether the phone sheet is open, and the crop mode
// on the preview. Not part of the project or undo (F-006).

import 'package:flutter_riverpod/flutter_riverpod.dart';

enum InspectorTab { picture, audio }

class InspectorUi {
  const InspectorUi({
    this.tabByKind = const {},
    this.sheetOpen = false,
    this.cropClipId,
  });

  /// Last tab per clip kind (`video`, `image`, `audio`).
  final Map<String, InspectorTab> tabByKind;

  /// Phone: the bottom sheet is shown.
  final bool sheetOpen;

  /// Clip whose crop is being edited on the preview, or null.
  final String? cropClipId;

  InspectorUi copyWith({
    Map<String, InspectorTab>? tabByKind,
    bool? sheetOpen,
    String? cropClipId,
    bool clearCrop = false,
  }) => InspectorUi(
    tabByKind: tabByKind ?? this.tabByKind,
    sheetOpen: sheetOpen ?? this.sheetOpen,
    cropClipId: clearCrop ? null : (cropClipId ?? this.cropClipId),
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
        'audio' => const [InspectorTab.audio],
        'image' => const [InspectorTab.picture],
        _ =>
          hasAudio
              ? const [InspectorTab.picture, InspectorTab.audio]
              : const [InspectorTab.picture],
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
  );

  void closeSheet() => state = state.copyWith(sheetOpen: false);

  void startCrop(String clipId) => state = state.copyWith(cropClipId: clipId);

  void endCrop() => state = state.copyWith(clearCrop: true);
}

final inspectorUiProvider = NotifierProvider.autoDispose
    .family<InspectorUiController, InspectorUi, String>(
      InspectorUiController.new,
    );
