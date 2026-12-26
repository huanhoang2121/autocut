// Runs the tools of the AI control channel on the project that is open in
// the app, through the same engine calls as the user interface (ADR-012).

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:autocut_control/autocut_control.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/router/app_router.dart';
import '../../captions/application/captions_controller.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/playback_controller.dart';
import '../../editor/domain/subclip.dart';
import '../../export/application/export_controller.dart';
import '../../music/application/music_library.dart';
import '../../music_volume/application/auto_volume.dart';
import '../../music_volume/domain/volume_points.dart';
import '../../profanity/application/profanity_controller.dart';
import '../../projects/application/projects_controller.dart';
import 'ai_queue.dart';
import 'ai_state.dart';
import 'project_view.dart';

/// Asks the user; completes when allowed, throws `denied` otherwise.
typedef AskUser = Future<void> Function(
  AiConfirm Function(int id, String client) question,
);

/// Who is calling and how to reach the user for this call.
class AiCaller {
  const AiCaller({required this.key, required this.name, required this.ask});

  /// Identity of the connection.
  final Object key;

  /// Shown to the user and written into undo labels.
  final String name;
  final AskUser ask;

  String get undoPrefix => 'AI ($name): ';
}

/// Extra facts about a call, for the log.
class AiCallNote {
  String? undoLabel;
  int? revision;
}

/// Commands that put a song of the media pool on the timeline.
const _addsSong = {'music.add', 'music.replace', 'regions.set_music'};

class AiTools {
  AiTools({
    required this.ref,
    required this.queue,
    required this.dirs,
    required this.appVersion,
    required this.exports,
    required this.setExports,
  });

  final Ref ref;
  final AiEditQueue queue;
  final ControlDirs dirs;
  final String appVersion;
  final List<AiExport> Function() exports;
  final void Function(List<AiExport> next) setExports;

  /// Clips deleted without another question, etc. (this session).
  final Set<AiConfirmKind> allowed = {};

  /// Client and revisions of recent AI edits: tells who made a change.
  final List<(int from, int to, String client)> _ownRevisions = [];

  /// Name of the client that made [revision], or null for the user.
  String? authorOf(int revision) {
    for (final (from, to, client) in _ownRevisions.reversed) {
      if (revision > from && revision <= to) return client;
    }
    return null;
  }

  EditorController get _editor =>
      ref.read(openEditorsProvider).current ??
      (throw const ControlException(
        ControlError.noProjectOpen,
        'no project is open in Autocut',
      ));

  EditorState _stateOf(EditorController c) =>
      ref.read(editorControllerProvider(c.projectFolder)).requireValue;

  Future<Json> run(AiCaller who, String tool, Json args, AiCallNote note) =>
      switch (tool) {
        'app_status' => _status(),
        'project_get_state' => _projectState(args),
        'timeline_query' => _query(args),
        'command_execute' => _edit(who, [args['command']], args, note, false),
        'command_batch' => _edit(
          who,
          args['commands']! as List,
          args,
          note,
          true,
        ),
        'history_undo' => _history(who, note, redo: false),
        'history_redo' => _history(who, note, redo: true),
        'playhead_seek' => _seek(args),
        'playback_play' => _playback(play: true),
        'playback_pause' => _playback(play: false),
        'preview_snapshot' => _snapshot(args),
        'media_import' => _import(who, args, note),
        'project_list' => _projects(),
        'project_create' => _create(args),
        'project_open' => _open(who, args),
        'project_close' => _close(who),
        'captions_generate' => _captions(who, args),
        'captions_status' => _captionsStatus(args),
        'captions_cancel' => _captionsCancel(),
        'profanity_scan' => _scan(who, args),
        'profanity_status' => _scanStatus(),
        'profanity_cancel' => _scanCancel(),
        'export_start' => _export(who, args),
        'export_status' => _exportStatus(args),
        'export_cancel' => _exportCancel(args),
        _ => throw ControlException(
          ControlError.unknownTool,
          'unknown tool "$tool"',
        ),
      };

  // -------------------------------------------------------------- reading

  Future<Json> _status() async {
    final c = ref.read(openEditorsProvider).current;
    Json? project;
    if (c != null) {
      final s = _stateOf(c);
      final doc = await c.engine.getJson(c.handle, 'project');
      project = {
        'projectId': c.projectFolder,
        'name': doc['name'],
        'aspect': (doc['settings'] as Map?)?['aspect'],
        'fps': s.timeline.fps.toJson(),
        'durationSec': flicksToSeconds(timelineDurationFl(doc)),
        'revision': await c.engine.getRevision(c.handle),
        'playheadSec': flicksToSeconds(s.playheadFl),
        'selection': s.selection.toList(),
        'playing': ref
            .read(playbackControllerProvider(c.projectFolder))
            .playing,
        'userBusy': c.userBusy,
      };
    }
    return {
      'ok': true,
      'app': 'Autocut',
      'appVersion': appVersion,
      'autocutProtocol': controlProtocolVersion,
      'project': project,
      'exports': [
        for (final e in exports())
          if (e.running) _exportJson(e),
      ],
    };
  }

  Future<Json> _projectState(Json args) async {
    final c = _editor;
    final doc = await c.engine.getJson(c.handle, 'project');
    final h = await c.engine.getHistory(c.handle);
    return {
      'ok': true,
      'projectId': c.projectFolder,
      'name': doc['name'],
      'revision': await c.engine.getRevision(c.handle),
      'durationSec': flicksToSeconds(timelineDurationFl(doc)),
      ...projectState(doc, full: args['detail'] == 'full'),
      'history': h,
    };
  }

  Future<Json> _query(Json args) async {
    final c = _editor;
    final doc = await c.engine.getJson(c.handle, 'project');
    return {
      'ok': true,
      'revision': await c.engine.getRevision(c.handle),
      ...queryClips(doc, args),
    };
  }

  // -------------------------------------------------------------- editing

  static ControlException _engineError(
    EngineException e, [
    Json details = const {},
  ]) => ControlException(
    e.message ?? e.error.wireName,
    e.detail ?? e.message ?? e.error.wireName,
    details: switch ({...details, 'userPoints': ?e.data?['userPoints']}) {
      final d when d.isEmpty => null,
      final d => d,
    },
  );

  Future<Json> _edit(
    AiCaller who,
    List<Object?> commands,
    Json args,
    AiCallNote note,
    bool batch,
  ) async {
    // Names first, so that a typo never reaches the project.
    final specs = <CommandSpec>[];
    for (final (i, c) in commands.indexed) {
      try {
        specs.add(checkCommandName(c));
      } on ControlException catch (e) {
        throw _at(e, batch ? i : null);
      }
    }
    final app = specs.indexWhere((s) => s.name == 'music.auto_volume');
    if (app >= 0) {
      if (batch) {
        throw _at(
          const ControlException(
            ControlError.badParams,
            'music.auto_volume takes time: run it with command_execute',
            details: {'param': 'cmd'},
          ),
          app,
        );
      }
      return _autoVolume(
        who,
        (commands.single! as Map).cast<String, Object?>(),
        args,
        note,
      );
    }
    final prepared = <Json>[];
    for (final (i, c) in commands.indexed) {
      final cmd = (c! as Map).cast<String, Object?>();
      try {
        prepared.add(
          specs[i].name == 'media.relink' ? await _relinkCommand(cmd) : cmd,
        );
      } on ControlException catch (e) {
        throw _at(e, batch ? i : null);
      }
    }

    // Questions that do not depend on the result.
    final kinds = <AiConfirmKind>{};
    String? value;
    for (final c in prepared) {
      switch (c['cmd']) {
        case 'project.set_aspect':
          kinds.add(AiConfirmKind.setAspect);
          value = '${c['aspect']}';
        case 'project.set_fps':
          kinds.add(AiConfirmKind.setFps);
          if (c['fps'] case {'num': final num n, 'den': final num d}) {
            value = '${(n / d * 100).round() / 100} fps';
          }
        case 'media.relink' when c['force'] == true:
          kinds.add(AiConfirmKind.forceRelink);
      }
    }
    kinds.removeAll(allowed);
    if (kinds.isNotEmpty) {
      await who.ask(
        (id, client) =>
            AiConfirm(id: id, client: client, kinds: kinds, value: value),
      );
    }

    final name = (args['label'] as String?)?.trim();
    final label =
        who.undoPrefix +
        (name == null || name.isEmpty
            ? specs.length == 1
                  ? specs.first.name == 'regions.add' &&
                            prepared.first['purpose'] == 'music'
                        ? 'Tạo vùng nhạc'
                        : specs.first.label
                  : '${specs.length} thao tác'
            : name.length > 80
            ? name.substring(0, 80)
            : name.replaceAll('\n', ' '));

    var mayDelete = allowed.contains(AiConfirmKind.deleteClips);
    while (true) {
      final r = await queue.run(
        who.key,
        commands.length,
        () => _apply(
          who,
          specs,
          prepared,
          label,
          args['expectRevision'] as int?,
          note,
          batch: batch,
          mayDelete: mayDelete,
        ),
      );
      final diff = r.askFirst;
      if (diff == null) return r.result!;
      await who.ask(
        (id, client) => AiConfirm(
          id: id,
          client: client,
          kinds: const {AiConfirmKind.deleteClips},
          clips: diff.removedClips,
          duration: Flicks.toDuration(diff.removedFl),
          percent: (diff.removedShare * 100).round(),
        ),
      );
      mayDelete = true;
    }
  }

  static ControlException _at(ControlException e, int? index) => index == null
      ? e
      : ControlException(
          e.code,
          'command #$index: ${e.message}',
          details: {...?e.details, 'failedIndex': index},
          retryAfterMs: e.retryAfterMs,
        );

  /// Runs the commands in one transaction. Only synchronous engine calls:
  /// nothing of the user can land in between.
  Future<({Json? result, DocumentDiff? askFirst})> _apply(
    AiCaller who,
    List<CommandSpec> specs,
    List<Json> commands,
    String label,
    int? expectRevision,
    AiCallNote note, {
    required bool batch,
    required bool mayDelete,
  }) async {
    final c = _editor;
    final engine = c.engine;
    final h = c.handle;
    final rev0 = await engine.getRevision(h);
    if (expectRevision != null && expectRevision != rev0) {
      throw ControlException(
        ControlError.revisionConflict,
        'the project changed since revision $expectRevision: read it again',
        details: {'revision': rev0},
      );
    }
    final before = await engine.getJson(h, 'project');
    final banned = commands.any((x) => _addsSong.contains(x['cmd']))
        ? await _bannedMedia(before)
        : const <String>{};
    try {
      await engine.beginTransaction(h, label);
    } on EngineException catch (e) {
      throw _engineError(e);
    }
    final results = <Json>[];
    var open = true;
    try {
      for (final (i, spec) in specs.indexed) {
        try {
          final cmd = _resolveRefs(commands[i], results)! as Json;
          if (spec.name != 'media.relink' && !_ownResults.contains(spec)) {
            checkCommand(cmd);
          }
          if (_addsSong.contains(spec.name)) {
            for (final id in [cmd['mediaId'], ...?cmd['mediaIds'] as List?]) {
              if (!banned.contains(id)) continue;
              throw ControlException(
                'music_banned',
                'the user marked this song as banned',
                details: {'mediaId': id},
              );
            }
          }
          final r = await engine.execute(h, jsonToEngine(cmd));
          results.add(
            jsonFromEngine(r)
              ..remove('ok')
              ..remove('revision'),
          );
        } on EngineException catch (e) {
          throw _at(_engineError(e), batch ? i : null);
        } on ControlException catch (e) {
          throw _at(e, batch ? i : null);
        }
      }
      final after = await engine.getJson(h, 'project');
      final diff = DocumentDiff(before, after);
      if (diff.removesMuch && !mayDelete) {
        open = false;
        await engine.rollbackTransaction(h);
        return (result: null, askFirst: diff);
      }
      open = false;
      await engine.commitTransaction(h);
      final rev = await engine.getRevision(h);
      final history = await engine.getHistory(h);
      final changed = results.any((r) => r['changed'] == true);
      final stepped = changed && history['undoLabel'] == label;
      note
        ..undoLabel = stepped ? label : null
        ..revision = rev;
      _claim(rev0, rev, who.name);
      if (changed) {
        final named = <String>{
          for (final cmd in commands) ...[
            if (cmd['clipId'] case final String id) id,
            if (cmd['clipIds'] case final List<Object?> ids)
              ...ids.whereType<String>(),
          ],
        };
        ref.read(aiTouchedProvider(c.projectFolder).notifier).show({
          ...diff.created,
          ...diff.updated,
          ...named,
        });
      }
      return (
        result: {
          'ok': true,
          'revision': rev,
          'changed': changed,
          'undoLabel': stepped ? label : null,
          ..._diffJson(diff),
          if (batch) 'results': results else 'result': results.single,
        },
        askFirst: null,
      );
    } finally {
      if (open) {
        await engine.rollbackTransaction(h);
        _claim(rev0, await engine.getRevision(h), who.name);
      }
      unawaited(c.refresh());
    }
  }

  /// Songs of the media pool marked as banned on this machine.
  Future<Set<String>> _bannedMedia(JsonMap doc) async {
    final library = await ref.read(musicLibraryProvider.future);
    return {
      for (final m in (doc['media'] as List? ?? const []).cast<Map>())
        if (library.isBanned(m['fingerprint'] as String?)) m['id'] as String,
    };
  }

  void _claim(int from, int to, String client) {
    if (to <= from) return;
    _ownRevisions.add((from, to, client));
    if (_ownRevisions.length > 200) _ownRevisions.removeAt(0);
  }

  static Json _diffJson(DocumentDiff d) => {
    'created': d.created,
    'updated': d.updated,
    'removed': d.removed,
    if (d.shifted.isNotEmpty) 'shiftedCount': d.shifted.length,
  };

  /// Replaces `{"$ref":"#2.clipId"}` by a value of an earlier result.
  static Object? _resolveRefs(Object? v, List<Json> results) {
    if (v is List) return [for (final e in v) _resolveRefs(e, results)];
    if (v is! Map) return v;
    final r = v[r'$ref'];
    if (r == null) {
      return <String, Object?>{
        for (final e in v.entries) '${e.key}': _resolveRefs(e.value, results),
      };
    }
    Never bad(String why) => throw ControlException(
      ControlError.badParams,
      'bad \$ref "$r": $why',
      details: {'param': r'$ref'},
    );
    final m = RegExp(r'^#(\d+)\.(.+)$').firstMatch('$r');
    if (v.length != 1 || m == null) bad('use {"\$ref":"#0.clipId"}');
    final index = int.parse(m.group(1)!);
    if (index >= results.length) bad('only earlier commands can be used');
    Object? at = results[index];
    for (final part in m.group(2)!.split('.')) {
      final i = int.tryParse(part);
      if (at is Map && at.containsKey(part)) {
        at = at[part];
      } else if (at is List && i != null && i < at.length) {
        at = at[i];
      } else {
        bad('no "$part" in the result');
      }
    }
    return at;
  }

  Future<Json> _history(AiCaller who, AiCallNote note, {required bool redo}) =>
      queue.run(who.key, 1, () async {
        final c = _editor;
        final engine = c.engine;
        final h = c.handle;
        final history = await engine.getHistory(h);
        final label = history[redo ? 'redoLabel' : 'undoLabel'] as String?;
        if (label == null) {
          throw ControlException(
            redo ? 'nothing_to_redo' : 'nothing_to_undo',
            'the history is empty',
          );
        }
        if (!label.startsWith(who.undoPrefix)) {
          throw ControlException(
            ControlError.undoNotOwned,
            'the last step was not made by you',
            details: {'label': label},
          );
        }
        final before = await engine.getJson(h, 'project');
        final rev0 = await engine.getRevision(h);
        try {
          await (redo ? engine.redo(h) : engine.undo(h));
        } on EngineException catch (e) {
          throw _engineError(e);
        }
        final rev = await engine.getRevision(h);
        _claim(rev0, rev, who.name);
        note
          ..undoLabel = label
          ..revision = rev;
        final diff = DocumentDiff(before, await engine.getJson(h, 'project'));
        ref.read(aiTouchedProvider(c.projectFolder).notifier).show({
          ...diff.created,
          ...diff.updated,
        });
        unawaited(c.refresh());
        return {
          'ok': true,
          'revision': rev,
          'label': label,
          ..._diffJson(diff),
        };
      });

  // -------------------------------------------------------------- playback

  Future<Json> _seek(Json args) async {
    final c = _editor;
    final s = _stateOf(c);
    final fps = s.timeline.fps;
    final frame = Flicks.perSecond * fps.den / fps.num;
    final wanted = secondsToFlicks(args['atSec']! as num)
        .clamp(0, s.timeline.durationFl);
    c.setPlayhead(((wanted / frame + 1e-6).floor() * frame).round());
    return {'ok': true, 'playheadSec': flicksToSeconds(_stateOf(c).playheadFl)};
  }

  Future<Json> _playback({required bool play}) async {
    final c = _editor;
    final provider = playbackControllerProvider(c.projectFolder);
    if (!ref.read(provider).available) {
      throw const ControlException(
        'preview_unavailable',
        'the preview cannot play right now',
      );
    }
    final n = ref.read(provider.notifier);
    play ? n.play() : n.pause();
    return {'ok': true, 'playing': play};
  }

  // -------------------------------------------------------------- snapshot

  Future<void> _snapshots = Future.value();
  int _snapshotSeq = 0;

  /// One request at a time: each one owns a renderer.
  Future<Json> _snapshot(Json args) {
    final r = _snapshots.then((_) => _takeSnapshots(args));
    _snapshots = r.then((_) {}, onError: (Object _) {});
    return r;
  }

  Future<Json> _takeSnapshots(Json args) async {
    final c = _editor;
    final engine = c.engine;
    final h = c.handle;
    final doc = await engine.getJson(h, 'project');
    final canvas = ((doc['settings'] as Map?)?['canvas'] as List?)?.cast<num>();
    final cw = canvas?[0] ?? 1080, ch = canvas?[1] ?? 1920;
    final maxSide = args['maxSide'] as int? ?? 960;
    final scale = math.min(1.0, maxSide / math.max(cw, ch));
    int even(num v) => math.max(2, (v / 2).round() * 2);
    final w = even(cw * scale), ht = even(ch * scale);
    final end = timelineDurationFl(doc);
    final times = [
      if (args['atSec'] case final List<Object?> l)
        for (final t in l) secondsToFlicks(t! as num).clamp(0, end)
      else
        _stateOf(c).playheadFl,
    ];

    final int preview;
    try {
      preview = await engine.createPreview(h, enableAudio: false);
    } on EngineException catch (e) {
      throw _engineError(e);
    }
    final images = <Json>[];
    try {
      final dir = Directory(dirs.snapshots)..createSync(recursive: true);
      for (final (i, t) in times.indexed) {
        final pixels = await _renderAt(engine, h, preview, t, w, ht, i == 0);
        final path = p.join(dir.path, 'snap-$pid-${++_snapshotSeq}.png');
        await File(path).writeAsBytes(await _png(pixels, w, ht));
        images.add({
          'path': path,
          'atSec': flicksToSeconds(t),
          'width': w,
          'height': ht,
        });
      }
    } on EngineException catch (e) {
      throw _engineError(e);
    } finally {
      await engine.destroyPreview(preview);
    }
    return {
      'ok': true,
      'revision': await engine.getRevision(h),
      'images': images,
    };
  }

  static Future<Uint8List> _renderAt(
    EngineApi engine,
    ProjectHandle h,
    int preview,
    int t,
    int w,
    int ht,
    bool first,
  ) async {
    int presented() => engine.previewStats(preview)['framesPresented']! as int;
    while (true) {
      final rev = await engine.getRevision(h);
      final n = presented();
      engine.seekPreview(preview, t);
      // The output comes after the seek: the very first frame is at [t].
      if (first) engine.setPreviewOutputCpu(preview, w, ht);
      final sw = Stopwatch()..start();
      while (presented() <= n) {
        if (sw.elapsed > const Duration(seconds: 10)) {
          throw const EngineException(AcError.gpu, 'snapshot_timeout');
        }
        await Future<void>.delayed(const Duration(milliseconds: 4));
      }
      final pixels = await engine.readPreviewPixels(preview, w, ht);
      // An edit renders by itself: the frame seen may belong to it.
      if (await engine.getRevision(h) == rev) return pixels;
      first = false;
    }
  }

  static Future<Uint8List> _png(Uint8List rgba, int w, int h) async {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      w,
      h,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    final image = await done.future;
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  // -------------------------------------------------------------- media

  /// Local, absolute file path; network shares are refused (they would send
  /// the user's Windows credentials to whoever owns the name).
  static String _localPath(Object? v, {String param = 'path'}) {
    Never bad(String why) => throw ControlException(
      ControlError.badParams,
      '$why: $v',
      details: {'param': param},
    );
    if (v is! String || v.isEmpty) bad('a path is required');
    if (v.startsWith(r'\\') || v.startsWith('//') || v.contains('://')) {
      bad('only files on this computer are allowed');
    }
    if (!p.isAbsolute(v) ||
        (Platform.isWindows && !RegExp(r'^[A-Za-z]:[\\/]').hasMatch(v))) {
      bad('an absolute path is required');
    }
    return p.normalize(v);
  }

  Future<ProbeResult> _probe(EngineApi engine, String path) async {
    if (!File(path).existsSync()) {
      throw ControlException('media_not_found', 'no such file: $path');
    }
    try {
      return await engine.probe(path).result;
    } on EngineException catch (e) {
      throw _engineError(e, {'path': path});
    }
  }

  Future<Json> _relinkCommand(Json cmd) async {
    checkCommand(cmd);
    final path = _localPath(cmd['path']);
    final probe = await _probe(_editor.engine, path);
    return {
      'cmd': 'media.relink',
      'mediaId': cmd['mediaId'],
      'locator': path,
      'probe': probe.json,
      if (cmd['force'] == true) 'force': true,
    };
  }

  Future<Json> _import(AiCaller who, Json args, AiCallNote note) async {
    final engine = _editor.engine;
    final paths = [
      for (final v in args['paths']! as List) _localPath(v, param: 'paths'),
    ];
    final probes = List<ProbeResult?>.filled(paths.length, null);
    final failed = <Json>[];
    ControlException? firstError;
    var next = 0;
    Future<void> worker() async {
      while (next < paths.length) {
        final i = next++;
        try {
          probes[i] = await _probe(engine, paths[i]);
        } on ControlException catch (e) {
          firstError ??= e;
          failed.add({'path': paths[i], 'code': e.code, 'message': e.message});
        }
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
    if (probes.every((r) => r == null)) {
      throw ControlException(
        firstError!.code,
        firstError!.message,
        details: {'failed': failed},
      );
    }

    final label = '${who.undoPrefix}Nhập media';
    return queue.run(who.key, 1, () async {
      final c = _editor;
      final h = c.handle;
      final rev0 = await engine.getRevision(h);
      final media = <Json>[];
      final clips = <String>[];
      try {
        await engine.beginTransaction(h, label);
        for (final (i, pr) in probes.indexed) {
          if (pr == null) continue;
          final r = await engine.execute(h, {
            'cmd': 'media.add',
            'locator': paths[i],
            'probe': pr.json,
          });
          final id = r['mediaId']! as String;
          media.add({
            'path': paths[i],
            'mediaId': id,
            'existing': r['existing'] == true,
            if (!pr.isImage) 'durationSec': flicksToSeconds(pr.durationFl),
          });
          if (args['toTimeline'] == true) {
            final r = await engine.execute(h, {
              'cmd': 'clip.insert',
              'mediaId': id,
            });
            clips.addAll((r['created']! as List).cast());
          }
        }
        await engine.commitTransaction(h);
      } on EngineException catch (e) {
        try {
          await engine.rollbackTransaction(h);
        } on EngineException {
          // The transaction never began.
        }
        throw _engineError(e);
      } finally {
        unawaited(c.refresh());
      }
      final rev = await engine.getRevision(h);
      final stepped =
          (await engine.getHistory(h))['undoLabel'] == label && rev != rev0;
      _claim(rev0, rev, who.name);
      note
        ..undoLabel = stepped ? label : null
        ..revision = rev;
      ref.read(aiTouchedProvider(c.projectFolder).notifier).show(clips);
      return {
        'ok': true,
        'revision': rev,
        'undoLabel': stepped ? label : null,
        'media': media,
        if (clips.isNotEmpty) 'clips': clips,
        if (failed.isNotEmpty) 'failed': failed,
      };
    });
  }

  // -------------------------------------------------------------- projects

  Future<Json> _projects() async {
    final repo = await ref.read(projectRepositoryProvider.future);
    final open = ref.read(openEditorsProvider).current?.projectFolder;
    return {
      'ok': true,
      'projects': [
        for (final s in await repo.list())
          {
            'projectId': s.folder,
            'name': s.name,
            'aspect': s.aspect.wire,
            'durationSec': flicksToSeconds(s.durationFl),
            'clips': s.clipCount,
            'modifiedAt': s.modifiedAt.toIso8601String(),
            if (s.folder == open) 'open': true,
            'error': ?s.error?.wireName,
          },
      ],
    };
  }

  Future<Json> _create(Json args) async {
    try {
      final id = await ref
          .read(projectsControllerProvider.notifier)
          .create(
            name: args['name']! as String,
            aspect:
                ProjectAspect.tryParse(args['aspect'] as String?) ??
                ProjectAspect.portrait,
            creatorId: args['creatorId'] as String?,
          );
      return {'ok': true, 'projectId': id};
    } on EngineException catch (e) {
      throw _engineError(e);
    }
  }

  bool get _exporting => exports().any((e) => e.running);

  Future<void> _leaveProject() async {
    final editors = ref.read(openEditorsProvider);
    final c = editors.current;
    if (c == null) return;
    await c.settleText();
    ref.invalidate(projectsControllerProvider);
    ref.read(appRouterProvider).go(AppRoutes.home);
    await _until(() => editors.current == null);
  }

  static Future<void> _until(bool Function() done) async {
    final sw = Stopwatch()..start();
    while (!done()) {
      if (sw.elapsed > const Duration(seconds: 15)) {
        throw const ControlException(
          'timeout',
          'Autocut did not finish in 15 seconds',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Future<Json> _open(AiCaller who, Json args) async {
    final id = args['projectId']! as String;
    final editors = ref.read(openEditorsProvider);
    if (editors.current?.projectFolder == id) {
      return {'ok': true, 'projectId': id, 'alreadyOpen': true};
    }
    final repo = await ref.read(projectRepositoryProvider.future);
    final s = (await repo.list()).where((s) => s.folder == id).firstOrNull;
    if (s == null || s.error != null) {
      throw ControlException(
        s?.error?.wireName ?? 'project_not_found',
        'cannot open project "$id"',
      );
    }
    // Nothing to leave: nothing to ask.
    if (editors.current != null) {
      await who.ask(
        (cid, client) => AiConfirm(
          id: cid,
          client: client,
          kinds: const {AiConfirmKind.openProject},
          value: s.name,
          exporting: _exporting,
        ),
      );
    }
    await _leaveProject();
    ref.read(appRouterProvider).go(AppRoutes.editor(id));
    await _until(() => editors.current?.projectFolder == id);
    return {'ok': true, 'projectId': id};
  }

  Future<Json> _close(AiCaller who) async {
    final c = _editor;
    await who.ask(
      (id, client) => AiConfirm(
        id: id,
        client: client,
        kinds: const {AiConfirmKind.closeProject},
        value: _stateOf(c).name,
        exporting: _exporting,
      ),
    );
    await _leaveProject();
    return {'ok': true};
  }

  // -------------------------------------------------------------- export

  // ------------------------------------------------------------- captions

  /// Outcome of the last run started over the channel.
  Json _captionRun = const {'state': 'none'};

  /// Edits made from engine results: exact times, not in the catalogue form.
  static const _ownResults = [_applyCaptions, _applyScan, _applyVolume];

  static const _applyVolume = CommandSpec(
    name: 'music.auto_volume.apply',
    label: 'Âm lượng nhạc tự động',
    feature: 'F-071',
    description: '',
    params: {},
    returns: '',
    errors: [],
    example: {},
  );

  static const _applyScan = CommandSpec(
    name: 'regions.add',
    label: 'Che từ tục',
    feature: 'F-053',
    description: '',
    params: {},
    returns: '',
    errors: [],
    example: {},
  );

  static const _applyCaptions = CommandSpec(
    name: 'captions.apply',
    label: 'Phụ đề tự động',
    feature: 'F-036',
    description: '',
    params: {},
    returns: '',
    errors: [],
    example: {},
  );

  Future<Json> _captions(AiCaller who, Json args) async {
    final c = _editor;
    final job = captionJobProvider(c.projectFolder);
    if (ref.read(job).running) {
      throw const ControlException('asr_running', 'a recognition is running');
    }
    final s = _stateOf(c);
    final (clipIds, range) = _scope(s, args);
    _captionRun = {'state': 'running', 'projectId': c.projectFolder};
    unawaited(_runCaptions(who, c, clipIds, range, args));
    return {'ok': true, 'state': 'running'};
  }

  /// `clipIds`, or the range `startSec`-`endSec`; both null = everything.
  static (List<String>?, (int, int)?) _scope(EditorState s, Json args) {
    final clipIds = (args['clipIds'] as List?)?.cast<String>();
    for (final id in clipIds ?? const <String>[]) {
      if (s.timeline.clipById(id) == null) {
        throw ControlException('clip_not_found', 'no clip "$id"');
      }
    }
    (int, int)? range;
    if (clipIds == null &&
        (args.containsKey('startSec') || args.containsKey('endSec'))) {
      final from = secondsToFlicks(args['startSec'] as num? ?? 0);
      final end = args['endSec'] as num?;
      final to = end == null ? s.timeline.durationFl : secondsToFlicks(end);
      if (to <= from) {
        throw const ControlException(
          ControlError.badParams,
          '"endSec" must be after "startSec"',
          details: {'param': 'endSec'},
        );
      }
      range = (from, to);
    }
    return (clipIds, range);
  }

  Future<void> _runCaptions(
    AiCaller who,
    EditorController c,
    List<String>? clipIds,
    (int, int)? range,
    Json args,
  ) async {
    final id = c.projectFolder;
    try {
      final r = await ref
          .read(captionJobProvider(id).notifier)
          .generate(
            clipIds: clipIds,
            range: range,
            maxWords: args['maxWords'] as int?,
            keepEdited: args['keepEdited'] as bool? ?? true,
            apply: (command) => _putResult(who, _applyCaptions, command),
          );
      _captionRun = {
        'projectId': id,
        if (r == null)
          'state': 'cancelled'
        else ...{
          'state': 'done',
          'count': r.count,
          if (r.noSpeech) 'noSpeech': true,
          if (r.dropped > 0) 'dropped': r.dropped,
          if (r.stale > 0) 'changedClips': r.stale,
          if (r.question.isNotEmpty) 'question': r.question,
        },
      };
    } on ControlException catch (e) {
      _captionRun = {'projectId': id, 'state': 'failed', 'error': e.code};
    } on EngineException catch (e) {
      _captionRun = {
        'projectId': id,
        'state': 'failed',
        'error': e.message ?? e.error.wireName,
      };
    }
  }

  /// The edit at the end of a run: same queue, undo label and question
  /// before a large deletion as any other AI edit.
  Future<Json?> _putResult(AiCaller who, CommandSpec spec, Json command) async {
    final r = await _putWhole(
      who,
      spec,
      command,
      '${who.undoPrefix}${spec.label}',
      AiCallNote(),
    );
    return (r['result']! as Map).cast<String, Object?>();
  }

  Future<Json> _putWhole(
    AiCaller who,
    CommandSpec spec,
    Json command,
    String label,
    AiCallNote note,
  ) async {
    var mayDelete = allowed.contains(AiConfirmKind.deleteClips);
    while (true) {
      final r = await queue.run(
        who.key,
        1,
        () => _apply(
          who,
          [spec],
          [command],
          label,
          null,
          note,
          batch: false,
          mayDelete: mayDelete,
        ),
      );
      final diff = r.askFirst;
      if (diff == null) return r.result!;
      await who.ask(
        (id, client) => AiConfirm(
          id: id,
          client: client,
          kinds: const {AiConfirmKind.deleteClips},
          clips: diff.removedClips,
          duration: Flicks.toDuration(diff.removedFl),
          percent: (diff.removedShare * 100).round(),
        ),
      );
      mayDelete = true;
    }
  }

  /// `music.auto_volume`: finds the scenes, then one undo step.
  Future<Json> _autoVolume(
    AiCaller who,
    Json command,
    Json args,
    AiCallNote note,
  ) async {
    checkCommand(command);
    final c = _editor;
    if (!c.engine.canAutoVolume) {
      throw const ControlException(
        ControlError.unknownCommand,
        'music.auto_volume needs a newer version of Autocut',
      );
    }
    final clipIds = (command['clipIds'] as List?)?.cast<String>();
    for (final id in clipIds ?? const <String>[]) {
      final clip = _stateOf(c).timeline.clipById(id);
      if (clip == null) {
        throw ControlException('clip_not_found', 'no clip "$id"');
      }
      if (!clip.isMusic) {
        throw ControlException('not_music', 'clip "$id" is not music');
      }
    }
    final expect = args['expectRevision'] as int?;
    final revision = await c.engine.getRevision(c.handle);
    if (expect != null && expect != revision) {
      throw ControlException(
        ControlError.revisionConflict,
        'the project changed since revision $expect: read it again',
        details: {'revision': revision},
      );
    }
    final name = (args['label'] as String?)?.trim().replaceAll('\n', ' ');
    final label = name == null || name.isEmpty
        ? _applyVolume.label
        : name.length > 80
        ? name.substring(0, 80)
        : name;
    Json? whole;
    final provider = autoVolumeProvider(c.projectFolder);
    final hold = ref.listen(provider, (_, _) {});
    try {
      final r = await ref
          .read(provider.notifier)
          .apply(
            mode: VolumeMode.values.byName(command['mode']! as String),
            clipIds: clipIds,
            resetVolume: command['resetVolume'] == true,
            userPoints: command['userPoints'] as String?,
            run: (apply) async {
              try {
                whole = await _putWhole(
                  who,
                  _applyVolume,
                  apply,
                  '${who.undoPrefix}$label',
                  note,
                );
              } on ControlException catch (e) {
                // Looked for again.
                if (e.code != 'scenes_outdated') rethrow;
                throw EngineException(AcError.invalidState, e.code);
              }
              return (whole!['result']! as Map).cast<String, Object?>();
            },
          );
      if (r == null) {
        throw const ControlException('cancelled', 'stopped by the user');
      }
      return {
        ...whole!,
        'result': {
          ...(whole!['result']! as Map).cast<String, Object?>(),
          if (r.noSpeech) 'noSpeech': true,
          if (r.unheard.isNotEmpty)
            'unheard': [
              for (final u in r.unheard)
                {'clipId': u.clipId, 'reason': u.reason},
            ],
        },
      };
    } on EngineException catch (e) {
      throw _engineError(e);
    } finally {
      hold.close();
    }
  }

  Future<Json> _captionsStatus(Json args) async {
    final c = _editor;
    final job = ref.read(captionJobProvider(c.projectFolder));
    return {
      'ok': true,
      ..._captionRun,
      if (job.running) ...{
        'state': 'running',
        'progress': (job.progress * 1000).round() / 1000,
        if (job.eta != null) 'etaSec': job.eta!.inMilliseconds / 1000,
      },
      'captions': _stateOf(c).timeline.captions.length,
      if (args['srt'] == true)
        ...await c.engine.getJson(c.handle, 'captions.srt'),
    };
  }

  Future<Json> _captionsCancel() async {
    ref.read(captionJobProvider(_editor.projectFolder).notifier).cancel();
    return {'ok': true};
  }

  // ----------------------------------------------------------- profanity

  /// Outcome of the last scan started over the channel.
  Json _scanRun = const {'state': 'none'};

  Future<Json> _scan(AiCaller who, Json args) async {
    final c = _editor;
    if (ref.read(scanProvider(c.projectFolder)).job.running) {
      throw const ControlException('asr_running', 'a recognition is running');
    }
    final (clipIds, range) = _scope(_stateOf(c), args);
    _scanRun = {'state': 'running', 'projectId': c.projectFolder};
    unawaited(_runScan(who, c, clipIds, range, args));
    return {'ok': true, 'state': 'running'};
  }

  Future<void> _runScan(
    AiCaller who,
    EditorController c,
    List<String>? clipIds,
    (int, int)? range,
    Json args,
  ) async {
    final id = c.projectFolder;
    try {
      final scan = ref.read(scanProvider(id).notifier);
      if (!await scan.scan(clipIds: clipIds, range: range)) {
        _scanRun = {'projectId': id, 'state': 'cancelled'};
        return;
      }
      final command = args['apply'] == true ? scan.applyCommand() : null;
      final r = command == null
          ? null
          : await _putResult(who, _applyScan, {
              ...command,
              for (final k in muteStyleFields.keys) k: ?args[k],
            });
      // The status lists what is not muted yet: from the new timeline.
      if (r != null) await c.refresh();
      _scanRun = {'projectId': id, 'state': 'done', 'muted': r?['count'] ?? 0};
    } on ControlException catch (e) {
      _scanRun = {'projectId': id, 'state': 'failed', 'error': e.code};
    } on EngineException catch (e) {
      _scanRun = {
        'projectId': id,
        'state': 'failed',
        'error': e.message ?? e.error.wireName,
      };
    }
  }

  Future<Json> _scanStatus() async {
    final c = _editor;
    final scan = ref.read(scanProvider(c.projectFolder));
    final timeline = _stateOf(c).timeline;
    return {
      'ok': true,
      ..._scanRun,
      if (scan.job.running) ...{
        'state': 'running',
        'progress': (scan.job.progress * 1000).round() / 1000,
      } else ...{
        // Not muted yet, at their place now.
        'matches': [
          for (final m in timeline.pending(scan.found ?? const []))
            if (timeline.clipById(m.clipId) case final clip?)
              {
                'clipId': m.clipId,
                'startSec': flicksToSeconds(clip.lineAt(m.srcStartFl)),
                'endSec': flicksToSeconds(clip.lineAt(m.srcEndFl)),
                'text': m.text,
                'count': (m.json['syllables'] as List?)?.length ?? 1,
                'selected': m.selected,
                if (m.reason.isNotEmpty) 'reason': m.reason,
                if (m.estimated) 'estimated': true,
                if (m.hinted) 'hinted': true,
                if (m.skipped) 'skipped': true,
                'before': m.before,
                'after': m.after,
              },
        ],
        if (scan.heavy.isNotEmpty)
          'heavy': [
            for (final (a, b) in scan.heavy)
              {'startSec': flicksToSeconds(a), 'endSec': flicksToSeconds(b)},
          ],
        'mutedRegions': timeline.mutes.length,
      },
    };
  }

  Future<Json> _scanCancel() async {
    ref.read(scanProvider(_editor.projectFolder).notifier).cancel();
    return {'ok': true};
  }

  static Json _exportJson(AiExport e) => {
    'exportId': e.id,
    'path': e.path,
    'state': e.state.name,
    'progress': (e.progress * 1000).round() / 1000,
    if (e.eta != null) 'etaSec': e.eta!.inMilliseconds / 1000,
    if (e.fallback) 'encoderFallback': true,
    if (e.result != null) 'result': jsonFromEngine(e.result!),
    'error': ?e.error,
  };

  void _updateExport(int id, AiExport Function(AiExport e) f) =>
      setExports([for (final e in exports()) e.id == id ? f(e) : e]);

  Future<Json> _export(AiCaller who, Json args) async {
    final path = _localPath(args['path']);
    Never bad(String param, String why) => throw ControlException(
      ControlError.badParams,
      '"$param" $why',
      details: {'param': param},
    );
    if (p.extension(path).toLowerCase() != '.mp4') {
      bad('path', 'must end in .mp4');
    }
    if (!exportFileNameValid(p.basenameWithoutExtension(path))) {
      bad('path', 'is not a valid file name');
    }
    if (!Directory(p.dirname(path)).existsSync()) {
      bad('path', 'is in a folder that does not exist');
    }
    final shortSide = args['shortSide'] as int? ?? 1080;
    if (!exportShortSides.contains(shortSide)) {
      bad('shortSide', 'must be one of ${exportShortSides.join(', ')}');
    }
    final fps = args['fps'] as int?;
    if (fps != null && !exportFpsOptions.contains(fps)) {
      bad('fps', 'must be one of ${exportFpsOptions.join(', ')}');
    }

    // Queued like an edit: a title being typed or a font only being tried
    // must not end up in the file.
    return queue.run(who.key, 1, () async {
      final c = _editor;
      final s = _stateOf(c);
      if (s.timeline.durationFl <= 0) {
        throw const ControlException('timeline_empty', 'nothing to export');
      }
      final offline = [
        for (final m in s.media)
          if (m.offline && m.inUse) m.name,
      ];
      if (offline.isNotEmpty) {
        throw ControlException(
          'MEDIA_OFFLINE',
          'files used on the timeline are missing',
          details: {'files': offline},
        );
      }
      final taken = exports().any((e) => e.running && p.equals(e.path, path));
      if (taken ||
          FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound) {
        throw ControlException(
          ControlError.fileExists,
          'the file already exists: $path',
          details: {
            'suggestion': uniqueExportPath(
              p.dirname(path),
              p.basenameWithoutExtension(path),
            ),
          },
        );
      }
      final projectFps = s.timeline.fps;
      final doc = await c.engine.getJson(c.handle, 'project');
      final subclipId = args['subclipId'];
      final subclip = subclipId == null
          ? null
          : Subclip.listFrom(doc).where((x) => x.id == subclipId).firstOrNull ??
                (throw ControlException(
                  'subclip_not_found',
                  'no child clip "$subclipId"',
                ));
      final EngineTask<JsonMap> task;
      try {
        task = c.engine.startExport(
          c.handle,
          ExportSettings(
            shortSide: shortSide,
            fps: fps == null ? projectFps : FrameRate.fps(fps),
            quality: args['quality'] as String? ?? 'recommended',
            encoder: args['encoder'] == 'quality' ? 'x264' : 'system',
            rangeFl: subclip == null ? null : (subclip.startFl, subclip.endFl),
            document: subclip == null ? null : doc,
          ),
          path,
        );
      } on EngineException catch (e) {
        throw _engineError(e);
      }
      final finished = exports().where((e) => !e.running).toList();
      setExports([
        // The last results stay available to export_status.
        ...finished.skip(math.max(0, finished.length - 20)),
        ...exports().where((e) => e.running),
        AiExport(id: task.id, client: who.name, path: path),
      ]);
      unawaited(_follow(c, task, path, subclip));
      return {'ok': true, 'exportId': task.id, 'path': path};
    });
  }

  /// Export state shown in the "Clip con" list (F-074 8). The project may
  /// have been closed meanwhile.
  static Future<void> _recordExport(EditorController c, Json fields) async {
    try {
      await c.engine.execute(c.handle, {
        'cmd': 'subclip.set_export',
        ...fields,
      });
      await c.refresh();
    } on Object {
      // Closed, or the child clip is gone.
    }
  }

  Future<void> _follow(
    EditorController c,
    EngineTask<JsonMap> task,
    String path,
    Subclip? subclip,
  ) async {
    final engine = c.engine;
    final id = task.id;
    final progress = task.progress.listen(
      (e) => _updateExport(
        id,
        (x) => x.copyWith(progress: e.progress, eta: e.eta),
      ),
    );
    final fallback = engine.events
        .where(
          (e) =>
              e.type == EngineEventType.exportEncoderFallback && e.taskId == id,
        )
        .listen((_) => _updateExport(id, (x) => x.copyWith(fallback: true)));
    try {
      final r = await task.result;
      if (subclip != null) {
        await _recordExport(c, {
          'subclipId': subclip.id,
          'status': 'exported',
          'file': p.basename(path),
          'number': subclip.number,
          'version': subclip.modified ? subclip.lastVersion + 1 : 1,
          'at': DateTime.now().toUtc().toIso8601String(),
          'contentHash': subclip.contentHash,
        });
      }
      _updateExport(
        id,
        (x) => x.copyWith(
          state: AiExportState.done,
          progress: 1,
          result: r,
          fallback: (r['encoder'] as Map?)?['fallback'] == true,
        ),
      );
    } on TaskCancelledException {
      _updateExport(id, (x) => x.copyWith(state: AiExportState.cancelled));
    } on EngineException catch (e) {
      _updateExport(
        id,
        (x) => x.copyWith(
          state: AiExportState.failed,
          error: e.message ?? e.error.wireName,
        ),
      );
    } finally {
      await progress.cancel();
      await fallback.cancel();
    }
  }

  AiExport _exportById(Object? id) =>
      exports().where((e) => e.id == id).firstOrNull ??
      (throw ControlException('export_not_found', 'no export $id'));

  Future<Json> _exportStatus(Json args) async => {
    'ok': true,
    'exports': [
      if (args['exportId'] case final int id)
        _exportJson(_exportById(id))
      else
        for (final e in exports()) _exportJson(e),
    ],
  };

  Future<Json> _exportCancel(Json args) async {
    final e = _exportById(args['exportId']);
    await cancelExport(e.id);
    return {'ok': true};
  }

  Future<void> cancelExport(int id) async {
    final engine = await ref.read(engineProvider.future);
    try {
      await engine.cancelTask(id);
    } on EngineException {
      // Already finished.
    }
  }
}
