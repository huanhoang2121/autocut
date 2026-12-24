// Layout mode of the editor (F-064): which clip is being arranged, the
// selected region, live values while dragging, and the saved presets.
// Every release is one undo step (`layout.set` replaces the whole layout).

import 'dart:async';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/settings/prefs_store.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/canvas_background.dart';
import '../../editor/domain/clip_transform.dart';
import '../../editor/domain/timeline_model.dart';
import '../domain/region_layout.dart';

/// Shape kept while a region is resized: null = free, 0 = that of its box.
typedef RegionRatio = double?;

typedef LayoutCopy = ({int count, int skipped, bool mayShift});

class LayoutEdit {
  const LayoutEdit({
    this.clipId,
    this.selectedId,
    this.live,
    this.ratios = const {},
    this.drawing = false,
  });

  /// Clip being arranged; null = layout mode is off.
  final String? clipId;
  final String? selectedId;

  /// Shown instead of the stored layout during a drag.
  final List<RegionLayer>? live;

  /// Locked shapes by region id.
  final Map<String, double> ratios;

  RegionRatio get ratio => ratios[selectedId];

  /// The next drag on the source draws, also over existing regions.
  final bool drawing;

  LayoutEdit copyWith({
    String? Function()? selectedId,
    List<RegionLayer>? Function()? live,
    Map<String, double>? ratios,
    bool? drawing,
  }) => LayoutEdit(
    clipId: clipId,
    selectedId: selectedId == null ? this.selectedId : selectedId(),
    live: live == null ? this.live : live(),
    ratios: ratios ?? this.ratios,
    drawing: drawing ?? this.drawing,
  );
}

class LayoutEditController extends Notifier<LayoutEdit> {
  LayoutEditController(this.projectFolder);

  final String projectFolder;
  static int _seq = 0;

  @override
  LayoutEdit build() {
    ref.listen(editorControllerProvider(projectFolder), (_, _) => _follow());
    return const LayoutEdit();
  }

  String? _trackId;

  /// The canvas shows what is under the playhead, so the mode moves on to that
  /// clip of the same track (seeking, splitting, playing over a cut).
  void _follow() {
    final s = _s;
    if (s == null || state.clipId == null || state.live != null) return;
    final now = clip;
    if (now != null &&
        s.playheadFl >= now.startFl &&
        s.playheadFl < now.endFl) {
      return;
    }
    TimelineClip? next;
    for (final t in s.timeline.tracks) {
      if (t.id == _trackId) next = t.clipAt(s.playheadFl);
    }
    if (next != null && next.hasVideo) {
      final list = next.regions;
      final keep = list.any((r) => r.id == state.selectedId);
      state = LayoutEdit(
        clipId: next.id,
        selectedId: keep ? state.selectedId : list.lastOrNull?.id,
        ratios: state.ratios,
      );
    } else if (now == null) {
      state = const LayoutEdit();
    }
  }

  EditorController get _editor =>
      ref.read(editorControllerProvider(projectFolder).notifier);
  EditorState? get _s =>
      ref.read(editorControllerProvider(projectFolder)).value;

  TimelineClip? get clip {
    final id = state.clipId;
    return id == null ? null : _s?.timeline.clipById(id);
  }

  Size get canvas => _s?.canvasSize ?? const Size(1080, 1920);
  Size get source => clip?.sourceSize ?? const Size(1920, 1080);
  List<RegionLayer> get regions => state.live ?? clip?.regions ?? const [];

  bool get drawing => state.drawing;

  RegionLayer? get selected {
    for (final r in regions) {
      if (r.id == state.selectedId) return r;
    }
    return null;
  }

  static String _newId() =>
      'r_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_seq++}';

  /// "Vùng N" with the first number not in use.
  String freeName(String Function(int) nameOf) {
    var n = 1;
    while (regions.any((r) => r.name == nameOf(n))) {
      n++;
    }
    return nameOf(n);
  }

  RegionLayer make(CropRect src, String name) => RegionLayer(
    id: _newId(),
    name: name,
    src: src,
    box: freePlace(src, regions, source, canvas),
  );

  // ----------------------------------------------------------------- mode

  void open(TimelineClip c) {
    for (final t in _s?.timeline.tracks ?? const <TimelineTrack>[]) {
      if (t.clips.any((x) => x.id == c.id)) _trackId = t.id;
    }
    state = LayoutEdit(
      clipId: c.id,
      selectedId: c.regions.isEmpty ? null : c.regions.last.id,
    );
    // The clip must be under the playhead to be seen.
    final ph = _s?.playheadFl ?? 0;
    if (ph < c.startFl || ph >= c.endFl) _editor.setPlayhead(c.startFl);
  }

  Future<void> close() async {
    if (state.live != null) await endDrag();
    state = const LayoutEdit();
  }

  void select(String? id) => state = state.copyWith(selectedId: () => id);
  void setDrawing(bool on) => state = state.copyWith(drawing: on);

  // --------------------------------------------------------------- editing

  JsonMap _command(List<RegionLayer> list, [List<String>? clipIds]) => {
    'cmd': 'layout.set',
    'clipIds': clipIds ?? [state.clipId!],
    'regions': [for (final r in list) r.toJson()],
  };

  /// One undo step.
  Future<bool> commit(List<RegionLayer> list) async {
    if (state.clipId == null) return false;
    return await _editor.execute(_command(list)) != null;
  }

  Future<void> change(String id, RegionLayer Function(RegionLayer) f) =>
      commit(changed(id, f));

  List<RegionLayer> changed(String id, RegionLayer Function(RegionLayer) f) => [
    for (final r in regions) r.id == id ? f(r) : r,
  ];

  /// Newest live value not sent yet; one command is on its way at a time, so
  /// a fast pointer cannot pile up work.
  List<RegionLayer>? _unsent;
  Future<void>? _sending;

  bool _ending = false;

  /// A drag started while the last one was still being stored.
  bool _again = false;

  void beginDrag() {
    if (_ending) {
      _again = true;
      return;
    }
    if (state.live != null) return;
    state = state.copyWith(live: () => regions);
    _editor.beginGesture('Layout');
  }

  /// Live value of a drag or slider.
  void drag(String id, RegionLayer Function(RegionLayer) f) {
    if (state.live == null || _ending) return;
    final next = changed(id, f);
    state = state.copyWith(live: () => next);
    _unsent = next;
    _sending ??= _send();
  }

  Future<void> _send() async {
    while (_unsent != null && ref.mounted) {
      final list = _unsent!;
      _unsent = null;
      await _editor.execute(_command(list));
    }
    _sending = null;
  }

  Future<void> endDrag() async {
    if (_ending) {
      _again = false;
      return;
    }
    if (state.live == null) return;
    _ending = true;
    try {
      await _sending;
      if (!ref.mounted) return;
      await _editor.endGesture();
      if (ref.mounted) state = state.copyWith(live: () => null);
    } finally {
      _ending = false;
    }
    if (_again) {
      _again = false;
      if (ref.mounted) beginDrag();
    }
  }

  bool _nudging = false;

  /// Arrow keys: holding one down is one undo step, ended by [endNudge].
  void nudge(String id, Offset by) {
    if (!_nudging) {
      if (state.live != null) return;
      _nudging = true;
      beginDrag();
    }
    drag(id, (r) => r.copyWith(box: r.box.shift(by)));
  }

  bool endNudge() {
    if (!_nudging) return false;
    _nudging = false;
    unawaited(endDrag());
    return true;
  }

  RegionLayer withSource(RegionLayer r, CropRect src) =>
      r.copyWith(src: src).refit(source, canvas);

  /// Adds a region; under the others unless they would hide it.
  Future<void> add(RegionLayer r) async {
    if (regions.length >= RegionLayer.maxPerClip) return;
    final box = r.shownOn(canvas, source);
    final covered = regions.any((o) {
      if (o.hidden) return false;
      final b = o.shownOn(canvas, source).inflate(1);
      return b.contains(box.topLeft) && b.contains(box.bottomRight);
    });
    final list = covered ? [...regions, r] : [r, ...regions];
    state = state.copyWith(drawing: false);
    if (await commit(list) && ref.mounted) select(r.id);
  }

  Future<void> remove(String id) async {
    final list = regions;
    final i = list.indexWhere((r) => r.id == id);
    if (i < 0) return;
    final next = [...list]..removeAt(i);
    if (await commit(next) && ref.mounted) {
      select(next.isEmpty ? null : next[i.clamp(0, next.length - 1)].id);
    }
  }

  Future<void> duplicate(String id) async {
    final r = regions.firstWhere((x) => x.id == id);
    if (regions.length >= RegionLayer.maxPerClip) return;
    final copy = r.copyWith(
      id: _newId(),
      box: r.box.shift(const Offset(0.04, 0.03)),
    );
    if (await commit([...regions, copy]) && ref.mounted) select(copy.id);
  }

  /// [by] 1 = one layer up, -1 = one down.
  Future<void> reorder(String id, int by) async {
    final list = [...regions];
    final i = list.indexWhere((r) => r.id == id);
    final j = i + by;
    if (i < 0 || j < 0 || j >= list.length) return;
    final r = list.removeAt(i);
    list.insert(j, r);
    await commit(list);
  }

  /// The two topmost layers show each other's part of the source.
  Future<void> swapTop() async {
    final list = [...regions];
    if (list.length < 2) return;
    final a = list.last, b = list[list.length - 2];
    RegionLayer put(RegionLayer slot, RegionLayer from) {
      final r = slot
          .copyWith(
            id: from.id,
            name: from.name,
            src: from.src,
            flipH: from.flipH,
          )
          .refit(source, canvas);
      // The height may be another one now: stay at the edge it was near.
      final b = r.box, old = slot.box;
      return r.copyWith(
        box: b.shift(
          Offset(
            0,
            old.center.dy <= 0.5 ? old.top - b.top : old.bottom - b.bottom,
          ),
        ),
      );
    }

    list[list.length - 1] = put(a, b);
    list[list.length - 2] = put(b, a);
    await commit(list);
  }

  Future<void> applyTemplate(
    LayoutTemplate t,
    String Function(int number) nameOf,
  ) async {
    final next = t.apply(
      regions,
      source,
      canvas,
      make: (src, n) => make(src, nameOf(n)),
    );
    if (await commit(next) && ref.mounted) select(next.last.id);
  }

  Future<void> setRatio(RegionRatio ratio) async {
    final r = selected;
    if (r == null) return;
    state = state.copyWith(
      ratios: {
        for (final e in state.ratios.entries)
          if (e.key != r.id) e.key: e.value,
        r.id: ?ratio,
      },
    );
    final a = ratioOf(r);
    if (a == null) return;
    await change(r.id, (x) => withSource(x, withRatio(x.src, a, source)));
  }

  /// Width : height a region is held to, or null.
  double? ratioOf(RegionLayer? r) {
    final v = state.ratios[r?.id];
    if (v != 0 || r == null) return v;
    if (r.fit == RegionFit.free) return r.aspect(source);
    return (r.box.width * canvas.width) / (r.box.height * canvas.height);
  }

  /// Copies the layout of this clip to [clipIds] in one undo step. On a source
  /// of another shape free layers take the shape their region has there. Its own
  /// background goes along, to clips of the main track (F-004 8).
  Future<LayoutCopy?> copyTo(List<String> clipIds) async {
    final timeline = _s?.timeline;
    if (timeline == null) return null;
    final bySource = <Size, List<String>>{};
    var skipped = 0;
    for (final id in clipIds) {
      final c = timeline.clipById(id);
      if (c == null || !c.hasVideo) {
        skipped++;
      } else {
        (bySource[c.sourceSize] ??= []).add(c.id);
      }
    }
    final from = source;
    final own = clip?.background;
    final main = _onMain(clipIds);
    final ok =
        bySource.isEmpty ||
        await _editor.batch('Layout', [
          for (final e in bySource.entries)
            _command([
              for (final r in regions)
                LayoutPreset.sameShape(e.key, from)
                    ? r
                    : r.refit(e.key, canvas),
            ], e.value),
          if (own != null && main.isNotEmpty)
            {
              'cmd': 'background.set',
              'clipIds': main,
              'background': own.toJson(),
            },
        ]);
    if (!ok) return null;
    return (
      count: clipIds.length - skipped,
      skipped: skipped,
      mayShift: bySource.keys.any((x) => !LayoutPreset.sameShape(x, from)),
    );
  }

  List<String> _onMain(List<String> ids) => [
    for (final c in _s?.timeline.trackById('t_main')?.clips ?? <TimelineClip>[])
      if (ids.contains(c.id) && c.hasVideo) c.id,
  ];

  /// What a preset saved now keeps of the background behind the clip.
  ({CanvasBackground? background, ({String name, String fingerprint})? picture})
  get behind {
    final b = clip?.background ?? _s?.background ?? CanvasBackground.black;
    if (b.kind != BackgroundKind.image) return (background: b, picture: null);
    final m = _s?.media.where((m) => m.id == b.mediaId).firstOrNull;
    return m == null
        ? (background: CanvasBackground.black, picture: null)
        : (
            background: null,
            picture: (name: m.name, fingerprint: m.fingerprint),
          );
  }

  /// Background [p] gives this project: its picture if that is here too,
  /// else black. Null = the preset has none.
  CanvasBackground? _backgroundOf(LayoutPreset p) {
    final picture = p.picture;
    if (picture == null) return p.background;
    final id = _s?.media
        .where((m) => m.fingerprint == picture.fingerprint)
        .firstOrNull
        ?.id;
    return id == null ? CanvasBackground.black : CanvasBackground.image(id);
  }

  /// Name of the background picture of [p] this project does not have.
  String? missingPicture(LayoutPreset p) =>
      p.picture != null && _backgroundOf(p)?.kind != BackgroundKind.image
      ? p.picture!.name
      : null;

  /// Puts a preset on the clip; [useAspect] also turns the project to the
  /// canvas of the preset. One undo step.
  Future<bool> applyPreset(LayoutPreset p, {String? useAspect}) async {
    if (state.clipId == null) return false;
    final to = useAspect == null ? canvas : p.canvas;
    final list = [
      for (final r in p.regions) r.copyWith(id: _newId()).refit(source, to),
    ];
    final main = _onMain([state.clipId!]);
    final ok = await _editor.batch('Layout', [
      if (useAspect != null) {'cmd': 'project.set_aspect', 'aspect': useAspect},
      _command(list),
      if (_backgroundOf(p) case final b? when main.isNotEmpty)
        {'cmd': 'background.set', 'clipIds': main, 'background': b.toJson()},
    ]);
    if (ok && ref.mounted) select(list.last.id);
    return ok;
  }
}

final layoutEditProvider = NotifierProvider.autoDispose
    .family<LayoutEditController, LayoutEdit, String>(LayoutEditController.new);

/// Saved layouts of this machine.
class LayoutPresetsController extends Notifier<List<LayoutPreset>> {
  static const prefsKey = 'layoutPresets';

  @override
  List<LayoutPreset> build() {
    final saved = ref
        .watch(prefsStoreProvider)
        .value
        ?.get<List<Object?>>(prefsKey);
    final out = <LayoutPreset>[];
    for (final j in saved ?? const <Object?>[]) {
      try {
        out.add(LayoutPreset.fromJson(j! as Map));
      } on Object {
        // Damaged entry: leave it out.
      }
    }
    return out;
  }

  void _save(List<LayoutPreset> list) {
    ref.read(prefsStoreProvider).value?.set(prefsKey, [
      for (final p in list) p.toJson(),
    ]);
    state = list;
  }

  bool taken(String name, String creator, {String? except}) => state.any(
    (p) =>
        p.id != except &&
        p.creator == creator &&
        p.name.toLowerCase() == name.trim().toLowerCase(),
  );

  void add(LayoutPreset p) => _save([...state, p]);
  void remove(String id) => _save([
    for (final p in state)
      if (p.id != id) p,
  ]);
  void replace(LayoutPreset p) =>
      _save([for (final o in state) o.id == p.id ? p : o]);
}

final layoutPresetsProvider =
    NotifierProvider<LayoutPresetsController, List<LayoutPreset>>(
      LayoutPresetsController.new,
    );
