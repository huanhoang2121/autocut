// The thumbnail set being edited: every change goes through [edit], which
// keeps undo steps and saves by itself.

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/app_paths.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/font_library.dart';
import '../../editor/domain/subclip.dart';
import '../../profanity/application/profanity_controller.dart';
import '../../projects/application/projects_controller.dart';
import '../data/thumb_store.dart';
import '../domain/thumb_model.dart';
import '../domain/thumb_templates.dart';
import '../presentation/thumb_painter.dart' show placeOf;
import 'frame_source.dart';
import 'thumb_assets.dart';

enum ThumbFailure {
  frame,
  noSource,
  picture,
  save,
  tooManyLayers,
  tooManyVariants,
}

class ThumbState {
  const ThumbState({
    this.loading = true,
    this.tooNew = false,
    required this.doc,
    this.currentId,
    this.selectedId,
    this.canUndo = false,
    this.canRedo = false,
    this.busy = false,
    this.failure,
    this.badWords = const {},
    this.templates = const [],
  });

  final bool loading;

  /// Written by a newer app: nothing may be changed.
  final bool tooNew;
  final ThumbDoc doc;
  final String? currentId;
  final String? selectedId;
  final bool canUndo, canRedo;

  /// A frame is on its way.
  final bool busy;

  /// The last thing that went wrong; every one is a new object.
  final ({ThumbFailure what})? failure;

  /// Words to look at, by layer: first word and how many.
  final Map<String, List<(int, int)>> badWords;
  final List<ThumbTemplate> templates;

  ThumbVariant? get current => doc.variant(currentId);
  ThumbLayer? get selected => current?.layer(selectedId);

  ThumbState copyWith({
    bool? loading,
    bool? tooNew,
    ThumbDoc? doc,
    String? Function()? currentId,
    String? Function()? selectedId,
    bool? canUndo,
    bool? canRedo,
    bool? busy,
    ({ThumbFailure what})? failure,
    Map<String, List<(int, int)>>? badWords,
    List<ThumbTemplate>? templates,
  }) => ThumbState(
    loading: loading ?? this.loading,
    tooNew: tooNew ?? this.tooNew,
    doc: doc ?? this.doc,
    currentId: currentId == null ? this.currentId : currentId(),
    selectedId: selectedId == null ? this.selectedId : selectedId(),
    canUndo: canUndo ?? this.canUndo,
    canRedo: canRedo ?? this.canRedo,
    busy: busy ?? this.busy,
    failure: failure ?? this.failure,
    badWords: badWords ?? this.badWords,
    templates: templates ?? this.templates,
  );
}

class ThumbController extends Notifier<ThumbState> {
  ThumbController(this.projectId);

  static const _saveAfter = Duration(milliseconds: 400);
  static const _maxUndo = 200;

  final String projectId;
  late ThumbAssetCache assets;
  ThumbStore? _store;
  TemplateStore? _templates;
  final _pictureDirs = <String, String>{};
  final _undo = <(ThumbDoc, String?)>[];
  final _redo = <(ThumbDoc, String?)>[];
  String? _key;
  Timer? _timer;
  bool _dirty = false;
  int _failedSaves = 0;
  bool _gone = false;
  late Future<void> ready;

  @override
  ThumbState build() {
    assets = ThumbAssetCache(
      pathOf: _pathOf,
      families: (system) => ref.read(
        (system ? systemFontsProvider : bundledFontsProvider).future,
      ),
      fonts: ref.read(fontPreviewLoaderProvider),
    );
    final cache = assets;
    ref.onDispose(() {
      _gone = true;
      _timer?.cancel();
      if (_dirty) unawaited(_store?.save(_last));
      cache.dispose();
    });
    // The same object is built again when the provider is refreshed.
    _gone = _dirty = false;
    _undo.clear();
    _redo.clear();
    _key = null;
    _last = ThumbDoc(const []);
    ready = _open();
    return ThumbState(doc: _last);
  }

  late ThumbDoc _last;

  String? _pathOf(String name) {
    if (!isPictureName(name)) return null;
    final own = _store?.pathOf(name);
    if (own != null && File(own).existsSync()) return own;
    final dir = _pictureDirs[name];
    return dir == null ? null : p.join(dir, name);
  }

  Future<void> _open() async {
    final repo = await ref.read(projectRepositoryProvider.future);
    final paths = await ref.read(appPathsProvider.future);
    if (_gone) return;
    final store = _store = ThumbStore(repo.dirOf(projectId));
    _templates = TemplateStore(paths.appDataDir);
    var tooNew = false;
    try {
      _last = await store.load();
      if (_last.variants.isNotEmpty) await store.sweep(_last.files);
    } on ThumbsTooNew {
      tooNew = true;
    } on FileSystemException {
      _fail(ThumbFailure.save);
    }
    if (_gone) return;
    final show = _last.variant(_last.chosenId) ?? _last.variants.lastOrNull;
    state = state.copyWith(
      loading: false,
      tooNew: tooNew,
      doc: _last,
      currentId: () => show?.id,
      templates: _readTemplates(),
    );
    unawaited(_checkAll());
  }

  List<ThumbTemplate> _readTemplates() {
    final own = _templates!.list();
    for (final t in own) {
      for (final f in ThumbVariant(t.variant).files) {
        _pictureDirs[f] = _templates!.dirOf(t.id);
      }
    }
    return [...builtInTemplates, ...own];
  }

  void _fail(ThumbFailure what) {
    if (!_gone) state = state.copyWith(failure: (what: what));
  }

  // ------------------------------------------------------------ change, undo

  /// Puts [doc] in place. Changes with the same [key] in a row are one undo
  /// step, until [endEdit].
  void _set(ThumbDoc doc, {String? key, String? Function()? currentId}) {
    if (state.tooNew || state.loading || identical(doc, state.doc)) return;
    if (key == null || key != _key) {
      _undo.add((state.doc, state.currentId));
      if (_undo.length > _maxUndo) _undo.removeAt(0);
    }
    _key = key;
    _redo.clear();
    _show(doc, currentId: currentId);
  }

  void _show(ThumbDoc doc, {String? Function()? currentId}) {
    _last = doc;
    var id = currentId == null ? state.currentId : currentId();
    if (doc.variant(id) == null) id = doc.variants.lastOrNull?.id;
    final keep = doc.variant(id)?.layer(state.selectedId) != null;
    state = state.copyWith(
      doc: doc,
      currentId: () => id,
      selectedId: keep ? null : () => null,
      canUndo: _undo.isNotEmpty,
      canRedo: _redo.isNotEmpty,
    );
    _dirty = true;
    _timer?.cancel();
    _timer = Timer(_saveAfter, () => unawaited(flush()));
  }

  void endEdit() => _key = null;

  Future<void> flush() async {
    _timer?.cancel();
    if (!_dirty || _store == null) return;
    _dirty = false;
    try {
      await _store!.save(_last);
      _failedSaves = 0;
    } on FileSystemException {
      _dirty = true;
      if (_gone) return;
      // A virus scanner or a backup may hold the file for a moment: said
      // only when it goes on, and tried again all the same.
      if (++_failedSaves == 4) _fail(ThumbFailure.save);
      _timer?.cancel();
      _timer = Timer(
        _failedSaves < 4 ? _saveAfter : const Duration(seconds: 10),
        () => unawaited(flush()),
      );
    }
  }

  void undo() => _step(_undo, _redo);
  void redo() => _step(_redo, _undo);

  void _step(List<(ThumbDoc, String?)> from, List<(ThumbDoc, String?)> to) {
    if (from.isEmpty || state.tooNew) return;
    final (doc, id) = from.removeLast();
    to.add((state.doc, state.currentId));
    _key = null;
    _show(doc, currentId: () => id);
    unawaited(_checkAll());
  }

  void edit(ThumbVariant Function(ThumbVariant v) change, {String? key}) {
    final v = state.current;
    if (v == null) return;
    final next = change(v);
    if (identical(next, v)) return;
    _set(
      state.doc.copyWith(
        variants: [for (final o in state.doc.variants) o.id == v.id ? next : o],
      ),
      key: key == null ? null : '${v.id}/$key',
    );
  }

  void editLayer(String id, JsonMap patch, {String? key}) {
    final l = state.current?.layer(id);
    if (l == null) return;
    edit((v) => v.replace(l.set(patch)), key: key == null ? null : '$id/$key');
  }

  // ---------------------------------------------------------------- variants

  void show(String id) {
    endEdit();
    state = state.copyWith(currentId: () => id, selectedId: () => null);
    unawaited(_checkAll());
  }

  void select(String? layerId) {
    endEdit();
    state = state.copyWith(selectedId: () => layerId);
  }

  bool get _full {
    if (state.doc.variants.length < maxVariants) return false;
    _fail(ThumbFailure.tooManyVariants);
    return true;
  }

  Future<void> addFrom(
    ThumbTemplate t, {
    required String name,
    String title = '',
    String? subclipId,
  }) async {
    if (_full) return;
    await _adopt(t);
    if (_gone) return;
    var v = variantFrom(t, name: name).set({'subclipId': subclipId});
    if (title.trim().isNotEmpty) {
      for (final l in v.layers) {
        if (l.slot == 'title') {
          v = v.replace(fillTitle(l, _clip(title)));
          break;
        }
      }
    }
    _add(v);
    unawaited(_checkAll());
  }

  static String _clip(String s) => s.characters.take(maxThumbText).toString();

  void _add(ThumbVariant v, {String? after}) {
    final list = [...state.doc.variants];
    final i = after == null ? -1 : list.indexWhere((o) => o.id == after);
    list.insert(i < 0 ? list.length : i + 1, v);
    endEdit();
    _set(state.doc.copyWith(variants: list), currentId: () => v.id);
  }

  void duplicateVariant(String id, String name) {
    final v = state.doc.variant(id);
    if (v == null || _full) return;
    _add(
      v
          .withLayers([
            for (final l in v.layers) l.set({'id': newThumbId('l_')}),
          ])
          .set({'id': newThumbId('v_'), 'name': name}),
      after: id,
    );
  }

  void renameVariant(String id, String name) {
    final n = name.trim();
    final v = state.doc.variant(id);
    if (v == null || n.isEmpty || n == v.name) return;
    _set(
      state.doc.copyWith(
        variants: [
          for (final o in state.doc.variants)
            o.id == id ? o.set({'name': n.characters.take(50).toString()}) : o,
        ],
      ),
    );
  }

  void deleteVariant(String id) {
    if (state.doc.variant(id) == null) return;
    _set(
      state.doc.copyWith(
        variants: [
          for (final o in state.doc.variants)
            if (o.id != id) o,
        ],
        chosenId: () => state.doc.chosenId == id ? null : state.doc.chosenId,
      ),
    );
  }

  void choose(String id) => _set(
    state.doc.copyWith(chosenId: () => state.doc.chosenId == id ? null : id),
  );

  void setSize(int w, int h) =>
      edit((v) => v.size == pixelSize(w, h) ? v : v.resized(w, h));

  // ------------------------------------------------------------------ layers

  bool _room() {
    final v = state.current;
    if (v == null || state.tooNew) return false;
    if (v.layers.length < maxLayers) return true;
    _fail(ThumbFailure.tooManyLayers);
    return false;
  }

  void _addLayer(ThumbLayer l) {
    if (!_room()) return;
    edit((v) => v.withLayers([...v.layers, l]));
    select(l.id);
  }

  void addText(String text) => _addLayer(
    ThumbLayer({
      'id': newThumbId('l_'),
      'type': 'text',
      'text': text,
      'x': .5,
      'y': .5,
      'font': const FontRef(family: 'Be Vietnam Pro', weight: 800).toJson(),
      'size': 96,
      'fill': '#FFE14D',
      'upper': true,
      'align': 'center',
      'outline': {'width': 6, 'color': '#000000'},
    }),
  );

  void addShape(String shape) => _addLayer(
    ThumbLayer({
      'id': newThumbId('l_'),
      'type': 'shape',
      'shape': shape,
      'x': .5,
      'y': .5,
      'w': shape == 'ellipse' ? 300 : 640,
      'h': shape == 'ellipse' ? 300 : 160,
      if (shape == 'round') ...{'shape': 'rect', 'radius': 24},
      'fill': '#F9D308',
    }),
  );

  void duplicateLayer(String id) {
    final l = state.current?.layer(id);
    if (l == null || !_room()) return;
    final copy = l.set({
      'id': newThumbId('l_'),
      'x': l.x + .02,
      'y': l.y + .02,
      'slot': null,
      'optional': null,
    });
    edit(
      (v) => v.withLayers([
        for (final o in v.layers) ...[o, if (o.id == id) copy],
      ]),
    );
    select(copy.id);
  }

  void deleteLayer(String id) => edit(
    (v) => v.withLayers([
      for (final l in v.layers)
        if (l.id != id) l,
    ]),
  );

  /// To place [to] from the bottom.
  void moveLayer(String id, int to) => edit((v) {
    final list = [...v.layers];
    final from = list.indexWhere((l) => l.id == id);
    if (from < 0) return v;
    final l = list.removeAt(from);
    final at = to.clamp(0, list.length);
    if (at == from) return v;
    return v.withLayers(list..insert(at, l));
  });

  void nudge(double dx, double dy) {
    final v = state.current, l = state.selected;
    if (v == null || l == null || l.locked) return;
    editLayer(l.id, {
      'x': l.x + dx / v.size.width,
      'y': l.y + dy / v.size.height,
    }, key: 'nudge');
  }

  /// Another side to line up on; the words stay where they are.
  void setAlign(String id, String align) {
    final v = state.current, l = v?.layer(id);
    if (v == null || l == null) return;
    final next = l.set({'align': align});
    final d =
        placeOf(v, l, assets).center.dx - placeOf(v, next, assets).center.dx;
    endEdit();
    editLayer(id, {'align': align, 'x': l.x + d / v.size.width});
  }

  /// New words; colours stay with theirs.
  void setText(String id, String text) {
    final l = state.current?.layer(id);
    if (l == null) return;
    final t = _clip(text);
    if (t == l.text) return;
    final own = l.json['wordFills'];
    editLayer(id, {
      'text': t,
      if (own is Map) 'wordFills': movedWordFills(l.text, t, own.cast()),
    }, key: 'text');
    _checkSoon();
  }

  /// Colour of single words; null gives them back the colour of the text.
  void setWordFill(String id, Set<int> words, ThumbFill? fill, {String? key}) {
    final l = state.current?.layer(id);
    if (l == null || words.isEmpty) return;
    final now = {
      for (final e in l.wordFills.entries) '${e.key}': e.value.toJson(),
    };
    for (final w in words) {
      fill == null ? now.remove('$w') : now['$w'] = fill.toJson();
    }
    editLayer(id, {'wordFills': now}, key: key);
  }

  void setBackground(JsonMap patch, {String? key}) => edit((v) {
    final b = {...v.background, ...patch};
    return v.set({'background': b});
  }, key: key == null ? null : 'bg/$key');

  // ---------------------------------------------------------------- pictures

  EditorState? get _editor =>
      ref.read(editorControllerProvider(projectId)).value;

  BuiltFrames? _built;

  /// Shared by the frame bar and the buttons.
  Future<BuiltFrames?> builtFrames() async {
    final e = _editor;
    if (e == null) return null;
    final engine = await ref.read(engineProvider.future);
    if (_gone) return null;
    if (_built == null) {
      final b = _built = BuiltFrames(engine, e.handle, e.canvasSize);
      ref.onDispose(() => unawaited(b.dispose()));
    }
    return _built;
  }

  /// Decoded picture to a file of the set; what a layer needs to show it.
  Future<JsonMap> _keep(ui.Image img, ThumbSource source) async {
    try {
      // A finished frame never has holes.
      final alpha = !source.isFrame && await hasAlpha(img);
      final file = await _store!.addPicture(await pngOf(img));
      final out = {
        'file': file,
        'pw': img.width,
        'ph': img.height,
        'alpha': alpha,
        'source': source.toJson(),
      };
      if (!_gone) assets.put(file, img.clone());
      return out;
    } finally {
      img.dispose();
    }
  }

  Future<JsonMap?> _busy(
    ThumbFailure onError,
    Future<JsonMap?> Function() f,
  ) async {
    state = state.copyWith(busy: true);
    try {
      return await f();
    } on Object catch (e) {
      debugPrint('thumbnail: ${e.runtimeType}');
      _fail(onError);
      return null;
    } finally {
      if (!_gone) state = state.copyWith(busy: false);
    }
  }

  Future<JsonMap?> _frame(ThumbSource s) => _busy(ThumbFailure.frame, () async {
    if (s.kind == 'built') {
      final b = await builtFrames();
      return b == null ? null : _keep(await b.grab(s.timeFl), s);
    }
    final engine = await ref.read(engineProvider.future);
    return _keep(await grabSourceFrame(engine, s.locator, s.timeFl), s);
  });

  /// New picture layer, or into the first place that waits for one.
  Future<void> addFrame(ThumbSource s) async {
    final id = state.currentId;
    if (id == null || state.busy) return;
    final empty = _emptyPlace(false);
    if (empty == null && !_room()) return;
    final pic = await _frame(s);
    if (pic != null && !_gone && state.currentId == id) _put(pic, true, empty);
  }

  /// Another moment for layer [layerId]; place, size and crop stay.
  Future<void> swapFrame(String layerId, ThumbSource s) async {
    if (state.busy) return;
    final pic = await _frame(s);
    final l = _gone ? null : state.current?.layer(layerId);
    if (pic != null && l != null) {
      endEdit();
      edit((v) => v.replace(swapImage(l, pic)));
    }
  }

  String? _emptyPlace(bool alpha) {
    final empty = [
      for (final l in state.current?.layers ?? const <ThumbLayer>[])
        if (l.isImage && l.isEmptySlot) l,
    ];
    final own = empty.where((l) => (l.slot == 'cutout') == alpha);
    return (own.firstOrNull ??
            (alpha ? null : empty.where((l) => !l.optional).firstOrNull))
        ?.id;
  }

  void _put(JsonMap pic, bool cover, String? place) {
    final slot = state.current?.layer(place);
    endEdit();
    if (slot != null) {
      edit((v) => v.replace(fillImage(slot, pic)));
      select(slot.id);
      return;
    }
    final v = state.current;
    if (v == null || !_room()) return;
    final l = newImageLayer(v, pic, cover: cover);
    // A whole picture goes under the words, a logo on top.
    final under = cover
        ? v.layers.lastIndexWhere((o) => o.isImage) + 1
        : v.layers.length;
    edit((v) => v.withLayers([...v.layers]..insert(under, l)));
    select(l.id);
  }

  Future<JsonMap?> _file(String path) => _busy(ThumbFailure.picture, () async {
    final img = await decodePicture(await File(path).readAsBytes());
    return _keep(img, ThumbSource('file', locator: path));
  });

  /// A picture of this machine: a cut-out person or a photo takes the place
  /// that waits for it, a logo becomes a layer.
  Future<void> addPictureFile(String path) async {
    final id = state.currentId;
    if (id == null || state.busy) return;
    final pic = await _file(path);
    if (pic == null || _gone || state.currentId != id) return;
    final alpha = pic['alpha'] == true;
    final big = (pic['ph']! as int) >= 300;
    _put(pic, !alpha, big ? _emptyPlace(alpha) : null);
  }

  Future<void> swapPictureFile(String layerId, String path) async {
    if (state.busy) return;
    final pic = await _file(path);
    final l = _gone ? null : state.current?.layer(layerId);
    if (pic != null && l != null) {
      endEdit();
      edit((v) => v.replace(swapImage(l, pic)));
    }
  }

  Future<void> setBackgroundFile(String path) async {
    final id = state.currentId;
    if (state.busy) return;
    final pic = await _file(path);
    if (pic == null || _gone || state.currentId != id) return;
    setBackground({'kind': 'image', 'file': pic['file']});
  }

  // --------------------------------------------------------------- templates

  Future<void> _adopt(ThumbTemplate t) async {
    if (t.builtIn) return;
    await _store!.adopt(_templates!.dirOf(t.id), ThumbVariant(t.variant).files);
  }

  Future<void> apply(ThumbTemplate t) async {
    await _adopt(t);
    if (_gone) return;
    endEdit();
    edit((v) => applyTemplate(v, t));
    unawaited(_checkAll());
  }

  bool nameTaken(String name, String creator, {String? except}) =>
      state.templates.any(
        (t) =>
            t.id != except &&
            t.creator == creator &&
            t.name.toLowerCase() == name.trim().toLowerCase(),
      );

  Future<bool> saveTemplate({
    required String name,
    required String creator,
    Set<String> keepText = const {},
  }) => _templateWork((s) async {
    final v = state.current;
    if (v == null) return;
    await s.save(
      name: name.trim(),
      creator: creator,
      variant: templateVariant(v, keepText: keepText),
      picturesDir: _store!.dir,
    );
  });

  Future<bool> renameTemplate(ThumbTemplate t, String name) =>
      _templateWork((s) => s.rename(t, name.trim()));

  Future<bool> duplicateTemplate(
    ThumbTemplate t,
    String name,
    String creator,
  ) => _templateWork(
    (s) => s.save(
      name: name.trim(),
      creator: creator,
      variant: t.variant,
      picturesDir: s.dirOf(t.id),
    ),
  );

  Future<bool> deleteTemplate(ThumbTemplate t) =>
      _templateWork((s) => s.delete(t));

  Future<bool> _templateWork(Future<void> Function(TemplateStore) f) async {
    try {
      await f(_templates!);
    } on FileSystemException {
      _fail(ThumbFailure.save);
      return false;
    }
    if (!_gone) state = state.copyWith(templates: _readTemplates());
    return true;
  }

  // ------------------------------------------------------------------- words

  Timer? _wordTimer;

  void _checkSoon() {
    _wordTimer?.cancel();
    _wordTimer = Timer(const Duration(milliseconds: 300), () {
      if (!_gone) unawaited(_checkAll());
    });
  }

  static final _edges = RegExp(
    r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$',
    unicode: true,
  );

  static String _phrase(List<String> words, (int, int) m) => words
      .skip(m.$1)
      .take(m.$2)
      .map((w) => w.toLowerCase().replaceAll(_edges, ''))
      .join(' ');

  /// Same list and rules as the subtitles (F-052).
  Future<void> _checkAll() async {
    final v = state.current;
    if (v == null) return;
    final found = <String, List<(int, int)>>{};
    try {
      final engine = await ref.read(engineProvider.future);
      final list = await ref.read(wordListProvider.future);
      for (final l in v.layers) {
        final words = l.isText ? wordsOf(l.text) : const <String>[];
        if (words.isEmpty) continue;
        final r = await engine.matchProfanity(
          words: [
            for (final (i, w) in words.indexed)
              {'text': w, 'startFl': i * 1000, 'endFl': i * 1000 + 900},
          ],
          list: list,
        );
        final fine = {
          for (final w in (l.json['okWords'] as List? ?? const [])) '$w',
        };
        final hits = [
          for (final m in (r['matches'] as List? ?? const []).cast<Map>())
            (m['first']! as int, m['count']! as int),
        ]..removeWhere((m) => fine.contains(_phrase(words, m)));
        if (hits.isNotEmpty) found[l.id] = hits;
      }
    } on EngineException {
      return; // Only a hint.
    }
    if (_gone || state.currentId != v.id) return;
    if ('$found' != '${state.badWords}') {
      state = state.copyWith(badWords: found);
    }
  }

  /// Every flagged syllable becomes "piu".
  void coverWords(String layerId) {
    final l = state.current?.layer(layerId);
    final hits = state.badWords[layerId];
    if (l == null || hits == null) return;
    final bad = {
      for (final (first, count) in hits)
        for (var i = 0; i < count; i++) first + i,
    };
    var i = 0;
    endEdit();
    editLayer(layerId, {
      'text': l.text.replaceAllMapped(
        RegExp(r'\S+'),
        (m) => bad.contains(i++) ? 'piu' : m[0]!,
      ),
    });
    unawaited(_checkAll());
  }

  void ignoreWords(String layerId) {
    final l = state.current?.layer(layerId);
    final hits = state.badWords[layerId];
    if (l == null || hits == null) return;
    final words = wordsOf(l.text);
    endEdit();
    editLayer(layerId, {
      'okWords': {
        for (final w in (l.json['okWords'] as List? ?? const [])) '$w',
        for (final m in hits) _phrase(words, m),
      }.toList(),
    });
    unawaited(_checkAll());
  }
}

/// `Size` of whole pixels.
ui.Size pixelSize(int w, int h) => ui.Size(w.toDouble(), h.toDouble());

final thumbProvider = NotifierProvider.autoDispose
    .family<ThumbController, ThumbState, String>(ThumbController.new);

/// File name without ending (F-066 10).
String thumbFileName(
  ThumbVariant v, {
  required String projectName,
  required List<Subclip> subclips,
  String? liveDate,
  bool Function(String name)? taken,
}) {
  if (liveDate != null && liveDate.isNotEmpty) {
    for (final s in subclips) {
      if (s.id == v.subclipId && s.part) {
        return '${liveDate}Talkshow_${'${s.number}'.padLeft(2, '0')}_Thumb';
      }
    }
    if (v.template == templateLive) {
      final name = '${liveDate}_Thumb';
      return taken?.call(name) ?? false ? '${liveDate}_Live_Thumb' : name;
    }
  }
  return '${projectName}_thumb_${v.name}';
}

/// Snapping of a dragged box to the edges and middle of the page and of other
/// layers; [reach] in canvas px.
({Offset shift, double? x, double? y}) snapThumb(
  ui.Rect moving,
  Iterable<ui.Rect> others,
  ui.Size page,
  double reach,
) {
  (double, double)? best(List<double> mine, Iterable<double> lines) {
    (double, double)? out;
    for (final line in lines) {
      for (final m in mine) {
        final d = line - m;
        if (d.abs() <= reach && (out == null || d.abs() < out.$1.abs())) {
          out = (d, line);
        }
      }
    }
    return out;
  }

  final x = best(
    [moving.left, moving.center.dx, moving.right],
    [
      0,
      page.width / 2,
      page.width,
      for (final o in others) ...[o.left, o.center.dx, o.right],
    ],
  );
  final y = best(
    [moving.top, moving.center.dy, moving.bottom],
    [
      0,
      page.height / 2,
      page.height,
      for (final o in others) ...[o.top, o.center.dy, o.bottom],
    ],
  );
  return (shift: Offset(x?.$1 ?? 0, y?.$1 ?? 0), x: x?.$2, y: y?.$2);
}

/// Whole degrees, held at 0 and ±90 within 3 (F-066 4).
double snapAngle(double deg, {bool hold = true}) {
  var d = (deg + 180) % 360 - 180;
  if (hold) {
    for (final s in const [0.0, 90.0, -90.0, 180.0, -180.0]) {
      if ((d - s).abs() <= 3) return s;
    }
  }
  d = d.roundToDouble();
  return math.max(-180, math.min(180, d));
}
