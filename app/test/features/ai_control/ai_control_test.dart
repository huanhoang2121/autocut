// The control server in the app, driven by a real client over the real
// transport (F-075), on the fake engine. With an engine DLL the catalogue is
// also run against the real engine.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:autocut/core/settings/prefs_store.dart';
import 'package:autocut/features/ai_control/application/ai_control.dart';
import 'package:autocut/features/ai_control/application/ai_state.dart';
import 'package:autocut/features/captions/application/captions_controller.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/music/application/music_library.dart';
import 'package:autocut/features/music/domain/song.dart';
import 'package:autocut/features/profanity/application/profanity_controller.dart';
import 'package:autocut_control/autocut_control.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

class _App {
  _App(this.root, this.c, this.engine);

  final Directory root;
  final ProviderContainer c;
  final EngineApi engine;
  final List<ControlClient> _clients = [];

  static Future<_App> start({
    EngineApi? engine,
    AiMode mode = AiMode.edit,
    AiControlTimeouts timeouts = const AiControlTimeouts(
      confirm: Duration(milliseconds: 400),
      userBusy: Duration(milliseconds: 300),
      lockout: Duration(milliseconds: 500),
    ),
  }) async {
    final root = makeTempRoot();
    final e =
        engine ??
        FakeEngine(
          options: const FakeEngineOptions(
            probeDelay: Duration.zero,
            exportDuration: Duration(milliseconds: 400),
            asrDuration: Duration(milliseconds: 400),
            progressInterval: Duration(milliseconds: 50),
            persistToDisk: true,
          ),
        );
    await e.initialize(
      EngineConfig(
        appDataDir: p.join(root.path, 'Autocut'),
        cacheDir: p.join(root.path, 'Cache'),
      ),
    );
    final c = ProviderContainer(
      overrides: [
        ...tempAppOverrides(root),
        engineProvider.overrideWith((ref) async => e),
        aiControlTimeoutsProvider.overrideWithValue(timeouts),
        aiControlSupportedProvider.overrideWithValue(true),
      ],
    );
    final app = _App(root, c, e);
    addTearDown(app.stop);
    c.listen(aiControlProvider, (_, _) {});
    await app.ctrl.ready;
    await app.ctrl.setMode(mode);
    final s = app.state;
    expect(
      s.status,
      mode == AiMode.off ? AiServerStatus.off : AiServerStatus.on,
      reason: s.error,
    );
    return app;
  }

  AiControl get ctrl => c.read(aiControlProvider.notifier);
  AiControlState get state => c.read(aiControlProvider);
  ControlDirs get dirs => ControlDirs(p.join(root.path, 'Autocut'));

  Future<void> stop() async {
    for (final x in _clients) {
      await x.close();
    }
    c.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await engine.dispose();
  }

  Future<ControlClient> client([String name = 'Claude Code']) async {
    final x = await ControlClient.connect(dirs, clientName: name);
    _clients.add(x);
    return x;
  }

  late EditorController editor;

  Future<void> openProject() async {
    final dir = p.join(root.path, 'Autocut', 'projects', 'P');
    await engine.closeProject(await engine.createProject(dir, name: 'P'));
    for (var i = 0; ; i++) {
      // The engine closes a project on its own thread.
      try {
        await engine.closeProject((await engine.openProject(dir)).handle);
        break;
      } on EngineException catch (e) {
        if (e.error != AcError.projectLocked || i >= 50) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    final provider = editorControllerProvider('P');
    c.listen(provider, (_, _) {});
    c.listen(aiTouchedProvider('P'), (_, _) {}); // as the timeline does
    await c.read(provider.future);
    editor = c.read(provider.notifier);
    await _until(() => c.read(openEditorsProvider).current != null);
  }

  Future<int> depth() async =>
      (await engine.getHistory(editor.handle))['depth']! as int;

  String file(String name) {
    final f = File(p.join(root.path, name))..writeAsBytesSync([0]);
    return f.path;
  }
}

Future<void> _until(bool Function() done) async {
  final sw = Stopwatch()..start();
  while (!done()) {
    if (sw.elapsed > const Duration(seconds: 5)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

Json _titles(int n) => {
  'commands': [
    for (var i = 0; i < n; i++)
      {'cmd': 'text.add', 'content': 'T$i', 'atSec': i, 'durationSec': 1},
  ],
};

void main() {
  test('off by default; nothing listens and nothing is written', () async {
    final app = await _App.start(mode: AiMode.off);
    expect(app.state.mode, AiMode.off);
    expect(Directory(app.dirs.root).existsSync(), isFalse);
    await expectLater(
      app.client(),
      throwsA(
        isA<ControlException>().having(
          (e) => e.code,
          'code',
          'app_not_running',
        ),
      ),
    );
  });

  test('the mode is remembered', () async {
    final app = await _App.start(mode: AiMode.read);
    final prefs = await app.c.read(prefsStoreProvider.future);
    expect(prefs.get<String>('aiControl.mode'), 'read');
  });

  test('wrong codes are refused, then blocked for a while', () async {
    final app = await _App.start();
    final good = app.dirs.readInstances().single;
    Future<Json> auth(String token) async {
      final ch = await connectControl(good.endpoint);
      await ch.write(
        encodeLine({
          'id': 1,
          'method': 'auth',
          'params': {
            'token': token,
            'protocol': '1.0',
            'client': {'name': 'x'},
          },
        }),
      );
      final line = await splitLines(ch.input).first;
      await ch.close();
      return ((_decode(line))['result']! as Map).cast();
    }

    for (var i = 0; i < 5; i++) {
      expect((await auth('nope'))['code'], 'unauthorized');
    }
    expect((await auth(good.token))['code'], 'unauthorized');
    await Future<void>.delayed(const Duration(milliseconds: 550));
    expect((await auth(good.token))['ok'], isTrue);
  });

  test('a call before signing in closes the connection', () async {
    final app = await _App.start();
    final ch = await connectControl(app.dirs.readInstances().single.endpoint);
    await ch.write(
      encodeLine({
        'id': 1,
        'method': 'call',
        'params': {'tool': 'app_status'},
      }),
    );
    expect(await splitLines(ch.input).toList(), isEmpty);
    await ch.close();
  });

  test('at most four clients; disconnecting frees them at once', () async {
    final app = await _App.start();
    final all = [for (var i = 0; i < 4; i++) await app.client('C$i')];
    await expectLater(
      app.client(),
      throwsA(
        isA<ControlException>().having(
          (e) => e.code,
          'code',
          'too_many_clients',
        ),
      ),
    );
    expect(app.state.clients.map((c) => c.name), ['C0', 'C1', 'C2', 'C3']);
    final sw = Stopwatch()..start();
    await app.ctrl.disconnectAll();
    await Future.wait(all.map((c) => c.closed));
    expect(sw.elapsed, lessThan(const Duration(seconds: 1)));
    expect(app.state.clients, isEmpty);
    await app.client();
  });

  test('a new access code disconnects the old one', () async {
    final app = await _App.start();
    final old = app.state.token;
    final c = await app.client();
    await app.ctrl.regenerateToken();
    await c.closed;
    expect(app.state.token, isNot(old));
    await app.client();
  });

  test('switching off closes connections and removes the endpoint', () async {
    final app = await _App.start();
    final c = await app.client();
    await app.ctrl.setMode(AiMode.off);
    await c.closed;
    expect((await c.call('app_status'))['code'], 'channel_disabled');
    expect(app.dirs.readInstances(), isEmpty);
  });

  test('closing the app tells the clients and leaves no instance', () async {
    final app = await _App.start();
    final c = await app.client();
    final left = File(p.join(app.dirs.snapshots, 'snap-1-1.png'))
      ..createSync(recursive: true); // of a process that is gone
    await app.ctrl.shutdown();
    expect(left.existsSync(), isFalse);
    await c.closed;
    expect((await c.call('app_status'))['code'], 'app_exiting');
    expect(app.dirs.readInstances(), isEmpty);
  });

  test('ask before a new connection', () async {
    final app = await _App.start();
    app.ctrl.setAskOnConnect(true);
    final yes = app.client('Bot');
    await _until(() => app.state.confirms.isNotEmpty);
    expect(app.state.confirms.single.client, 'Bot');
    app.ctrl.answer(app.state.confirms.single.id, allow: true);
    await yes;
    await expectLater(
      app.client(), // nobody answers
      throwsA(isA<ControlException>().having((e) => e.code, 'code', 'denied')),
    );
    expect(app.state.confirms, isEmpty);
  });

  test('read only: reading works, editing is not allowed', () async {
    final app = await _App.start(mode: AiMode.read);
    await app.openProject();
    final c = await app.client();
    expect((await c.call('project_get_state'))['ok'], isTrue);
    final r = await c.call('command_batch', _titles(1));
    expect(r['code'], 'not_allowed');
    expect(await app.depth(), 0);
    await app.ctrl.setMode(AiMode.edit); // no reconnect needed
    expect((await c.call('command_batch', _titles(1)))['ok'], isTrue);
  });

  test('without a project', () async {
    final app = await _App.start();
    final c = await app.client();
    expect((await c.call('app_status'))['project'], isNull);
    expect(
      (await c.call('command_batch', _titles(1)))['code'],
      'no_project_open',
    );
    expect((await c.call('nope'))['code'], 'unknown_tool');
  });

  group('editing', () {
    late _App app;
    late ControlClient c;
    setUp(() async {
      app = await _App.start();
      await app.openProject();
      c = await app.client();
    });
    Future<Json> state() => c.call('project_get_state');

    test('one command: shown at once, one undo step, own undo', () async {
      final r = await c.call('command_execute', {
        'command': {'cmd': 'text.add', 'content': 'Xin chào', 'atSec': 1},
      });
      expect(r['ok'], isTrue, reason: '$r');
      expect(r['undoLabel'], 'AI (Claude Code): Thêm chữ');
      final id = (r['result']! as Map)['clipId'];
      expect(r['created'], contains(id));
      expect(app.c.read(aiTouchedProvider('P')), contains(id));
      final shown = app.c.read(editorControllerProvider('P')).requireValue;
      expect(shown.timeline.clipById('$id')?.text?.content, 'Xin chào');
      expect(await app.depth(), 1);

      final u = await c.call('history_undo');
      expect(u['ok'], isTrue);
      expect(u['removed'], contains(id));
      expect((await c.call('history_redo'))['ok'], isTrue);

      final other = await app.client('Bot');
      expect((await other.call('history_undo'))['code'], 'undo_not_owned');
      await app.editor.undo();
      expect((await c.call('history_undo'))['code'], 'nothing_to_undo');
    });

    test('speed, fades and background (F-009, F-021, F-004)', () async {
      (app.engine as FakeEngine).registerMedia('/v.mp4', {
        'durationFl': Flicks.fromSeconds(4),
      });
      final media = await app.engine.execute(app.editor.handle, {
        'cmd': 'media.add',
        'locator': '/v.mp4',
        'probe': (app.engine as FakeEngine).probeSync('/v.mp4'),
      });
      final insert = await c.call('command_execute', {
        'command': {'cmd': 'clip.insert', 'mediaId': media['mediaId']},
      });
      final id = (insert['created']! as List).single as String;
      final depth = await app.depth();
      const added = [
        'clip.set_speed',
        'clip.fit_duration',
        'clip.set_fade',
        'background.set',
      ];
      final specs = controlCommands.where((x) => added.contains(x.name));
      expect(specs, hasLength(added.length));
      for (final spec in specs) {
        final r = await c.call('command_execute', {
          'command': {
            'cmd': spec.name,
            ...spec.example,
            if (spec.example.containsKey('clipId')) 'clipId': id,
            if (spec.example.containsKey('clipIds')) 'clipIds': [id],
          },
        });
        expect(r['ok'], isTrue, reason: '${spec.name}: $r');
      }
      expect(await app.depth(), depth + added.length);

      final own = await c.call('command_execute', {
        'command': {
          'cmd': 'background.set',
          'clipIds': [id],
          'background': {'type': 'color', 'color': '#112233'},
        },
      });
      expect(own['ok'], isTrue, reason: '$own');
      final all = jsonEncode(await state());
      // Four seconds made to last one.
      expect(all, contains('"speed":4'));
      expect(all, contains('"durationSec":1'));
      expect(all, contains('"fadeInSec":0.6'));
      expect(all, contains('"fadeOutSec":0.5'));
      expect(all, contains('#112233'));

      final bad = await c.call('command_execute', {
        'command': {
          'cmd': 'clip.set_speed',
          'clipIds': [id],
          'num': 101,
          'den': 1,
        },
      });
      expect(bad['ok'], isNot(isTrue));
      expect('$bad', contains('speed_out_of_range'));
    });

    test('partial media: held back and refused in the engine words', () async {
      final engine = app.engine as FakeEngine;
      engine.registerMedia('/v.mp4', {'durationFl': Flicks.fromSeconds(60)});
      final media = await engine.execute(app.editor.handle, {
        'cmd': 'media.add',
        'locator': '/v.mp4',
        'probe': engine.probeSync('/v.mp4'),
      });
      engine.setPartial(app.editor.handle, '${media['mediaId']}', [
        (Flicks.fromSeconds(10), Flicks.fromSeconds(20)),
      ]);
      final insert = await c.call('command_execute', {
        'command': {
          'cmd': 'clip.insert',
          'mediaId': media['mediaId'],
          'srcInSec': 12,
          'srcOutSec': 15,
        },
      });
      expect(insert['ok'], isTrue, reason: '$insert');
      var told = 0;
      app.editor.partialMedia.listen((_) => told++);
      final r = await c.call('command_execute', {
        'command': {
          'cmd': 'clip.trim',
          'clipId': (insert['created']! as List).single,
          'edge': 'end',
          'deltaSec': 30,
        },
      });
      expect(r['ok'], isTrue, reason: '$r');
      expect((r['result']! as Map)['clamped'], 'partial_media_range');
      final bad = await c.call('command_execute', {
        'command': {
          'cmd': 'clip.insert',
          'mediaId': media['mediaId'],
          'srcInSec': 40,
          'srcOutSec': 45,
        },
      });
      expect(bad['code'], 'partial_media_range');
      // Told to the assistant, not to the user.
      expect(told, 0);
    });

    test('music and roles; the microphone is out of reach', () async {
      final engine = app.engine as FakeEngine;
      Future<Object?> add(String path) async => (await engine.execute(
        app.editor.handle,
        {'cmd': 'media.add', 'locator': path, 'probe': engine.probeSync(path)},
      ))['mediaId'];
      Future<Json> run(Json command) =>
          c.call('command_execute', {'command': command});
      for (final (path, s) in [('/v.mp4', 20), ('/a.mp3', 5), ('/b.mp3', 60)]) {
        engine.registerMedia(path, {
          'durationFl': Flicks.fromSeconds(s.toDouble()),
          'fingerprint': 'f$path',
          if (path.endsWith('mp3')) 'video': null,
        });
      }
      final video = await add('/v.mp4');
      final a = await add('/a.mp3'), b = await add('/b.mp3');
      await run({'cmd': 'clip.insert', 'mediaId': video});
      final added = await run({
        'cmd': 'music.add',
        'mediaIds': [a],
        'atSec': 1,
      });
      expect(added['ok'], isTrue, reason: '$added');
      final id = (added['created']! as List).cast<String>().firstWhere(
        (x) => x.startsWith('c'),
      );
      final fit = await run({'cmd': 'music.fit_end'});
      expect((fit['result']! as Map)['missingSec'], 14);
      final other = await run({
        'cmd': 'music.replace',
        'clipId': id,
        'mediaId': b,
      });
      expect((other['result']! as Map)['durationSec'], 5);
      expect(jsonEncode(await state()), contains('"role":"music"'));
      final role = await run({
        'cmd': 'clip.set_role',
        'clipIds': [id],
        'role': 'voice',
      });
      expect(role['ok'], isTrue, reason: '$role');
      expect(jsonEncode(await state()), contains('"role":"voice"'));

      for (final cmd in ['voice.add', 'voice.record', 'recorder.open']) {
        final r = await run({'cmd': cmd, 'recordingId': 'x', 'atSec': 0});
        expect(r['code'], 'not_allowed', reason: '$cmd: $r');
      }
      expect(engine.mic.openCount, 0);
    });

    test('the step of the user is not undone', () async {
      await app.editor.addTitle('Của anh');
      expect((await c.call('history_undo'))['code'], 'undo_not_owned');
    });

    test(r'batch: one step, $ref, and all or nothing', () async {
      final ok = await c.call('command_batch', {
        'label': 'Tiêu đề',
        'commands': [
          {'cmd': 'text.add', 'content': 'A', 'atSec': 0, 'durationSec': 2},
          {
            'cmd': 'text.update',
            'clipId': {r'$ref': '#0.clipId'},
            'content': 'B',
          },
        ],
      });
      expect(ok['ok'], isTrue, reason: '$ok');
      expect(ok['undoLabel'], 'AI (Claude Code): Tiêu đề');
      expect(await app.depth(), 1);
      final before = (await state())['tracks'];

      final bad = await c.call('command_batch', {
        'commands': [
          {'cmd': 'text.add', 'content': 'C', 'atSec': 5},
          {
            'cmd': 'clip.delete',
            'clipIds': ['c_404'],
          },
        ],
      });
      expect(bad['code'], 'clip_not_found');
      expect((bad['details']! as Map)['failedIndex'], 1);
      expect((await state())['tracks'], before);
      expect(await app.depth(), 1);

      final ref = await c.call('command_batch', {
        'commands': [
          {
            'cmd': 'clip.duplicate',
            'clipId': {r'$ref': '#0.clipId'},
          },
        ],
      });
      expect(ref['code'], 'bad_params');
    });

    test('expectRevision', () async {
      final rev = (await state())['revision'];
      await app.editor.addTitle('x');
      final r = await c.call('command_batch', {
        ..._titles(1),
        'expectRevision': rev,
      });
      expect(r['code'], 'revision_conflict');
      expect((r['details']! as Map)['revision'], isNot(rev));
    });

    test('deleting a lot asks; no answer, no, yes, remember', () async {
      final made = await c.call('command_batch', _titles(12));
      final ids = [
        for (final r in made['results']! as List) (r as Map)['clipId'],
      ];
      Future<Json> delete(int from, int n) => c.call('command_execute', {
        'command': {
          'cmd': 'clip.delete',
          'clipIds': ids.sublist(from, from + n),
        },
      });
      // 2 of 12 one-second clips: no question.
      expect((await delete(0, 2))['ok'], isTrue);

      final timeout = await delete(2, 10);
      expect(timeout['code'], 'denied');
      expect((timeout['details']! as Map)['reason'], 'timeout');

      final no = delete(2, 10);
      await _until(() => app.state.confirms.isNotEmpty);
      final q = app.state.confirms.single;
      expect(q.kinds, {AiConfirmKind.deleteClips});
      expect(q.clips, 10);
      // The user is not locked while the question is open.
      await app.editor.addTitle('Của anh');
      app.ctrl.answer(q.id, allow: false);
      expect(((await no)['details']! as Map)['reason'], 'user');

      final yes = delete(2, 5); // 5 of 12 s
      await _until(() => app.state.confirms.isNotEmpty);
      app.ctrl.answer(
        app.state.confirms.single.id,
        allow: true,
        remember: true,
      );
      expect((await yes)['ok'], isTrue);
      expect((await delete(7, 5))['ok'], isTrue);
    });

    test('aspect and fps ask', () async {
      final r = c.call('command_execute', {
        'command': {'cmd': 'project.set_aspect', 'aspect': '16:9'},
      });
      await _until(() => app.state.confirms.isNotEmpty);
      expect(app.state.confirms.single.value, '16:9');
      app.ctrl.answer(app.state.confirms.single.id, allow: true);
      expect((await r)['ok'], isTrue);
      expect(((await state())['settings']! as Map)['aspect'], '16:9');
    });

    test('waits for a drag of the user, up to a limit', () async {
      app.editor.holdForDrag();
      final late = await c.call('command_batch', _titles(1));
      expect(late['code'], 'user_busy');
      expect(late['retryable'], isTrue);
      final r = c.call('command_batch', _titles(1));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(await app.depth(), 0);
      app.editor.releaseDrag();
      expect((await r)['ok'], isTrue);
    });

    test('queue and rate limits', () async {
      app.editor.holdForDrag();
      final waiting = [
        for (var i = 0; i < 21; i++) c.call('command_batch', _titles(1)),
      ];
      expect((await waiting.last)['code'], 'queue_full');
      app.editor.releaseDrag();
      await Future.wait(waiting);
      final many = await Future.wait([
        for (var i = 0; i < 3; i++) c.call('command_batch', _titles(50)),
      ]);
      expect(many.map((r) => r['code']), contains('rate_limited'));
    });

    test('a batch of 1000 commands', () async {
      final sw = Stopwatch()..start();
      final r = await c.call('command_batch', _titles(1000));
      expect(r['ok'], isTrue, reason: '${r['message']}');
      expect(await app.depth(), 1);
      expect(sw.elapsed, lessThan(const Duration(seconds: 20)));
      final page = await c.call('timeline_query', {
        'types': ['text'],
        'limit': 10,
      });
      expect(page['total'], 1000);
      expect(page['nextCursor'], 10);
    });

    test('import files, bad ones reported', () async {
      final r = await c.call('media_import', {
        'paths': [
          app.file('a.mp4'),
          p.join(app.root.path, 'none.mp4'),
          app.file('b.mp4'),
        ],
        'toTimeline': true,
      });
      expect(r['ok'], isTrue, reason: '$r');
      expect((r['media']! as List).length, 2);
      expect((r['clips']! as List).length, 2);
      expect(((r['failed']! as List).single as Map)['code'], 'media_not_found');
      expect(await app.depth(), 1);
      expect(
        (await c.call('media_import', {
          'paths': [r'\\server\share\a.mp4'],
        }))['code'],
        'bad_params',
      );
    });

    test('export: never overwrites, progress, result', () async {
      await c.call('command_batch', _titles(2));
      final path = p.join(app.root.path, 'out.mp4');
      final r = await c.call('export_start', {'path': path});
      expect(r['ok'], isTrue, reason: '$r');
      expect(app.state.exports.single.running, isTrue);
      expect(
        (await c.call('export_start', {'path': path}))['code'],
        'file_exists',
      );
      await c.close(); // the export goes on
      await _until(() => !app.state.exports.single.running);
      final d = await app.client();
      final s = await d.call('export_status', {'exportId': r['exportId']});
      expect(((s['exports']! as List).single as Map)['state'], 'done');
      final taken = await d.call('export_start', {'path': app.file('t.mp4')});
      expect(taken['code'], 'file_exists');
      expect(
        (taken['details']! as Map)['suggestion'],
        isNot(endsWith('t.mp4')),
      );
      expect(
        (await d.call('export_start', {'path': 'out.mp4'}))['code'],
        'bad_params',
      );
    });

    test('captions: in the background, one undo step, SRT', () async {
      Future<Json> settled() async {
        while (true) {
          final s = await c.call('captions_status', {'srt': true});
          if (s['state'] != 'running') return s;
          await Future<void>.delayed(const Duration(milliseconds: 30));
        }
      }

      app.c.listen(captionJobProvider('P'), (_, _) {}); // as the screen does
      unawaited(app.editor.addSampleClips(3));
      await _until(
        () =>
            app.c
                .read(editorControllerProvider('P'))
                .requireValue
                .timeline
                .clipCount >=
            3,
      );
      final depth = await app.depth();
      final range = {'startSec': 0, 'endSec': 3, 'maxWords': 2};
      final r = await c.call('captions_generate', range);
      expect(r['state'], 'running', reason: '$r');
      expect((await c.call('captions_generate', range))['code'], 'asr_running');
      final done = await settled();
      expect(done['state'], 'done', reason: '$done');
      expect(done['count'], 3);
      expect(done['srt'], contains('Anh nghĩ'));
      expect(done['question'], contains('?'));
      expect(await app.depth(), depth + 1);
      final h = await app.engine.getHistory(app.editor.handle);
      expect(h['undoLabel'], 'AI (Claude Code): Phụ đề tự động');

      await c.call('captions_generate', const {});
      await c.call('captions_cancel', const {});
      expect((await settled())['state'], 'cancelled');
      expect(await app.depth(), depth + 1);
      expect(
        (await c.call('captions_generate', {
          'clipIds': ['nope'],
        }))['code'],
        'clip_not_found',
      );
    });

    test('swear words: scan, status, mute, one undo step', () async {
      app.c.listen(scanProvider('P'), (_, _) {}); // as the screen does
      unawaited(app.editor.addSampleClips(3));
      await _until(
        () =>
            app.c
                .read(editorControllerProvider('P'))
                .requireValue
                .timeline
                .clipCount >=
            3,
      );
      Future<Json> settled() async {
        while (true) {
          final s = await c.call('profanity_status', const {});
          if (s['state'] != 'running') return s;
          await Future<void>.delayed(const Duration(milliseconds: 30));
        }
      }

      final depth = await app.depth();
      expect((await c.call('profanity_scan', const {}))['state'], 'running');
      var s = await settled();
      expect(s['state'], 'done', reason: '$s');
      expect(s['muted'], 0);
      expect(await app.depth(), depth);
      final matches = (s['matches']! as List).cast<Map>();
      final sure = matches.where((m) => m['selected'] == true).length;
      expect(sure, inExclusiveRange(0, matches.length));
      final doubtful = matches.firstWhere((m) => m['selected'] == false);
      final r = await c.call('command_execute', {
        'command': {
          'cmd': 'regions.add',
          'regions': [
            {
              for (final k in ['clipId', 'startSec', 'endSec', 'count'])
                k: doubtful[k],
            },
          ],
        },
      });
      expect(r['ok'], isTrue, reason: '$r');
      await c.call('profanity_scan', {'apply': true, 'mode': 'mute'});
      s = await settled();
      expect(s['muted'], sure);
      expect(s['mutedRegions'], matches.length);
      expect(s['matches'], isEmpty);
      expect(await app.depth(), depth + 2);
    });

    test('text motion and layers', () async {
      Future<Json> run(Json command) async {
        final r = await c.call('command_execute', {'command': command});
        expect(r['ok'], isTrue, reason: '$r');
        return (r['result']! as Map).cast();
      }

      final text = (await run({
        'cmd': 'text.add',
        'content': 'T',
        'atSec': 0,
      }))['clipId'];
      final media = await c.call('media_import', {
        'paths': [app.file('logo.png')],
      });
      final layer = await run({
        'cmd': 'overlay.add',
        'mediaId': ((media['media']! as List).single as Map)['mediaId'],
        'atSec': 1,
      });
      expect(layer['startSec'], 1);
      final id = layer['clipId'];
      final limited = await run({
        'cmd': 'text.set_motion',
        'clipIds': [text],
        'in': {'kind': 'slide', 'dir': 'left', 'durationSec': 0.4},
      });
      expect(limited['count'], 1);
      await run({'cmd': 'text.apply_motion_to_track', 'fromClipId': text});
      await run({
        'cmd': 'clip.set_opacity',
        'clipIds': [id],
        'opacity': 0.5,
      });
      await run({
        'cmd': 'clip.set_frame',
        'clipIds': [id],
        'radius': 24,
      });
      await run({
        'cmd': 'overlay.place',
        'clipIds': [id],
        'anchor': 'bl',
      });
      final order = await run({
        'cmd': 'overlay.reorder',
        'clipId': id,
        'to': 'top',
      });
      expect((order['layer'], order['layers']), (1, 1));

      final seen = jsonEncode(await c.call('project_get_state', const {}));
      expect(seen, contains('"kind":"slide"'));
      expect(seen, contains('"durationSec":0.4'));
      expect(seen, contains('"opacity":0.5'));
      expect(seen, contains('"radius":24'));

      final wrong = await c.call('command_execute', {
        'command': {
          'cmd': 'overlay.place',
          'clipIds': [text],
          'anchor': 'bl',
        },
      });
      expect(wrong['ok'], isNot(true));
      expect('$wrong', contains('not_overlay'));
    });

    test('music regions and loop; a banned song is refused', () async {
      Future<Json> run(Json command) =>
          c.call('command_execute', {'command': command});
      Future<Json> good(Json command) async {
        final r = await run(command);
        expect(r['ok'], isTrue, reason: '$r');
        return (r['result']! as Map).cast();
      }

      unawaited(app.editor.addSampleClips(3));
      TimelineClip? talk() => app.c
          .read(editorControllerProvider('P'))
          .value
          ?.timeline
          .trackById('t_main')
          ?.clips
          .where((x) => x.hasAudio && x.durationFl > Flicks.fromSeconds(4))
          .firstOrNull;
      await _until(() => talk() != null);
      final media = await c.call('media_import', {
        'paths': [app.file('song.mp3'), app.file('other.mp3')],
      });
      final ids = [
        for (final m in media['media']! as List) (m as Map)['mediaId'],
      ];
      final doc = await app.engine.getJson(app.editor.handle, 'project');
      final banned = (doc['media']! as List).cast<Map>().firstWhere(
        (m) => m['id'] == ids[1],
      );
      await app.c.read(musicLibraryProvider.future);
      app.c
          .read(musicLibraryProvider.notifier)
          .setBanned(
            Song(
              id: 's',
              file: 'other.mp3',
              title: 'Other',
              fingerprint: banned['fingerprint']! as String,
              durationFl: 1,
            ),
            banned: true,
          );

      final clip = talk()!;
      final start = Flicks.toSeconds(clip.startFl);
      final added = await good({
        'cmd': 'regions.add',
        'purpose': 'music',
        'fadeSec': 0.2,
        'regions': [
          {'clipId': clip.id, 'startSec': start + 1, 'endSec': start + 3},
        ],
      });
      expect(added['count'], 1);
      final region = {'clipId': clip.id, 'regionId': talk()!.mutes.single.id};
      final refused = await run({
        'cmd': 'regions.set_music',
        ...region,
        'mediaId': ids[1],
      });
      expect(refused['code'], 'music_banned', reason: '$refused');
      final set = await good({
        'cmd': 'regions.set_music',
        ...region,
        'mediaId': ids[0],
      });
      expect(set['durationSec'], closeTo(2, 0.05));
      final seen = jsonEncode(await c.call('project_get_state', const {}));
      expect(seen, contains('"purpose":"music"'));
      expect(seen, contains('"fadeSec":0.2'));
      expect(seen, contains('"musicClipId":"${set['musicClipId']}"'));

      final loop = await good({
        'cmd': 'music.set_loop',
        'clipId': set['musicClipId'],
        'loop': true,
      });
      expect(loop['loop'], isTrue);
      await good({'cmd': 'regions.realign_music', ...region});
      await good({'cmd': 'regions.clear_music', ...region});
      final none = await run({'cmd': 'regions.clear_music', ...region});
      expect(none['code'], 'no_region_music', reason: '$none');
    });

    test('music volume: one call, one undo step, points by hand', () async {
      Future<Json> run(Json command, [Json more = const {}]) =>
          c.call('command_execute', {'command': command, ...more});
      Future<Json> good(Json command) async {
        final r = await run(command);
        expect(r['ok'], isTrue, reason: '$r');
        return (r['result']! as Map).cast();
      }

      final fake = app.engine as FakeEngine;
      fake.autoVolume.duration = const Duration(milliseconds: 60);
      unawaited(app.editor.addSampleClips(6));
      await _until(
        () =>
            (app.c
                    .read(editorControllerProvider('P'))
                    .value
                    ?.timeline
                    .mainEndFl ??
                0) >
            Flicks.fromSeconds(12),
      );
      final media = await c.call('media_import', {
        'paths': [app.file('song.mp3')],
      });
      final added = await good({
        'cmd': 'music.add',
        'mediaIds': [((media['media']! as List).single as Map)['mediaId']],
        'atSec': 0,
      });
      final song = (added['clipIds']! as List).first as String;

      // Only alone, only for music, and only what the catalogue has.
      final batch = await c.call('command_batch', {
        'commands': [
          {'cmd': 'music.auto_volume', 'mode': 'voice'},
        ],
      });
      expect(batch['code'], 'bad_params');
      expect(
        (await run({'cmd': 'music.auto_volume', 'mode': 'loud'}))['code'],
        'bad_params',
      );
      expect(
        (await run({
          'cmd': 'music.auto_volume.apply',
          'mode': 'voice',
        }))['code'],
        'unknown_command',
      );
      expect(
        (await run(
          {'cmd': 'music.auto_volume', 'mode': 'voice'},
          {'expectRevision': 1},
        ))['code'],
        'revision_conflict',
      );

      final before = await app.depth();
      final r = await run({'cmd': 'music.auto_volume', 'mode': 'voice'});
      expect(r['ok'], isTrue, reason: '$r');
      expect((r['result']! as Map)['points'], greaterThan(1));
      expect(r['undoLabel'], contains('Âm lượng nhạc tự động'));
      expect(await app.depth(), before + 1);

      final full = await c.call('timeline_query', {
        'ids': [song],
        'detail': 'full',
      });
      final clip = (full['clips']! as List).single as Map;
      final points =
          ((clip['audio'] as Map)['volumeKeyframes'] as Map)['points'] as List;
      await good({
        'cmd': 'clip.volume_kf.update',
        'clipId': song,
        'pointId': (points.first as Map)['id'],
        'gain': 0.5,
      });
      final short = jsonEncode(
        await c.call('timeline_query', {
          'ids': [song],
        }),
      );
      expect(short, contains('"manual":1'));

      final asked = await run({'cmd': 'music.auto_volume', 'mode': 'voice'});
      expect(asked['code'], 'user_points_exist', reason: '$asked');
      expect((asked['details']! as Map)['userPoints'], 1);
      final kept = await good({
        'cmd': 'music.auto_volume',
        'mode': 'voice',
        'userPoints': 'keep',
      });
      expect(kept['keptUserPoints'], 1);

      fake.autoVolume.modelMissing = true;
      expect(
        (await run({'cmd': 'music.auto_volume', 'mode': 'scenes'}))['code'],
        contains('model'),
      );
      fake.autoVolume.available = false;
      expect(
        (await run({'cmd': 'music.auto_volume', 'mode': 'scenes'}))['code'],
        'unknown_command',
      );
    });

    test('changes are pushed with their author', () async {
      final events = <Json>[];
      c.events.listen(events.add);
      await c.call('command_batch', _titles(1));
      await _until(() => events.isNotEmpty);
      expect(events.single['by'], 'Claude Code');
      events.clear();
      await app.editor.addTitle('x');
      await _until(() => events.isNotEmpty);
      expect(events.last['by'], 'user');
    });

    test('log: who, what, result; reads merged; no access code', () async {
      await c.call('command_batch', {..._titles(1), 'label': 'Nhãn'});
      for (var i = 0; i < 5; i++) {
        await state();
      }
      await c.call('history_redo');
      final log = app.ctrl.log;
      expect(log.entries.map((e) => (e.tool, e.result, e.count)), [
        ('connect', 'ok', 1),
        ('command_batch', 'ok', 1),
        ('project_get_state', 'ok', 5),
        ('history_redo', 'nothing_to_redo', 1),
      ]);
      expect(log.toText(), contains('AI (Claude Code): Nhãn'));
      await log.flush();
      final file = Directory(p.join(app.root.path, 'Autocut', 'logs'))
          .listSync()
          .single;
      final onDisk = File(file.path).readAsStringSync();
      expect(onDisk, contains('command_batch'));
      expect(onDisk, isNot(contains(app.state.token)));
    });

    test('seek and play', () async {
      await c.call('command_batch', _titles(3));
      final r = await c.call('playhead_seek', {'atSec': 1.51});
      expect(r['playheadSec'], closeTo(1.5, 0.034));
      expect(
        (await c.call('app_status'))['project'],
        containsPair('name', 'P'),
      );
    });
  });

  // ------------------------------------------------------- the real engine

  final dll = findEngineDll(ffmpegOnly: true);
  final image = File('../engine/tests/fixtures/media/still_64x48.png')
      .absolute
      .path;
  final fixture = File('../engine/tests/fixtures/media/h264_aac_320x180_2s.mp4')
      .absolute
      .path;
  group('real engine', skip: dll == null ? 'no FFmpeg engine DLL' : null, () {
    late _App app;
    late ControlClient c;
    setUp(() async {
      app = await _App.start(
        engine: FfiEngine(libraryPath: dll),
        timeouts: const AiControlTimeouts(),
      );
      await app.openProject();
      c = await app.client();
    });

    test('every example of the catalogue runs', () async {
      final (_, minor) = app.engine.abiVersion;
      for (final spec in controlCommands) {
        final volume =
            spec.name.startsWith('clip.volume_kf.') ||
            spec.name.startsWith('scene.') ||
            spec.name == 'music.auto_volume';
        if (volume && !app.engine.canAutoVolume) continue; // before F-071
        final music =
            spec.name.startsWith('music.') ||
            spec.name.startsWith('clip.volume_kf.') ||
            spec.name == 'clip.set_role';
        if (music && minor < 9) continue; // engine from before F-018
        // ... and from before F-016 and F-031.
        if (_motionAndLayers(spec.name) && minor < 10) continue;
        // ... and from before F-055 and looping songs.
        final replacement = spec.name.endsWith('_music');
        if ((replacement || spec.name == 'music.set_loop') && minor < 11) {
          continue;
        }
        // A fresh start: three clips (c_1 first) and a title.
        final clips = <String>[];
        final setup = await c.call('media_import', {
          'paths': [fixture],
        });
        final media = ((setup['media']! as List).single as Map)['mediaId'];
        for (var i = 0; i < 3; i++) {
          final r = await c.call('command_execute', {
            'command': {'cmd': 'clip.insert', 'mediaId': media},
          });
          expect(r['ok'], isTrue, reason: '$r');
          clips.add((r['result']! as Map)['clipId']! as String);
        }
        final t = await c.call('command_execute', {
          'command': {'cmd': 'text.add', 'content': 'T', 'atSec': 0},
        });
        final text = (t['result']! as Map)['clipId'];
        Object? subclip;
        if ('${spec.example}'.contains('s_1')) {
          final r = await c.call('command_execute', {
            'command': {'cmd': 'subclip.add', 'startSec': 0, 'endSec': 2},
          });
          subclip = (r['result']! as Map)['subclipId'];
        }

        Object? region;
        if (spec.name.startsWith('regions.') && spec.name != 'regions.add') {
          final r = await c.call('command_execute', {
            'command': {
              'cmd': 'regions.add',
              'regions': [
                {'clipId': clips.first, 'startSec': 0.2, 'endSec': 0.6},
              ],
              if (replacement) ...{'purpose': 'music', 'mode': 'mute'},
            },
          });
          region =
              (((r['result']! as Map)['regions']! as List).single
                  as Map)['regionId'];
        }

        if (replacement && spec.name != 'regions.set_music') {
          final r = await c.call('command_execute', {
            'command': {
              'cmd': 'regions.set_music',
              'clipId': clips.first,
              'regionId': region,
              'mediaId': media,
            },
          });
          expect(r['ok'], isTrue, reason: '$r');
        }

        final captions = <Object?>[];
        if (spec.name.startsWith('captions.') && spec.name != 'captions.add') {
          for (final (i, text) in ['Xin chào cả', 'nhà mình'].indexed) {
            final r = await c.call('command_execute', {
              'command': {
                'cmd': 'captions.add',
                'text': text,
                'startSec': i,
                'endSec': i + 1,
              },
            });
            captions.add((r['result']! as Map)['clipId']);
          }
        }

        Object? song;
        if (music && spec.name != 'music.add') {
          final r = await c.call('command_execute', {
            'command': {
              'cmd': 'music.add',
              'mediaIds': [media],
              'atSec': 0,
            },
          });
          expect(r['ok'], isTrue, reason: '$r');
          song = ((r['result']! as Map)['clipIds']! as List).first;
        }

        Object? point;
        if (spec.name.startsWith('clip.volume_kf.') &&
            spec.name != 'clip.volume_kf.add') {
          final r = await c.call('command_execute', {
            'command': {
              'cmd': 'clip.volume_kf.add',
              'clipId': song,
              'timelineSec': 0.5,
              'gain': 0.6,
            },
          });
          expect(r['ok'], isTrue, reason: '$r');
          point = (r['result']! as Map)['pointId'];
        }

        Object? layer;
        if ('${spec.example}'.contains('c_layer')) {
          final picture = await c.call('media_import', {
            'paths': [image],
          });
          final r = await c.call('command_execute', {
            'command': {
              'cmd': 'overlay.add',
              'mediaId': ((picture['media']! as List).single as Map)['mediaId'],
              'atSec': 0,
            },
          });
          expect(r['ok'], isTrue, reason: '$r');
          layer = (r['result']! as Map)['clipId'];
        }

        // The ids and times of the example, put on this project.
        Object? fit(Object? v, String key) => switch (v) {
          'm_1' => media,
          'c_1' when captions.isNotEmpty => captions[0],
          'c_2' when captions.isNotEmpty => captions[1],
          'c_1' => clips.first,
          'm_3' => media,
          'c_4' when song != null => song,
          'c_text' => text,
          'c_layer' => layer,
          's_1' => subclip,
          'r_1' => region,
          'p_1' => point,
          final Map<String, Object?> m => {
            for (final e in m.entries) e.key: fit(e.value, e.key),
          },
          final List<Object?> l => [for (final e in l) fit(e, key)],
          _ when key == 'srcInSec' => 0,
          _ when key == 'srcOutSec' => 1.5,
          _ when key == 'path' => fixture,
          _ => v,
        };
        final command = fit({'cmd': spec.name, ...spec.example}, '')! as Json;
        final done = c.call('command_execute', {'command': command});
        final ask = Timer.periodic(const Duration(milliseconds: 5), (_) {
          for (final q in app.state.confirms) {
            app.ctrl.answer(q.id, allow: true);
          }
        });
        final r = await done;
        ask.cancel();
        // A build without the speech models.
        if (r['code'] != 'model_missing') {
          expect(r['ok'], isTrue, reason: '${spec.name}: $r');
        }
        // Clean up for the next one, as the user would.
        while (await app.depth() > 0) {
          await app.engine.undo(app.editor.handle);
        }
        // 50 commands per second.
        await Future<void>.delayed(const Duration(milliseconds: 130));
      }
    });

    test('snapshots show the timeline at their times', () async {
      await c.call('media_import', {
        'paths': [fixture],
        'toTimeline': true,
      });
      final playhead = app.c
          .read(editorControllerProvider('P'))
          .requireValue
          .playheadFl;
      final r = await c.call('preview_snapshot', {
        'atSec': [0.2, 1.6],
        'maxSide': 320,
      });
      expect(r['ok'], isTrue, reason: '$r');
      final images = (r['images']! as List).cast<Map<Object?, Object?>>();
      expect(images.map((i) => (i['width'], i['height'])), [
        (180, 320),
        (180, 320),
      ]);
      final bytes = [
        for (final i in images) File(i['path']! as String).readAsBytesSync(),
      ];
      expect(bytes[0].sublist(1, 4), 'PNG'.codeUnits);
      expect(bytes[0], isNot(bytes[1]));
      expect(
        app.c.read(editorControllerProvider('P')).requireValue.playheadFl,
        playhead,
      );
    });

    test('import, cut, title, export a file', () async {
      await c.call('media_import', {
        'paths': [fixture],
        'toTimeline': true,
      });
      final b = await c.call('command_batch', {
        'commands': [
          {'cmd': 'clip.split', 'atSec': 1},
          {
            'cmd': 'clip.set_volume',
            'clipIds': [
              {r'$ref': '#0.rightId'},
            ],
            'volume': 0.5,
          },
          {'cmd': 'text.add', 'content': 'Câu hỏi', 'atSec': 0},
        ],
      });
      expect(b['ok'], isTrue, reason: '$b');
      final path = p.join(app.root.path, 'hl.mp4');
      final r = await c.call('export_start', {'path': path, 'shortSide': 720});
      expect(r['ok'], isTrue, reason: '$r');
      final sw = Stopwatch()..start();
      while (app.state.exports.single.running) {
        if (sw.elapsed > const Duration(seconds: 50)) fail('export too slow');
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(app.state.exports.single.state, AiExportState.done);
      expect(File(path).lengthSync(), greaterThan(10000));

      // A child clip as a file of its own; its state follows (F-074).
      final cut = await c.call('command_execute', {
        'command': {
          'cmd': 'subclip.autocut',
          'startSec': 0,
          'endSec': 1.5,
          'content': 'Highlight',
        },
      });
      expect(cut['ok'], isTrue, reason: '$cut');
      final sid = (cut['result']! as Map)['subclipId']! as String;
      final one = p.join(app.root.path, 'hl01.mp4');
      final e = await c.call('export_start', {
        'path': one,
        'shortSide': 720,
        'subclipId': sid,
      });
      expect(e['ok'], isTrue, reason: '$e');
      while (app.state.exports.any((x) => x.running)) {
        if (sw.elapsed > const Duration(seconds: 50)) fail('export too slow');
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      final probe = await app.engine.probe(one).result;
      expect(probe.durationFl / 705600000, closeTo(1.5, 0.05));
      final state = await c.call('project_get_state', {});
      final sub = (state['subclips']! as List).single as Map;
      expect(sub['code'], 'HL01');
      expect(sub['status'], 'exported');
      expect(sub['file'], 'hl01.mp4');
    });
  });
}

bool _motionAndLayers(String command) =>
    command.startsWith('overlay.') ||
    const {
      'text.set_motion',
      'text.apply_motion_to_track',
      'clip.set_opacity',
      'clip.set_frame',
    }.contains(command);

Json _decode(String line) => (jsonDecode(line) as Map).cast();
