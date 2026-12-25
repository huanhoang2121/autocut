// Actions on music regions shared by the timeline, the panel, the keys and
// the phone tools (F-055): messages, the note about rights, the song picker.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/settings/prefs_store.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../../music/application/audition_controller.dart';
import '../../music/application/music_edit.dart';
import '../application/region_edit.dart';
import '../application/region_ui.dart';
import '../domain/music_region.dart';
import 'region_song_picker.dart';

class RegionActions {
  RegionActions(this.context, this.ref, this.projectId);

  final BuildContext context;
  final WidgetRef ref;
  final String projectId;

  AppLocalizations get _l => AppLocalizations.of(context);
  RegionEditor get _edit => ref.read(regionEditorProvider(projectId));
  EditorController get _c =>
      ref.read(editorControllerProvider(projectId).notifier);
  List<TimelineMute> get _selected =>
      ref.read(selectedRegionsProvider(projectId));

  /// The one selected music region.
  TimelineMute? get _one {
    final s = _selected;
    return s.length == 1 && s.single.region.isMusic ? s.single : null;
  }

  void say(String text, {bool undo = false}) {
    final editor = _c;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('region-message'),
          content: Text(text),
          persist: false,
          action: undo
              ? SnackBarAction(label: _l.undoAction, onPressed: editor.undo)
              : null,
        ),
      );
  }

  /// Tells what [r] did besides what was asked.
  void report(RegionResult? r) {
    if (r == null || !context.mounted) return;
    if (r.noSound) return say(_l.mregNoSound);
    final parts = [
      if (r.muted > 0) _l.mregNowMuted,
      // The old ones and the one that took them in.
      if (r.merged > 0) _l.mregMerged('${r.merged + 1}'),
      if (r.widened > 0) _l.mregWidened,
    ];
    if (parts.isNotEmpty) say(parts.join(' · '), undo: r.merged > 0);
  }

  /// New regions from [startFl] to [endFl]; see [RegionEditor.create].
  Future<void> create(
    int startFl,
    int endFl, {
    String? trackId,
    Set<String> selection = const {},
  }) async {
    final r = await _edit.create(
      startFl,
      endFl,
      trackId: trackId,
      selection: selection,
    );
    report(r);
    if (r == null || r.noSound || !context.mounted) return;
    await showRegionNotice(context, ref);
  }

  /// Shift+G: between I and O.
  Future<void> createFromRange() async {
    final s = ref.read(editorControllerProvider(projectId)).value;
    final range = s?.range;
    if (s == null || range == null) return say(_l.mregNeedRange);
    await create(range.$1, range.$2, selection: s.selection);
  }

  /// Phones: the two handles.
  void openHandles() {
    final ui = ref.read(regionUiProvider(projectId).notifier);
    if (!ui.openHandles()) say(_l.mregNoSound);
  }

  Future<void> createFromHandles() async {
    final d = ref.read(regionUiProvider(projectId)).draft;
    if (d == null) return;
    await create(d.startFl, d.endFl, selection: {?d.clipId});
  }

  Future<void> update(List<TimelineMute> regions, JsonMap fields) async =>
      report(await _edit.update(regions, fields));

  Future<void> setTimes(TimelineMute m, int startFl, int endFl) async =>
      report(await _edit.setTimes(m, startFl, endFl));

  /// Keys 1, 2, 3: the ways to mute. Music has no sound put over it.
  void styleKey(int key) {
    final music = [
      for (final m in _selected)
        if (m.region.isMusic) m,
    ];
    if (music.isEmpty) return;
    if (key == 1) return say(_l.mregNoSoundStyle);
    update(music, {'mode': key == 2 ? 'mute' : 'reduce'});
  }

  /// `P`. False = no region is selected.
  bool listen() {
    final m = _selected.firstOrNull;
    if (m == null) return false;
    _edit.listen(m.startFl, m.endFl);
    return true;
  }

  /// `Q` down.
  bool playOriginal() {
    final m = _selected.firstOrNull;
    if (m == null) return false;
    _edit.playOriginal(m);
    return true;
  }

  void stopOriginal() => _edit.stopOriginal();

  /// `Del`. False = no region is selected.
  bool remove() {
    final s = _selected;
    if (s.isEmpty) return false;
    _edit.remove(s);
    return true;
  }

  /// `R`: another song for the selected region.
  Future<void> replace() async {
    final m = _one;
    if (m == null) {
      if (_selected.isNotEmpty) say(_l.mregPickOne);
      return;
    }
    if (!await showRegionNotice(context, ref) || !context.mounted) return;
    ref.read(auditionProvider.notifier).stop();
    final picked = await showRegionSongPicker(context, projectId, m);
    if (picked == null || !context.mounted) return;
    final l = _l;
    final seconds = formatDecimal(context, Flicks.toSeconds(m.durationFl), 1);
    final r = await MusicEdit(
      ref,
      projectId,
    ).replaceRegion(m.clip.id, m.region.id, picked.song, loop: picked.loop);
    if (!context.mounted) return;
    if (r.clipIds.isNotEmpty) {
      return say(l.mregReplaced(seconds), undo: true);
    }
    final parts = [
      for (final name in r.banned) l.musicIsBanned(name),
      for (final (name, e) in r.failed)
        l.musicFileFailed(name, importErrorText(l, e)),
    ];
    if (parts.isNotEmpty) say(parts.join(' · '));
  }
}

const _noticeKey = 'region.noticeSeen';

/// Shown once per run even if it is to come again.
final _noticeShown = NotifierProvider<_Shown, bool>(_Shown.new);

class _Shown extends Notifier<bool> {
  @override
  bool build() => false;
  void set() => state = true;
}

/// The note about rights before the first region or replacement (F-055 8);
/// [again] = asked for. False = dismissed without "Đã hiểu".
Future<bool> showRegionNotice(
  BuildContext context,
  WidgetRef ref, {
  bool again = false,
}) async {
  final prefs = await ref.read(prefsStoreProvider.future);
  if (!context.mounted) return false;
  if (!again &&
      (prefs.get<bool>(_noticeKey) == true || ref.read(_noticeShown))) {
    return true;
  }
  // What asked may be gone when it is answered (the handles on phones).
  final shown = ref.read(_noticeShown.notifier);
  final hide = await showDialog<bool>(
    context: context,
    builder: (_) => _RegionNotice(again: again),
  );
  if (hide == null) return again;
  shown.set();
  prefs.set(_noticeKey, hide);
  return true;
}

class _RegionNotice extends StatefulWidget {
  const _RegionNotice({required this.again});

  final bool again;

  @override
  State<_RegionNotice> createState() => _RegionNoticeState();
}

class _RegionNoticeState extends State<_RegionNotice> {
  bool _hide = true;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return AlertDialog(
      key: const ValueKey('region-notice'),
      title: Text(l.mregNoticeTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AcSpace.s4,
            children: [
              Text(l.mregNoticeRisk, style: t.text.body),
              Text(l.mregNoticeRights, style: t.text.body),
              CheckboxListTile(
                key: const ValueKey('region-notice-hide'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _hide,
                onChanged: (v) => setState(() => _hide = v ?? false),
                title: Text(l.mregNoticeHide, style: t.text.bodyS),
              ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          key: const ValueKey('region-notice-ok'),
          onPressed: () => Navigator.of(context).pop(_hide),
          child: Text(l.mregNoticeOk),
        ),
      ],
    );
  }
}
