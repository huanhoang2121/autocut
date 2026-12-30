// Editor session: opens the project through EngineApi, mirrors its JSON into
// a TimelineModel, keeps selection/playhead, and sends edit commands.

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/engine/fake_engine.dart';
import '../../../core/engine/media_ranges.dart';
import '../../../core/platform/app_paths.dart';
import '../../media/domain/media_item.dart';
import '../../music_volume/domain/volume_points.dart';
import '../domain/canvas_background.dart';
import '../domain/clip_look.dart';
import '../domain/clip_speed.dart';
import '../domain/clip_transform.dart';
import '../domain/subclip.dart';
import '../domain/timeline_model.dart';
import 'inspector_ui.dart';

class EditorState {
  const EditorState({
    required this.handle,
    required this.projectDocId,
    required this.name,
    required this.aspect,
    required this.timeline,
    this.media = const [],
    this.canvasSize = const Size(1080, 1920),
    this.selection = const {},
    this.playheadFl = 0,
    this.zoom = 1,
    this.canUndo = false,
    this.canRedo = false,
    this.revision = 0,
    this.missingFonts = const [],
    this.subclips = const [],
    this.highlight = const HighlightOptions(),
    this.range,
    this.subclipId,
    this.creatorId,
    this.background = CanvasBackground.black,
    this.volumeStatus = const {},
  });

  /// Music clips with volume points, by id (F-071).
  final Map<String, VolumeStatus> volumeStatus;

  /// Canvas background of the project (F-004); clips may have their own.
  final CanvasBackground background;

  final ProjectHandle handle;
  final String projectDocId;
  final String name;
  final ProjectAspect aspect;
  final TimelineModel timeline;

  /// Project media pool (F-002 6), in import order.
  final List<MediaItem> media;

  /// Canvas in output pixels (`settings.canvas`, e.g. 1080×1920).
  final Size canvasSize;
  final Set<String> selection;
  final int playheadFl;

  /// Saved timeline zoom (px per second), restored on reopen (F-001 4).
  final double zoom;
  final bool canUndo;
  final bool canRedo;
  final int revision;

  /// Fonts not on this machine, reported when the project was opened; empty
  /// after the notice was dismissed. Clips show their own live state
  /// ([ClipText.fontReplaced]).
  final List<MissingFont> missingFonts;

  /// Child clips in timeline order (F-074).
  final List<Subclip> subclips;
  final HighlightOptions highlight;

  /// Range marked on the "Clip con" strip (start, end); not saved.
  final (int, int)? range;

  /// Child clip shown in the panels. Clips, [range] and a child clip are
  /// never selected at the same time.
  final String? subclipId;
  final String? creatorId;

  /// Some media are only partly on this machine (F-073 7b).
  bool get partialMedia => media.any((m) => m.partial);

  Subclip? get subclip => subclipById(subclipId);

  Subclip? subclipById(String? id) =>
      subclips.where((s) => s.id == id).firstOrNull;

  /// What "Tạo clip con" and "Autocut" work on: the marked range, or the
  /// selected main-track clips when they follow one another (F-074 1).
  ({(int, int)? range, bool notAdjacent}) get target {
    if (range != null) return (range: range, notAdjacent: false);
    final clips = [
      for (final c in timeline.trackById('t_main')?.clips ?? <TimelineClip>[])
        if (selection.contains(c.id)) c,
    ];
    if (clips.isEmpty) return (range: null, notAdjacent: false);
    final frame = Flicks.perSecond * timeline.fps.den / timeline.fps.num;
    for (var i = 1; i < clips.length; i++) {
      if (clips[i].startFl - clips[i - 1].endFl > frame) {
        return (range: null, notAdjacent: true);
      }
    }
    return (range: (clips.first.startFl, clips.last.endFl), notAdjacent: false);
  }

  /// The project is divided into parts (F-063 14); it has no other child
  /// clips then.
  bool get hasParts => subclips.any((s) => s.part);

  /// Things worth a look on [s]; none of them blocks the export.
  Set<SubclipFlag> flagsOf(Subclip s) {
    if (s.part) return const {};
    final text = timeline.clipById(s.titleClipId ?? '')?.text;
    return {
      if (text == null) SubclipFlag.noTitle,
      if (text?.tooLong ?? false) SubclipFlag.longTitle,
      if (text?.fontReplaced ?? false) SubclipFlag.fontReplaced,
      if (s.tooShort) SubclipFlag.tooShort,
    };
  }

  EditorState copyWith({
    String? name,
    ProjectAspect? aspect,
    TimelineModel? timeline,
    List<MediaItem>? media,
    Size? canvasSize,
    Set<String>? selection,
    int? playheadFl,
    double? zoom,
    bool? canUndo,
    bool? canRedo,
    int? revision,
    List<MissingFont>? missingFonts,
    List<Subclip>? subclips,
    HighlightOptions? highlight,
    (int, int)? Function()? range,
    String? Function()? subclipId,
    String? Function()? creatorId,
    CanvasBackground? background,
    Map<String, VolumeStatus>? volumeStatus,
  }) => EditorState(
    handle: handle,
    projectDocId: projectDocId,
    name: name ?? this.name,
    aspect: aspect ?? this.aspect,
    timeline: timeline ?? this.timeline,
    media: media ?? this.media,
    canvasSize: canvasSize ?? this.canvasSize,
    selection: selection ?? this.selection,
    playheadFl: playheadFl ?? this.playheadFl,
    zoom: zoom ?? this.zoom,
    canUndo: canUndo ?? this.canUndo,
    canRedo: canRedo ?? this.canRedo,
    revision: revision ?? this.revision,
    missingFonts: missingFonts ?? this.missingFonts,
    subclips: subclips ?? this.subclips,
    highlight: highlight ?? this.highlight,
    range: range == null ? this.range : range(),
    subclipId: subclipId == null ? this.subclipId : subclipId(),
    creatorId: creatorId == null ? this.creatorId : creatorId(),
    background: background ?? this.background,
    volumeStatus: volumeStatus ?? this.volumeStatus,
  );
}

/// Text clips changed, and the ones whose motion got less time than asked for.
typedef MotionResult = ({int count, Map<String, int> limited});

class EditorController extends AsyncNotifier<EditorState> {
  EditorController(this.projectFolder);

  /// Folder name under `<AppData>/Autocut/projects/`.
  final String projectFolder;

  late EngineApi _engine;
  final _errors = StreamController<EngineException>.broadcast();

  /// Engine errors from user actions (UI shows a snackbar).
  Stream<EngineException> get errors => _errors.stream;

  final _partialMedia = StreamController<void>.broadcast();

  /// An edit was held back because the package held only a part of the media
  /// (F-073 7b). Once per operation.
  Stream<void> get partialMedia => _partialMedia.stream;

  void reportPartialMedia() {
    if (!_partialMedia.isClosed) _partialMedia.add(null);
  }

  /// Whether one of the engine's answers says so.
  static bool heldToPartial(Iterable<JsonMap> results) =>
      results.any((r) => r['clamped'] == partialMediaRange);

  final _subclipsGone = StreamController<int>.broadcast();

  /// An edit removed all content of that many child clips (F-074 5e).
  Stream<int> get subclipsGone => _subclipsGone.stream;

  @override
  Future<EditorState> build() async {
    _engine = await ref.watch(engineProvider.future);
    final paths = await ref.watch(appPathsProvider.future);
    final opened = await _engine.openProject(paths.projectDir(projectFolder));
    final handle = opened.handle;
    final engine = _engine;
    final open = ref.read(openEditorsProvider);
    ref.onDispose(() {
      _closed = true;
      open.remove(this);
      _errors.close();
      _subclipsGone.close();
      _partialMedia.close();
      _typingTimer?.cancel();
      // The engine discards an open transaction on close: commit a gesture
      // or batch still in flight first, then save and release the lock.
      // A font only being tried is not kept.
      final trial = _session?.trial ?? false;
      unawaited(closeProjectCommitting(engine, handle, rollback: trial));
    });
    final doc = await engine.getJson(handle, 'project');
    final sub = engine.events
        .where(
          (e) =>
              e.type == EngineEventType.projectChanged &&
              e.objectId == doc['id'],
        )
        .listen((_) => _reload());
    ref.onDispose(sub.cancel);
    final files = engine.events
        .where((e) => e.type == EngineEventType.mediaStatus)
        .listen((e) {
          final item = state.value?.media
              .where((m) => m.id == e.objectId)
              .firstOrNull;
          if (!state.hasValue) _statusDue = true;
          // Told for every file after opening; most are where they were.
          if (item == null ||
              (e.data?['status'] == 'offline') == item.offline) {
            return;
          }
          _reload();
        });
    ref.onDispose(files.cancel);
    await _addStatus(handle, doc);
    final ui = (doc['ui'] as Map?) ?? const {};
    await _measureTexts(doc);
    final history = await engine.getHistory(handle);
    final volumes = await _volumeStatus(handle, doc);
    // The project is already on screen when a collaborator hears of it.
    Timer.run(() {
      if (_closed) return;
      open.add(this);
      if (_statusDue) _reload();
    });
    return _fromDoc(
      EditorState(
        handle: handle,
        projectDocId: doc['id'] as String,
        name: doc['name'] as String,
        aspect: ProjectAspect.portrait,
        timeline: TimelineModel.empty,
        playheadFl: (ui['playheadFl'] as int?) ?? 0,
        zoom: (ui['timelineZoom'] as num?)?.toDouble() ?? 1,
        missingFonts: MissingFont.fromWarnings(opened.warnings),
        volumeStatus: volumes,
      ),
      doc,
      history,
    );
  }

  bool _closed = false;

  /// A file's status came while the project was still being read.
  bool _statusDue = false;

  /// Whether each file is there (F-001 6): the project JSON does not say.
  Future<void> _addStatus(ProjectHandle h, JsonMap doc) async {
    final media = (doc['media'] as List? ?? const []).cast<Map>();
    if (media.isEmpty) return;
    try {
      final list = (await _engine.getJson(h, 'media'))['media'];
      final status = {
        if (list is List)
          for (final m in list.cast<Map>()) m['id']: m['status'],
      };
      for (final m in media) {
        m['status'] = status[m['id']];
      }
    } on EngineException {
      // Shown as if they were there.
    }
  }

  /// Which volume points no longer fit the video (F-071).
  Future<Map<String, VolumeStatus>> _volumeStatus(
    ProjectHandle h,
    JsonMap doc,
  ) async {
    if (!_engine.canAutoVolume) return const {};
    final any = (doc['tracks'] as List? ?? const []).cast<Map>().any(
      (t) =>
          t['type'] == 'audio' &&
          (t['items'] as List).cast<Map>().any(
            (c) => (c['audio'] as Map?)?['volumeKeyframes'] != null,
          ),
    );
    if (!any) return const {};
    try {
      return VolumeStatus.mapFrom(await _engine.getJson(h, 'music_volume'));
    } on EngineException {
      return const {};
    }
  }

  /// Engine layouts by `text` JSON: only edited texts are measured again.
  final _layouts = <String, TextLayoutInfo?>{};

  /// Lays out the text clips of [doc] that are not cached yet (long-title
  /// flag, replaced fonts).
  Future<void> _measureTexts(JsonMap doc) async {
    final used = <String>{};
    for (final t in (doc['tracks'] as List? ?? const []).cast<Map>()) {
      for (final c in (t['items'] as List? ?? const []).cast<Map>()) {
        final text = c['text'];
        if (c['type'] != 'text' || text is! Map) continue;
        final key = jsonEncode(text);
        used.add(key);
        if (_layouts.containsKey(key)) continue;
        try {
          _layouts[key] = await _engine.measureText(text.cast());
        } on EngineException {
          _layouts[key] = null; // drawn without flags
        }
      }
    }
    if (_layouts.length > used.length + 200) {
      _layouts.removeWhere((k, _) => !used.contains(k));
    }
  }

  EditorState _fromDoc(EditorState s, JsonMap doc, JsonMap history) {
    final timeline = TimelineModel.fromProjectJson(
      doc,
      layoutOf: (text) => _layouts[jsonEncode(text)],
    );
    final canvas = (doc['settings'] as Map?)?['canvas'];
    final ids = <String>{
      for (final t in timeline.tracks)
        for (final c in t.clips) c.id,
    };
    final subclips = Subclip.listFrom(doc);
    final range = s.range;
    final end = timeline.durationFl;
    return s.copyWith(
      name: doc['name'] as String,
      subclips: subclips,
      highlight: HighlightOptions.fromJson(doc),
      creatorId: () => doc['creatorId'] as String?,
      subclipId: () =>
          subclips.any((c) => c.id == s.subclipId) ? s.subclipId : null,
      range: () => range == null || range.$1 >= end
          ? null
          : (range.$1, math.min(range.$2, end)),
      aspect: ProjectAspect.tryParse(
        (doc['settings'] as Map?)?['aspect'] as String?,
      ),
      timeline: timeline,
      background:
          CanvasBackground.fromJson((doc['settings'] as Map?)?['background']) ??
          CanvasBackground.black,
      media: MediaItem.listFromProjectJson(doc),
      canvasSize: canvas is List && canvas.length == 2
          ? Size((canvas[0] as num).toDouble(), (canvas[1] as num).toDouble())
          : null,
      selection: s.selection.where(ids.contains).toSet(),
      canUndo: history['canUndo'] as bool? ?? false,
      canRedo: history['canRedo'] as bool? ?? false,
    );
  }

  Future<void>? _pendingReload;
  int _reloadSeq = 0;
  int _reloadApplied = 0;

  /// Coalesces bursts of PROJECT_CHANGED events into one re-read.
  Future<void> _reload() => _pendingReload ??= Future(() async {
    _pendingReload = null;
    await _doReload();
  });

  Future<void> _doReload() async {
    if (!ref.mounted) return;
    final s = state.value;
    if (s == null) return;
    final seq = ++_reloadSeq;
    try {
      final doc = await _engine.getJson(s.handle, 'project');
      final history = await _engine.getHistory(s.handle);
      final rev = await _engine.getRevision(s.handle);
      await _addStatus(s.handle, doc);
      await _measureTexts(doc);
      final volumes = await _volumeStatus(s.handle, doc);
      final cur = state.value;
      if (cur == null || !ref.mounted) return;
      // Measuring new text can let a later, newer read finish first.
      if (seq < _reloadApplied) return;
      _reloadApplied = seq;
      state = AsyncData(
        _fromDoc(
          cur,
          doc,
          history,
        ).copyWith(revision: rev, volumeStatus: volumes),
      );
    } on EngineException {
      // Project closed underneath (disposing); ignore.
    }
  }

  EditorState get _s => state.requireValue;

  /// Engine and handle for collaborators (media import).
  EngineApi get engine => _engine;
  ProjectHandle get handle => _s.handle;

  /// Reports an error to the UI (snackbar) without running a command.
  void reportError(EngineException e) {
    if (!_errors.isClosed) _errors.add(e);
  }

  /// Re-reads the project after commands sent by collaborators.
  Future<void> refresh() => _reload();

  /// Runs one edit command; reports failures on [errors] and returns null.
  /// [codes] replaces error codes that need another text here. [quiet] = the
  /// user was already told that the media is partial.
  Future<JsonMap?> execute(
    JsonMap command, {
    Map<String, String> codes = const {},
    bool quiet = false,
  }) async {
    try {
      return await tryExecute(command, quiet: quiet);
    } on EngineException catch (e) {
      final code = codes[(e.message ?? '').split(':').first.trim()];
      reportError(code == null ? e : EngineException(e.error, code));
      return null;
    }
  }

  /// Like [execute], but failures are the caller's to handle.
  Future<JsonMap> tryExecute(JsonMap command, {bool quiet = false}) async {
    if (_textBusy) await settleText();
    final begin = _gestureBegin;
    if (begin != null) await begin;
    final r = await _engine.execute(_s.handle, command);
    await _reload();
    _reportGone(r);
    if (!quiet && heldToPartial([r]) && !_heldInGesture) {
      _heldInGesture = _inGesture;
      reportPartialMedia();
    }
    return r;
  }

  void _reportGone(JsonMap r) {
    final gone = (r['removedSubclips'] as List?)?.length ?? 0;
    if (gone > 0 && !_subclipsGone.isClosed) _subclipsGone.add(gone);
  }

  Future<void> undo() => _history(_engine.undo);
  Future<void> redo() => _history(_engine.redo);

  Future<void> _history(Future<void> Function(ProjectHandle) f) async {
    if (_textBusy) await settleText();
    try {
      await f(_s.handle);
      await _reload();
    } on EngineException catch (e) {
      if (e.error != AcError.invalidState && !_errors.isClosed) {
        _errors.add(e);
      }
    }
  }

  // ------------------------------------------------------------ selection

  void select(Set<String> ids) {
    if (ids.length != _s.selection.length || !ids.containsAll(_s.selection)) {
      // Leaving a text clip ends its edit: typing is kept, a font only
      // being tried is not.
      if (_textBusy) unawaited(settleText());
      ref.read(inspectorUiProvider(projectFolder).notifier)
        ..closeFontPicker()
        ..setFadeDrag(false);
    }
    state = AsyncData(
      _s.copyWith(
        selection: Set.unmodifiable(ids),
        range: ids.isEmpty ? null : () => null,
        subclipId: ids.isEmpty ? null : () => null,
      ),
    );
  }

  void toggleSelection(String id) {
    final next = {..._s.selection};
    if (!next.remove(id)) next.add(id);
    select(next);
  }

  void clearSelection() {
    select(const {});
    selectSubclip(null);
    setRange(null);
  }

  // ------------------------------------------------------------ child clips

  /// Nearest frame of the project.
  int snapToFrame(int fl) {
    final fps = _s.timeline.fps;
    final frame = Flicks.perSecond * fps.den / fps.num;
    return ((fl / frame).round() * frame).round();
  }

  /// Marks a range on the strip; an empty one clears it.
  void setRange((int, int)? r) {
    (int, int)? next;
    if (r != null) {
      final end = _s.timeline.durationFl;
      final a = snapToFrame(math.min(r.$1, r.$2)).clamp(0, end);
      final b = snapToFrame(math.max(r.$1, r.$2)).clamp(0, end);
      if (b > a) next = (a, b);
    }
    if (next == _s.range) return;
    if (next != null && _s.selection.isNotEmpty) select(const {});
    state = AsyncData(
      _s.copyWith(
        range: () => next,
        subclipId: next == null ? null : () => null,
      ),
    );
  }

  /// `I` / `O`: one edge of the range at the playhead.
  void markIn() {
    final end = _s.range?.$2 ?? _s.timeline.durationFl;
    final at = _s.playheadFl;
    setRange((at, end > at ? end : _s.timeline.durationFl));
  }

  void markOut() {
    final start = _s.range?.$1 ?? 0;
    final at = _s.playheadFl;
    setRange((start < at ? start : 0, at));
  }

  void selectSubclip(String? id, {bool seek = false}) {
    if (id != null && _s.selection.isNotEmpty) select(const {});
    if (id != _s.subclipId) {
      state = AsyncData(
        _s.copyWith(subclipId: () => id, range: id == null ? null : () => null),
      );
    }
    final s = _s.subclip;
    if (seek && s != null) setPlayhead(s.startFl);
  }

  /// Marks a child clip on [range] and selects it.
  Future<String?> createSubclip((int, int) range) async {
    final r = await execute({
      'cmd': 'subclip.add',
      'startFl': range.$1,
      'endFl': range.$2,
    });
    final id = r?['subclipId'] as String?;
    if (id != null && ref.mounted) selectSubclip(id);
    return id;
  }

  Future<void> resizeSubclip(String id, int startFl, int endFl) => execute({
    'cmd': 'subclip.update',
    'subclipId': id,
    'startFl': startFl,
    'endFl': endFl,
  });

  /// Blank = the title follows the text on the picture again.
  Future<void> renameSubclip(String id, String title) => execute({
    'cmd': 'subclip.update',
    'subclipId': id,
    'title': title.trim().isEmpty ? null : title.trim(),
  });

  /// Removes the mark only: the timeline stays as it is.
  Future<void> removeSubclip(String id) => execute({
    'cmd': 'subclip.remove',
    'subclipIds': [id],
  });

  /// Cuts the talkshow in two parts at the playhead (F-063 14). [liveDate]
  /// goes into the file names when the project has no day yet.
  Future<void> splitPart({String? liveDate}) async {
    final r = await execute({
      'cmd': 'subclip.split_part',
      'atFl': _s.playheadFl,
      'liveDate': ?liveDate,
    });
    final id = r?['subclipId'] as String?;
    if (id != null && ref.mounted) selectSubclip(id);
  }

  Future<void> renumberSubclips() => execute({'cmd': 'subclip.renumber'});

  Future<bool> setHighlightOptions({
    int? startNumber,
    String? Function()? nameTemplate,
    String? Function()? liveDate,
  }) async =>
      await execute({
        'cmd': 'subclip.set_options',
        'startNumber': ?startNumber,
        if (nameTemplate != null) 'nameTemplate': nameTemplate(),
        if (liveDate != null) 'liveDate': liveDate(),
      }) !=
      null;

  /// "Autocut highlight" (F-074 3-4): mark, picture format and title in one
  /// undo step. Returns the child clip.
  Future<String?> autocut({
    String? subclipId,
    (int, int)? range,
    String? title,
    bool keepText = true,
  }) async {
    final r = await execute({
      'cmd': 'subclip.autocut',
      if (subclipId != null)
        'subclipId': subclipId
      else ...{
        'startFl': range!.$1,
        'endFl': range.$2,
      },
      if (title != null && title.trim().isNotEmpty) 'content': title,
      'keepText': keepText,
    });
    final id = r?['subclipId'] as String?;
    if (id != null && ref.mounted) selectSubclip(id);
    return id;
  }

  /// Puts [font] on the title of every child clip; returns how many changed.
  Future<int?> applyTitleFont(FontRef font) async {
    final r = await execute({
      'cmd': 'subclip.set_title_font',
      'font': font.toJson(),
    });
    final updated = r?['updated'];
    return updated is int ? updated : null;
  }

  // ------------------------------------------------------------ playhead

  void setPlayhead(int fl) {
    final v = fl < 0 ? 0 : fl;
    if (v == _s.playheadFl) return;
    state = AsyncData(_s.copyWith(playheadFl: v));
  }

  /// Moves the playhead by [frames] on the project frame grid (F-007 step,
  /// same rule as `ac_preview_step`: round down to the grid, then ±n). Clamped
  /// to [0, last frame]. The preview follows through the playhead seek.
  void stepFrames(int frames) {
    final fps = _s.timeline.fps;
    final flPerFrame = Flicks.perSecond * fps.den / fps.num;
    final cur = (_s.playheadFl / flPerFrame + 1e-6).floor();
    final lastFrame = math.max(
      0,
      (_s.timeline.durationFl / flPerFrame - 1e-6).ceil() - 1,
    );
    final next = (cur + frames).clamp(0, lastFrame);
    setPlayhead((next * flPerFrame).round());
  }

  /// Persists playhead/zoom (not part of undo, F-006).
  Future<void> saveUiState({double? zoom}) async {
    if (zoom != null) state = AsyncData(_s.copyWith(zoom: zoom));
    try {
      await _engine.execute(_s.handle, {
        'cmd': 'project.set_ui_state',
        'playheadFl': _s.playheadFl,
        'zoom': _s.zoom,
      });
    } on EngineException {
      // Non-critical.
    }
  }

  // ------------------------------------------------------------ gestures

  bool _inGesture = false;

  /// Told once in this gesture that the media is partial.
  bool _heldInGesture = false;

  /// Drags drawn by the UI that send their command only on release.
  int _drags = 0;

  void holdForDrag() => _drags++;
  void releaseDrag() => _drags--;

  /// The user is in the middle of an edit (dragging, sliding, typing, trying
  /// a font): commands from the AI control channel wait (F-075 AC 31).
  bool get userBusy => _inGesture || _drags > 0 || _textBusy;

  /// Pending `beginTransaction` of a gesture; commands wait for it so the
  /// first live value lands inside the transaction.
  Future<void>? _gestureBegin;

  /// Starts a continuous edit (slider, drag on preview): every command until
  /// [endGesture] coalesces into one undo step (F-006 5).
  Future<void> beginGesture(String label) {
    if (_inGesture) return _gestureBegin ?? Future.value();
    _inGesture = true;
    _heldInGesture = false;
    return _gestureBegin = () async {
      if (_textBusy) await settleText();
      try {
        await _engine.beginTransaction(_s.handle, label, coalesce: true);
      } on EngineException catch (e) {
        _inGesture = false;
        reportError(e);
      }
    }();
  }

  Future<void> endGesture() async {
    await _gestureBegin;
    _gestureBegin = null;
    if (!_inGesture) return;
    _inGesture = _heldInGesture = false;
    try {
      await _engine.commitTransaction(_s.handle);
    } on EngineException catch (e) {
      reportError(e);
    }
    await _reload();
  }

  /// Interrupted gesture: back to the state before it began (F-005).
  Future<void> cancelGesture() async {
    await _gestureBegin;
    _gestureBegin = null;
    if (!_inGesture) return;
    _inGesture = _heldInGesture = false;
    try {
      await _engine.rollbackTransaction(_s.handle);
    } on EngineException catch (e) {
      reportError(e);
    }
    await _reload();
  }

  /// Runs [body] as one undo step; null = failed (reported) and undone.
  Future<T?> transaction<T>(
    String label,
    Future<T> Function(Future<JsonMap> Function(JsonMap command) run) body,
  ) async {
    if (_textBusy) await settleText();
    final h = _s.handle;
    try {
      await _engine.beginTransaction(h, label);
      var held = false;
      final result = await body((c) async {
        final r = await _engine.execute(h, c);
        held |= heldToPartial([r]);
        return r;
      });
      await _engine.commitTransaction(h);
      if (held) reportPartialMedia();
      return result;
    } on EngineException catch (e) {
      try {
        await _engine.rollbackTransaction(h);
      } on EngineException {
        // No open transaction.
      }
      reportError(e);
      return null;
    } finally {
      await _reload();
    }
  }

  /// Runs [commands] as one undo step.
  Future<bool> batch(String label, List<JsonMap> commands) async =>
      await batchResults(label, commands) != null;

  /// The same, returning what each command answered; null = failed.
  Future<List<JsonMap>?> batchResults(
    String label,
    List<JsonMap> commands,
  ) async {
    if (_textBusy) await settleText();
    final h = _s.handle;
    try {
      await _engine.beginTransaction(h, label);
      final results = <JsonMap>[];
      for (final c in commands) {
        results.add(await _engine.execute(h, c));
        _reportGone(results.last);
      }
      await _engine.commitTransaction(h);
      if (heldToPartial(results)) reportPartialMedia();
      return results;
    } on EngineException catch (e) {
      try {
        await _engine.rollbackTransaction(h);
      } on EngineException {
        // No open transaction.
      }
      reportError(e);
      return null;
    } finally {
      await _reload();
    }
  }

  // ------------------------------------------------------------ text (F-015)

  /// Typing pause that closes one undo step.
  static const typingPause = Duration(seconds: 1);

  _TextSession? _session;
  Timer? _typingTimer;

  /// Text edits run one after another, so a value never lands outside its
  /// transaction.
  Future<void> _textQueue = Future.value();
  int _textOps = 0;
  int _trialSeq = 0;

  bool get _textBusy => _session != null || _textOps > 0;

  /// Content of [clipId] is being typed (its field is ahead of the model).
  bool isTyping(String clipId) =>
      _textOps > 0 || (_session?.clipId == clipId && !_session!.trial);

  Future<T?> _enqueueText<T>(Future<T?> Function() op) {
    _textOps++;
    final r = _textQueue.then((_) async {
      try {
        return ref.mounted ? await op() : null;
      } on EngineException catch (e) {
        reportError(e);
        return null;
      } finally {
        _textOps--;
      }
    });
    _textQueue = r;
    return r;
  }

  Future<void> _openSession(String clipId, {required bool trial}) async {
    final s = _session;
    if (s != null) {
      if (s.clipId == clipId && s.trial == trial) return;
      await _closeSession(keep: !s.trial);
    }
    if (_inGesture) await endGesture();
    await _engine.beginTransaction(
      _s.handle,
      trial ? 'Change font' : 'Edit text',
      coalesce: true,
    );
    _session = _TextSession(clipId, trial: trial);
  }

  Future<void> _closeSession({required bool keep}) async {
    _typingTimer?.cancel();
    if (_session == null) return;
    _session = null;
    if (keep) {
      await _engine.commitTransaction(_s.handle);
    } else {
      await _engine.rollbackTransaction(_s.handle);
    }
    await _reload();
  }

  Future<JsonMap?> _updateText(String clipId, JsonMap fields) async {
    final r = await _engine.execute(_s.handle, {
      'cmd': 'text.update',
      'clipId': clipId,
      ...fields,
    });
    await _reload();
    return r;
  }

  /// Ends the open text edit: typing becomes one undo step, a font trial is
  /// rolled back. Called before any other edit.
  Future<void> settleText() async {
    _typingTimer?.cancel();
    await _enqueueText(() async {
      final s = _session;
      if (s != null) await _closeSession(keep: !s.trial);
    });
  }

  /// Adds a highlight title at the playhead (F-074) and selects it.
  Future<String?> addTitle(String content) async {
    final r = await execute({
      'cmd': 'text.add',
      'preset': TextPresets.highlightTitle,
      'content': content,
      'atFl': _s.playheadFl,
    });
    final id = r?['clipId'] as String?;
    if (id != null && ref.mounted) select({id});
    return id;
  }

  /// Live content while typing. Keystrokes until a [typingPause] or
  /// [settleText] are one undo step. Blank text is never sent: it would
  /// leave an invisible clip.
  Future<void> typeText(String clipId, String content) async {
    _typingTimer?.cancel();
    if (content.trim().isEmpty) return;
    await _enqueueText(() async {
      if (_s.timeline.clipById(clipId) == null) return; // deleted meanwhile
      await _openSession(clipId, trial: false);
      await _updateText(clipId, {'content': content});
    });
    if (!ref.mounted) return;
    _typingTimer?.cancel();
    _typingTimer = Timer(typingPause, settleText);
  }

  /// Keeps the typing step open while the field is blank.
  void holdTyping() => _typingTimer?.cancel();

  /// Shows [font] on the clip without keeping it (F-015: hover, arrows).
  Future<void> tryFont(String clipId, FontRef font) async {
    final seq = ++_trialSeq;
    await _enqueueText(() async {
      if (seq != _trialSeq) return; // a newer one is waiting
      await _openSession(clipId, trial: true);
      await _updateText(clipId, {'font': font.toJson()});
    });
  }

  /// Back to the font before the trial (Esc).
  Future<void> cancelFontTrial() async {
    _trialSeq++;
    await _enqueueText(() async {
      if (_session?.trial ?? false) await _closeSession(keep: false);
    });
  }

  /// Keeps [font] as exactly one undo step, whether or not it was tried.
  Future<bool> chooseFont(String clipId, FontRef font) async {
    _trialSeq++;
    final ok = await _enqueueText(() async {
      await _openSession(clipId, trial: true);
      try {
        await _updateText(clipId, {'font': font.toJson()});
      } on EngineException {
        await _closeSession(keep: false);
        rethrow;
      }
      await _closeSession(keep: true);
      return true;
    });
    return ok ?? false;
  }

  /// Selects the first of [clipIds] still in the project and moves the
  /// playhead onto it.
  void revealClips(List<String> clipIds) {
    for (final id in clipIds) {
      final clip = _s.timeline.clipById(id);
      if (clip == null) continue;
      select({id});
      setPlayhead(clip.startFl);
      return;
    }
  }

  void dismissMissingFonts() =>
      state = AsyncData(_s.copyWith(missingFonts: const []));

  // ------------------------------------------------------------ edits

  /// Split at the playhead: the single selected clip, else the main-track
  /// clip under the playhead (F-008 1).
  Future<void> splitAtPlayhead() => execute({
    'cmd': 'clip.split',
    if (_s.selection.length == 1) 'clipId': _s.selection.first,
    'atFl': _s.playheadFl,
  });

  Future<void> duplicateSelection() async {
    if (_s.selection.length != 1) return;
    await execute({'cmd': 'clip.duplicate', 'clipId': _s.selection.first});
  }

  Future<void> setVolume(List<String> clipIds, double volume) => execute({
    'cmd': 'clip.set_volume',
    'clipIds': clipIds,
    'volume': volume.clamp(0.0, 4.0),
  });

  Future<void> setMuted(List<String> clipIds, bool muted) =>
      execute({'cmd': 'clip.set_muted', 'clipIds': clipIds, 'muted': muted});

  Future<void> setRole(List<String> clipIds, AudioRole role) =>
      execute({'cmd': 'clip.set_role', 'clipIds': clipIds, 'role': role.name});

  // --------------------------------------------------------- speed (F-009)

  /// Fastest speed all of [clipIds] can take without getting too short.
  double fastestSpeed(List<String> clipIds) => [
    for (final id in clipIds)
      if (_s.timeline.clipById(id) case final c? when c.hasSpeed)
        ClipSpeed.fastest(c.srcLengthFl),
  ].fold(ClipSpeed.max, math.min);

  /// Sets the speed of the video and audio clips of [clipIds]. Returns the
  /// clip that had to move to another track, if one did.
  Future<({bool ok, String? movedId})> setSpeed(
    List<String> clipIds,
    double speed,
  ) {
    final (num, den) = ClipSpeed.fraction(speed);
    return _keepingTracks(clipIds, {
      'cmd': 'clip.set_speed',
      'clipIds': clipIds,
      'num': num,
      'den': den,
    });
  }

  /// Speed that makes [clipId] last [durationFl].
  Future<({bool ok, String? movedId})> fitDuration(
    String clipId,
    int durationFl,
  ) => _keepingTracks(
    [clipId],
    {'cmd': 'clip.fit_duration', 'clipId': clipId, 'durationFl': durationFl},
  );

  Future<({bool ok, String? movedId})> _keepingTracks(
    List<String> clipIds,
    JsonMap command,
  ) async {
    final tracks = {
      for (final id in clipIds) id: _s.timeline.clipById(id)?.trackId,
    };
    final ok = await execute(command) != null && ref.mounted;
    return (
      ok: ok,
      movedId: ok
          ? clipIds
                .where((id) => _s.timeline.clipById(id)?.trackId != tracks[id])
                .firstOrNull
          : null,
    );
  }

  /// Keeps every speed; clips with different ones are still one undo step.
  Future<void> setKeepPitch(List<String> clipIds, bool keep) async {
    final bySpeed = <(int, int), List<String>>{};
    for (final id in clipIds) {
      final c = _s.timeline.clipById(id);
      if (c == null || !c.hasSpeed) continue;
      (bySpeed[(c.speedNum, c.speedDen)] ??= []).add(id);
    }
    await _oneStep('Keep pitch', [
      for (final MapEntry(key: (n, d), value: ids) in bySpeed.entries)
        {
          'cmd': 'clip.set_speed',
          'clipIds': ids,
          'num': n,
          'den': d,
          'keepPitch': keep,
        },
    ]);
  }

  /// One undo step; inside a gesture the commands join its step.
  Future<bool> _oneStep(String label, List<JsonMap> commands) async {
    if (commands.isEmpty) return false;
    if (commands.length > 1 && !_inGesture) return batch(label, commands);
    for (final c in commands) {
      if (await execute(c) == null) return false;
    }
    return true;
  }

  // --------------------------------------------------------- fades (F-021)

  static final int maxFadeFl = Flicks.fromSeconds(10);

  /// Longest fade next to another one of [otherFl].
  static int maxFadeOf(TimelineClip c, int otherFl) =>
      (c.durationFl - otherFl).clamp(0, maxFadeFl);

  /// Sets one fade on the clips with sound, held to the room each clip has.
  /// Returns the shortest value used if it is not the one asked for.
  Future<({int count, int skipped, int? limitedFl})> setFade(
    List<String> clipIds, {
    int? inFl,
    int? outFl,
  }) async {
    final atStart = inFl != null;
    final want = inFl ?? outFl ?? 0;
    final byValue = <int, List<String>>{};
    for (final id in clipIds) {
      final c = _s.timeline.clipById(id);
      if (c == null || !c.hasAudio) continue;
      final room = maxFadeOf(c, atStart ? c.fadeOutFl : c.fadeInFl);
      (byValue[want.clamp(0, room)] ??= []).add(id);
    }
    final ok = await _oneStep('Fade', [
      for (final MapEntry(key: v, value: ids) in byValue.entries)
        {'cmd': 'clip.set_fade', 'clipIds': ids, atStart ? 'inFl' : 'outFl': v},
    ]);
    final count = byValue.values.fold<int>(0, (n, ids) => n + ids.length);
    final low = byValue.keys.fold(want, math.min);
    return (
      count: ok ? count : 0,
      skipped: clipIds.length - count,
      limitedFl: ok && low < want ? low : null,
    );
  }

  // --------------------------------------------------------- motion (F-016)

  /// Puts [kind] (null = none) on one side of the text clips among [ids]; the
  /// time they have for the same kind stays.
  Future<MotionResult?> setMotion(
    List<String> ids, {
    required bool out,
    required MotionKind? kind,
    MotionDir? dir,
  }) => _motion([
    {
      'cmd': 'text.set_motion',
      'clipIds': ids,
      out ? 'out' : 'in': kind == null
          ? null
          : {
              'kind': kind.name,
              if (kind == MotionKind.slide) 'dir': (dir ?? MotionDir.up).name,
            },
    },
  ]);

  /// Changes the direction or the time of the motion each of [ids] has on
  /// that side; clips without one stay without.
  Future<MotionResult?> tuneMotion(
    List<String> ids, {
    required bool out,
    MotionDir? dir,
    double? seconds,
  }) {
    final same = <(MotionKind, MotionDir), List<String>>{};
    for (final id in ids) {
      final c = _s.timeline.clipById(id);
      final m = out ? c?.motionOut : c?.motionIn;
      if (m == null || m.kind == MotionKind.unknown) continue;
      if (dir != null && m.kind != MotionKind.slide) continue;
      (same[(m.kind, dir ?? m.dir)] ??= []).add(id);
    }
    return _motion([
      for (final MapEntry(key: (kind, to), value: ids) in same.entries)
        {
          'cmd': 'text.set_motion',
          'clipIds': ids,
          out ? 'out' : 'in': {
            'kind': kind.name,
            if (kind == MotionKind.slide) 'dir': to.name,
            if (seconds != null)
              'durationFl': Flicks.fromSeconds(
                (seconds / TextMotion.stepSeconds).round() *
                    TextMotion.stepSeconds,
              ),
          },
        },
    ]);
  }

  Future<MotionResult?> applyMotionToTrack(String fromClipId) => _motion([
    {'cmd': 'text.apply_motion_to_track', 'fromClipId': fromClipId},
  ]);

  Future<MotionResult?> _motion(List<JsonMap> commands) async {
    if (commands.isEmpty) return null;
    final results = commands.length > 1 && !_inGesture
        ? await batchResults('Text motion', commands)
        : [for (final c in commands) ?await execute(c)];
    if (results == null || results.isEmpty) return null;
    var count = 0;
    final limited = <String, int>{};
    for (final r in results) {
      count += r['count'] as int? ?? 0;
      for (final m in (r['limited'] as List? ?? const []).cast<Map>()) {
        limited['${m['clipId']}'] = m['durationFl'] as int;
      }
    }
    return (count: count, limited: limited);
  }

  // --------------------------------------------------------- layers (F-031)

  Future<void> setOpacity(List<String> ids, double opacity) =>
      execute({'cmd': 'clip.set_opacity', 'clipIds': ids, 'opacity': opacity});

  Future<void> setFrame(
    List<String> ids, {
    double? radius,
    double? border,
    String? borderColor,
  }) => execute({
    'cmd': 'clip.set_frame',
    'clipIds': ids,
    'radius': ?radius,
    'border': ?border,
    'borderColor': ?borderColor,
  });

  Future<void> setScale(List<String> ids, double scale) => execute({
    'cmd': 'clip.set_transform',
    'clipIds': ids,
    'scale': scale.clamp(ClipTransform.minScale, ClipTransform.maxScale),
  });

  /// Adds a picture or a video as a layer and shows its settings.
  Future<String?> addOverlay(
    String mediaId, {
    int? atFl,
    String? trackId,
  }) async {
    final r = await execute(
      {
        'cmd': 'overlay.add',
        'mediaId': mediaId,
        'atFl': atFl ?? _s.playheadFl,
        'trackId': ?trackId,
      },
      codes: const {'track_limit': 'layer_limit'},
    );
    final id = r?['clipId'] as String?;
    if (id != null && ref.mounted) showOverlay(id);
    return id;
  }

  /// Selects a layer just made and opens its Picture tab.
  void showOverlay(String clipId) {
    final kind = _s.timeline.clipById(clipId)?.kind;
    if (kind == null) return;
    select({clipId});
    ref.read(inspectorUiProvider(projectFolder).notifier)
      ..closeBackground()
      ..open(kind, InspectorTab.picture);
  }

  Future<void> placeOverlay(List<String> ids, Anchor anchor) =>
      execute({'cmd': 'overlay.place', 'clipIds': ids, 'anchor': anchor.name});

  /// [to]: `up`, `down`, `top` or `bottom`.
  Future<void> reorderOverlay(String clipId, String to) => execute(
    {'cmd': 'overlay.reorder', 'clipId': clipId, 'to': to},
    codes: const {'track_limit': 'layer_limit'},
  );

  /// `Mod+]` / `Mod+[`: nothing happens unless one layer is selected.
  Future<void> reorderSelection(String to) async {
    if (_s.selection.length != 1) return;
    final c = _s.timeline.clipById(_s.selection.first);
    if (c != null && _s.timeline.isOverlay(c)) await reorderOverlay(c.id, to);
  }

  Future<void> coverVideo(String clipId) => execute(
    {'cmd': 'overlay.cover', 'clipId': clipId},
    codes: const {'track_limit': 'layer_limit'},
  );

  /// Moves a clip of the main track up to the layers. No command makes an
  /// empty track: a stand-in far behind the video makes it, and goes again.
  Future<bool> liftToOverlay(String clipId, int atFl) async {
    final clip = _s.timeline.clipById(clipId);
    if (clip == null) return false;
    final far = _s.timeline.durationFl + clip.durationFl + Flicks.perSecond;
    return await transaction('Move to a layer', (run) async {
          final made = await run({
            'cmd': 'overlay.add',
            'mediaId': clip.mediaId,
            'atFl': snapToFrame(far),
          });
          await run({
            'cmd': 'clip.move',
            'clipId': clipId,
            'toTrackId': made['trackId'],
            'atFl': atFl,
          });
          await run({
            'cmd': 'clip.delete',
            'clipIds': [made['clipId']],
          });
          return true;
        }) ??
        false;
  }

  // ---------------------------------------------------- background (F-004)

  /// [clipIds] null = background of the project. [background] null = back to
  /// the project's.
  Future<bool> setBackground(
    CanvasBackground? background, {
    List<String>? clipIds,
  }) async =>
      await execute({
        'cmd': 'background.set',
        'clipIds': ?clipIds,
        'background': background?.toJson(),
      }) !=
      null;

  /// Clips of the main track with a background of their own.
  List<String> get ownBackgrounds => [
    for (final c in _s.timeline.trackById('t_main')?.clips ?? <TimelineClip>[])
      if (c.background != null) c.id,
  ];

  /// Project background, and no clip has its own any more: one undo step.
  Future<bool> setBackgroundEverywhere(CanvasBackground background) {
    // Also clips resting on another track: theirs would come back there.
    final own = [
      for (final t in _s.timeline.tracks)
        for (final c in t.clips)
          if (c.background != null) c.id,
    ];
    return batch('Background', [
      {'cmd': 'background.set', 'background': background.toJson()},
      if (own.isNotEmpty)
        {'cmd': 'background.set', 'clipIds': own, 'background': null},
    ]);
  }

  /// Returns the new audio clip id (F-014 3).
  Future<String?> detachAudio(String clipId) async {
    final r = await execute({'cmd': 'clip.detach_audio', 'clipId': clipId});
    return r?['clipId'] as String?;
  }

  Future<void> setTransform(String clipId, ClipTransform t) => execute({
    'cmd': 'clip.set_transform',
    'clipIds': [clipId],
    ...t.toCommandArgs(),
  });

  Future<void> setFit(String clipId, bool fill) => execute({
    'cmd': 'clip.set_fit',
    'clipIds': [clipId],
    'fit': fill ? 'fill' : 'fit',
  });

  Future<void> setCrop(String clipId, CropRect? rect) => execute({
    'cmd': 'clip.set_crop',
    'clipId': clipId,
    'rect': rect == null || rect.isFull ? null : rect.toJson(),
  });

  Future<void> resetTransform(String clipId) => execute({
    'cmd': 'clip.reset_transform',
    'clipIds': [clipId],
  });

  /// Returns how many clips received the transform (F-013 8).
  Future<int?> applyTransformToTrack(String fromClipId) async {
    final r = await execute({
      'cmd': 'clip.apply_transform_to_track',
      'fromClipId': fromClipId,
    });
    return r == null ? null : ((r['updated'] as List?)?.length ?? 0);
  }

  /// Inserts [mediaId] on the timeline (drag from the media panel, F-002 6).
  /// Without [trackId], audio goes to an audio track and the rest to the
  /// main track.
  Future<String?> insertMedia(
    String mediaId, {
    String? trackId,
    int? atFl,
  }) async {
    final audio = _s.media.any(
      (m) => m.id == mediaId && m.kind == MediaKind.audio,
    );
    final r = await execute({
      'cmd': 'clip.insert',
      'mediaId': mediaId,
      'trackId': ?trackId,
      'atFl': atFl ?? (audio ? _s.playheadFl : insertPointAtPlayhead()),
    });
    final created = (r?['created'] as List?)?.cast<String>();
    return created == null || created.isEmpty ? null : created.first;
  }

  /// Main-track insert point for "add at playhead" (F-002 m2): right after
  /// the clip under the playhead (no split); exactly at a boundary when the
  /// playhead is on one.
  int insertPointAtPlayhead() {
    final main = _s.timeline.trackById('t_main');
    final ph = _s.playheadFl;
    if (main == null || main.clips.isEmpty) return 0;
    final c = main.clipAt(ph);
    if (c == null) return main.clips.last.endFl;
    return c.startFl == ph ? ph : c.endFl;
  }

  Future<void> deleteSelection() async {
    if (_s.selection.isEmpty) return;
    await execute({'cmd': 'clip.delete', 'clipIds': _s.selection.toList()});
  }

  Future<void> moveClip(String clipId, String toTrackId, int atFl) => execute({
    'cmd': 'clip.move',
    'clipId': clipId,
    'toTrackId': toTrackId,
    'atFl': atFl,
  });

  Future<void> moveClips(List<String> clipIds, int deltaFl) => execute({
    'cmd': 'clip.move_many',
    'clipIds': clipIds,
    'deltaFl': deltaFl,
    'trackDelta': 0,
  });

  Future<void> trimClip(
    String clipId,
    String edge,
    int deltaFl, {
    bool quiet = false,
  }) => execute({
    'cmd': 'clip.trim',
    'clipId': clipId,
    'edge': edge,
    'deltaFl': deltaFl,
  }, quiet: quiet);

  /// Fake-engine helper until import (FE-5) exists: adds [count] sample
  /// clips (every 4th is music on an audio track), each [seconds] long or
  /// 3-12 s. Only works with [FakeEngine].
  Future<void> addSampleClips(int count, {int? seconds}) async {
    final engine = _engine;
    if (engine is! FakeEngine) return;
    if (_textBusy) await settleText();
    final handle = _s.handle;
    final tag = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    var atMain = _s.timeline.trackById('t_main')?.clips.lastOrNull?.endFl ?? 0;
    var atAudio = 0;
    for (final t in _s.timeline.tracks) {
      if (t.kind == TrackKind.audio && t.clips.isNotEmpty) {
        atAudio = t.clips.last.endFl;
      }
    }
    try {
      await engine.beginTransaction(handle, 'Add samples');
      for (var i = 0; i < count; i++) {
        final audio = i % 4 == 3;
        final locator = 'sample/$tag/${audio ? 'nhac_$i.mp3' : 'clip_$i.mp4'}';
        final dur = Flicks.fromSeconds(seconds ?? 3 + (i * 7) % 10);
        engine.registerMedia(locator, {'durationFl': dur});
        final r = await engine.execute(handle, {
          'cmd': 'media.add',
          'locator': locator,
          'probe': engine.probeSync(locator),
        });
        final mediaId = (r['created'] as List).single as String;
        await engine.execute(handle, {
          'cmd': 'clip.insert',
          'mediaId': mediaId,
          'atFl': audio ? atAudio : atMain,
        });
        if (audio) {
          atAudio += dur;
        } else {
          atMain += dur;
        }
      }
      await engine.commitTransaction(handle);
    } on EngineException catch (e) {
      try {
        await engine.rollbackTransaction(handle);
      } on EngineException {
        // No open transaction.
      }
      if (!_errors.isClosed) _errors.add(e);
    }
    await _reload();
  }
}

final editorControllerProvider = AsyncNotifierProvider.autoDispose
    .family<EditorController, EditorState, String>(EditorController.new);

/// Projects open in this app, for the AI control channel (F-075).
class OpenEditors extends ChangeNotifier {
  final List<EditorController> _list = [];

  /// The project on screen, or null.
  EditorController? get current => _list.lastOrNull;

  void add(EditorController c) {
    _list.add(c);
    notifyListeners();
  }

  void remove(EditorController c) {
    if (_list.remove(c)) notifyListeners();
  }
}

final openEditorsProvider = Provider<OpenEditors>((ref) => OpenEditors());

/// Clips an AI assistant just changed, drawn highlighted for a moment
/// (F-075 AC 12).
class AiTouchedClips extends Notifier<Set<String>> {
  AiTouchedClips(this.projectFolder);

  static const shown = Duration(milliseconds: 1800);

  final String projectFolder;
  Timer? _timer;

  @override
  Set<String> build() {
    ref.onDispose(() => _timer?.cancel());
    return const {};
  }

  void show(Iterable<String> ids) {
    if (ids.isEmpty) return;
    _timer?.cancel();
    state = {...state, ...ids};
    _timer = Timer(shown, () => state = const {});
  }
}

final aiTouchedProvider = NotifierProvider.autoDispose
    .family<AiTouchedClips, Set<String>, String>(AiTouchedClips.new);

/// Open transaction of a text clip: typing, or a font being tried.
class _TextSession {
  const _TextSession(this.clipId, {required this.trial});

  final String clipId;
  final bool trial;
}

/// Commits a transaction left open (gesture, import, batch), or drops it with
/// [rollback], and closes the project. Errors are swallowed: this runs while
/// the editor is disposed.
Future<void> closeProjectCommitting(
  EngineApi engine,
  ProjectHandle handle, {
  bool rollback = false,
}) async {
  try {
    await (rollback
        ? engine.rollbackTransaction(handle)
        : engine.commitTransaction(handle));
  } on EngineException {
    // No transaction open (the usual case).
  }
  try {
    await engine.closeProject(handle);
  } on EngineException {
    // Already closed, or the save failed (reported by PROJECT_SAVE_FAILED).
  }
}
