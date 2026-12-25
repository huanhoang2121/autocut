// What the editor shows of music regions (F-055): the drawing tool, a region
// not made yet, the selected ones. None of it is stored.

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/inspector_ui.dart';
import '../../profanity/application/profanity_controller.dart';
import '../domain/music_region.dart';

enum RegionFilter { all, words, music }

/// A region being made on one track.
class RegionDraft {
  const RegionDraft({
    required this.trackId,
    required this.startFl,
    required this.endFl,
    this.clipId,
  });

  final String trackId;
  final int startFl;
  final int endFl;

  /// Phones: between two handles that stay on this clip until "Tạo".
  final String? clipId;

  bool get handles => clipId != null;
  int get durationFl => endFl - startFl;

  RegionDraft moved(int startFl, int endFl) => RegionDraft(
    trackId: trackId,
    startFl: startFl,
    endFl: endFl,
    clipId: clipId,
  );
}

class RegionUi {
  const RegionUi({
    this.tool = false,
    this.draft,
    this.selected = const {},
    this.filter = RegionFilter.all,
  });

  /// Dragging on a waveform makes a region.
  final bool tool;
  final RegionDraft? draft;

  /// Never together with selected clips.
  final Set<RegionRef> selected;

  /// Of the list of regions.
  final RegionFilter filter;

  RegionUi copyWith({
    bool? tool,
    RegionDraft? Function()? draft,
    Set<RegionRef>? selected,
    RegionFilter? filter,
  }) => RegionUi(
    tool: tool ?? this.tool,
    draft: draft == null ? this.draft : draft(),
    selected: selected ?? this.selected,
    filter: filter ?? this.filter,
  );
}

class RegionUiController extends Notifier<RegionUi> {
  RegionUiController(this.projectId);

  final String projectId;

  EditorController get _editor =>
      ref.read(editorControllerProvider(projectId).notifier);

  @override
  RegionUi build() {
    // A clip, a child clip or a range takes the place of the regions.
    ref.listen(
      editorControllerProvider(projectId).select(
        (s) =>
            (s.value?.selection.isNotEmpty ?? false) ||
            s.value?.range != null ||
            s.value?.subclip != null,
      ),
      (_, other) {
        if (other) clear();
      },
    );
    return const RegionUi();
  }

  void setTool(bool on) {
    if (on != state.tool || state.draft != null) {
      state = state.copyWith(tool: on, draft: () => null);
    }
  }

  void setDraft(RegionDraft? d) => state = state.copyWith(draft: () => d);

  void setFilter(RegionFilter f) => state = state.copyWith(filter: f);

  void select(Set<RegionRef> refs) {
    if (refs.isNotEmpty) {
      _editor.clearSelection();
      ref.read(inspectorUiProvider(projectId).notifier).closeBackground();
    }
    state = state.copyWith(selected: Set.unmodifiable(refs), draft: () => null);
  }

  void toggle(RegionRef r) {
    final next = {...state.selected};
    if (!next.remove(r)) next.add(r);
    select(next);
  }

  void clear() {
    if (state.selected.isNotEmpty) state = state.copyWith(selected: const {});
  }

  /// `Esc`: the tool goes first, then the selection. False = neither.
  bool back() {
    if (state.tool || state.draft != null) {
      setTool(false);
      return true;
    }
    if (state.selected.isEmpty) return false;
    clear();
    return true;
  }

  static const _draftFl = Flicks.perSecond * 5;

  /// Phones: two handles 5 s apart around the playhead, inside the clip
  /// heard there. False = there is none.
  bool openHandles() {
    final s = ref.read(editorControllerProvider(projectId)).value;
    final c = s?.timeline.audibleAt(s.playheadFl, s.selection);
    if (s == null || c == null) return false;
    final length = math.min(_draftFl, c.durationFl);
    final start = (s.playheadFl - length ~/ 2).clamp(
      c.startFl,
      c.endFl - length,
    );
    _editor.clearSelection();
    state = state.copyWith(
      selected: const {},
      draft: () => RegionDraft(
        trackId: c.trackId,
        startFl: start,
        endFl: start + length,
        clipId: c.id,
      ),
    );
    return true;
  }
}

final regionUiProvider = NotifierProvider.autoDispose
    .family<RegionUiController, RegionUi, String>(RegionUiController.new);

/// The selected regions that are still there.
final selectedRegionsProvider = Provider.autoDispose
    .family<List<TimelineMute>, String>((ref, projectId) {
      final refs = ref.watch(
        regionUiProvider(projectId).select((u) => u.selected),
      );
      final timeline = ref.watch(
        editorControllerProvider(projectId).select((s) => s.value?.timeline),
      );
      return timeline?.regionsOf(refs) ?? const [];
    });
