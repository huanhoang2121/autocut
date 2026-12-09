import 'dart:async';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:flutter_test/flutter_test.dart';

const _fast = FakeEngineOptions(
  probeDelay: Duration(milliseconds: 5),
  exportDuration: Duration(milliseconds: 120),
  progressInterval: Duration(milliseconds: 10),
  autosaveDelay: Duration(milliseconds: 20),
  thumbnailInterval: Duration(milliseconds: 2),
);

const _config = EngineConfig(appDataDir: 'mem', cacheDir: 'mem/cache');

Future<FakeEngine> _engine([FakeEngineOptions options = _fast]) async {
  final e = FakeEngine(options: options);
  await e.initialize(_config);
  return e;
}

/// Creates a project and inserts one probed video clip on the main track.
Future<(ProjectHandle, String, String)> _projectWithClip(
  FakeEngine e, {
  String locator = 'D:/Videos/a.mp4',
  int seconds = 10,
}) async {
  final p = await e.createProject('/p/${locator.hashCode}', name: 'Test');
  e.registerMedia(locator, {'durationFl': Flicks.fromSeconds(seconds)});
  final probe = await e.probe(locator).result;
  final media = await e.execute(p, {
    'cmd': 'media.add',
    'locator': locator,
    'probe': probe.json,
  });
  final mediaId = (media['created'] as List).single as String;
  final ins = await e.execute(p, {
    'cmd': 'clip.insert',
    'mediaId': mediaId,
    'atFl': 0,
  });
  return (p, mediaId, (ins['created'] as List).single as String);
}

Future<List<Map<String, Object?>>> _mainItems(
  FakeEngine e,
  ProjectHandle p,
) async {
  final t = await e.getJson(p, 'track:t_main');
  return (t['items'] as List).cast<Map<String, Object?>>();
}

void main() {
  group('basics', () {
    test('reports ABI 0.5 and requires initialize', () async {
      final e = FakeEngine(options: _fast);
      expect(e.abiVersion, (kExpectedAbiMajor, kExpectedAbiMinor));
      expect(
        () => e.probe('a.mp4'),
        throwsA(
          isA<EngineException>().having(
            (x) => x.error,
            'error',
            AcError.invalidState,
          ),
        ),
      );
      await e.initialize(_config);
      final caps = await e.getCapabilities();
      expect((caps['build'] as Map)['ffmpegFlavor'], 'gpl');
      await e.dispose();
    });

    test('flick conversions', () {
      expect(Flicks.fromSeconds(1), 705600000);
      expect(Flicks.toSeconds(Flicks.fromSeconds(2.5)), 2.5);
      expect(
        Flicks.toDuration(Flicks.fromDuration(const Duration(seconds: 3))),
        const Duration(seconds: 3),
      );
      expect(AcError.fromCode(22), AcError.fileTooLarge);
      expect(
        EngineEventType.fromCode(53),
        EngineEventType.exportEncoderFallback,
      );
    });
  });

  group('probe task', () {
    late FakeEngine e;
    setUp(() async => e = await _engine());
    tearDown(() => e.dispose());

    test('completes with deterministic probe JSON', () async {
      final events = <EngineEvent>[];
      final sub = e.events.listen(events.add);
      final task = e.probe('D:/Videos/stream.mkv');
      final r = await task.result;
      expect(r.locator, 'D:/Videos/stream.mkv');
      expect(r.json['container'], 'matroska');
      expect(r.hasVideo, isTrue);
      expect(r.hasAudio, isTrue);
      expect(r.durationFl, greaterThan(0));
      final again = await e.probe('D:/Videos/stream.mkv').result;
      expect(again.fingerprint, r.fingerprint);
      await sub.cancel();
      expect(
        events.where(
          (ev) =>
              ev.type == EngineEventType.taskCompleted && ev.taskId == task.id,
        ),
        hasLength(1),
      );
    });

    test('audio-only and image media', () async {
      final a = await e.probe('song.mp3').result;
      expect(a.hasVideo, isFalse);
      expect(a.hasAudio, isTrue);
      final i = await e.probe('logo.png').result;
      expect(i.isImage, isTrue);
    });

    test('fails with UNSUPPORTED_FORMAT for unknown extensions', () async {
      await expectLater(
        e.probe('notes.txt').result,
        throwsA(
          isA<EngineException>().having(
            (x) => x.error,
            'error',
            AcError.unsupportedFormat,
          ),
        ),
      );
    });

    test('registered error is reported', () async {
      e.registerMediaError('broken.mp4', AcError.corruptFile);
      await expectLater(
        e.probe('broken.mp4').result,
        throwsA(
          isA<EngineException>()
              .having((x) => x.error, 'error', AcError.corruptFile)
              .having((x) => x.message, 'message', 'CORRUPT_FILE'),
        ),
      );
    });

    test('cancel yields TaskCancelledException', () async {
      final task = e.probe('slow.mp4');
      await e.cancelTask(task.id);
      await expectLater(task.result, throwsA(isA<TaskCancelledException>()));
      await expectLater(
        e.cancelTask(task.id),
        throwsA(
          isA<EngineException>().having((x) => x.error, 'e', AcError.notFound),
        ),
      );
    });

    test('thumbnails emit one buffer per time then complete', () async {
      final frames = <EngineEvent>[];
      final sub = e.events
          .where((ev) => ev.type == EngineEventType.thumbnailReady)
          .listen(frames.add);
      await e
          .thumbnails(
            ThumbnailRequest(
              locator: 'a.mp4',
              timesFl: [0, Flicks.fromSeconds(1), Flicks.fromSeconds(2)],
              maxWidth: 8,
              maxHeight: 4,
            ),
          )
          .result;
      await sub.cancel();
      expect(frames, hasLength(3));
      expect(frames.first.buffer, hasLength(8 * 4 * 4));
      expect(frames.first.data!['stride'], 32);
      expect(frames.map((f) => f.valueI64), [0, 1, 2]);
    });
  });

  group('project lifecycle', () {
    late FakeEngine e;
    setUp(() async => e = await _engine());
    tearDown(() => e.dispose());

    test('create writes overview §5.2 shaped JSON', () async {
      final p = await e.createProject(
        '/p/1',
        name: 'Dự án 1',
        aspect: ProjectAspect.landscape,
      );
      final doc = await e.getJson(p, 'project');
      expect(doc['format'], 'autocut.project');
      expect(doc['formatVersion'], 1);
      expect(doc['name'], 'Dự án 1');
      final settings = doc['settings'] as Map;
      expect(settings['aspect'], '16:9');
      expect(settings['canvas'], [1920, 1080]);
      expect((doc['tracks'] as List).single, containsPair('id', 't_main'));
    });

    test('rejects existing dir and bad names', () async {
      await e.createProject('/p/1', name: 'A');
      await expectLater(
        e.createProject('/p/1', name: 'B'),
        throwsA(isA<EngineException>()),
      );
      await expectLater(
        e.createProject('/p/2', name: '  '),
        throwsA(
          isA<EngineException>().having((x) => x.message, 'm', 'name_length'),
        ),
      );
    });

    test('open twice is PROJECT_LOCKED; close persists state', () async {
      final p = await e.createProject('/p/1', name: 'A');
      await expectLater(
        e.openProject('/p/1'),
        throwsA(
          isA<EngineException>().having(
            (x) => x.error,
            'e',
            AcError.projectLocked,
          ),
        ),
      );
      await e.execute(p, {'cmd': 'project.set_name', 'name': 'Renamed'});
      await e.closeProject(p);
      await expectLater(e.getRevision(p), throwsA(isA<EngineException>()));
      final summary = await e.readProjectSummary('/p/1');
      expect(summary['name'], 'Renamed');
      final reopened = await e.openProject('/p/1');
      expect((await e.getJson(reopened.handle, 'project'))['name'], 'Renamed');
    });

    test('duplicate copies a closed project with a new name', () async {
      final p = await e.createProject('/p/1', name: 'A');
      await e.closeProject(p);
      await e.duplicateProject('/p/1', '/p/2', 'A (bản sao)');
      expect((await e.readProjectSummary('/p/2'))['name'], 'A (bản sao)');
      expect(e.storedProjectDirs, containsAll(['/p/1', '/p/2']));
    });

    test('autosave emits PROJECT_SAVED after changes', () async {
      final p = await e.createProject('/p/1', name: 'A');
      final saved = e.events.firstWhere(
        (ev) => ev.type == EngineEventType.projectSaved,
      );
      await e.execute(p, {'cmd': 'project.set_aspect', 'aspect': '1:1'});
      final ev = await saved.timeout(const Duration(seconds: 2));
      expect(ev.valueI64, await e.getRevision(p));
      expect((await e.readProjectSummary('/p/1'))['aspect'], '1:1');
    });
  });

  group('editing commands', () {
    late FakeEngine e;
    setUp(() async => e = await _engine());
    tearDown(() => e.dispose());

    test('PROJECT_CHANGED carries revision and changed ids', () async {
      final p = await e.createProject('/p/1', name: 'A');
      final rev0 = await e.getRevision(p);
      final changed = e.events.firstWhere(
        (ev) => ev.type == EngineEventType.projectChanged,
      );
      final r = await e.execute(p, {'cmd': 'project.set_name', 'name': 'B'});
      final ev = await changed;
      expect(r['ok'], isTrue);
      expect(r['revision'], rev0 + 1);
      expect(ev.valueI64, rev0 + 1);
      expect(ev.data!['changed'], isNotEmpty);
    });

    test('media.add dedupes by fingerprint', () async {
      final p = await e.createProject('/p/1', name: 'A');
      final probe = await e.probe('x.mp4').result;
      final a = await e.execute(p, {
        'cmd': 'media.add',
        'locator': 'x.mp4',
        'probe': probe.json,
      });
      final b = await e.execute(p, {
        'cmd': 'media.add',
        'locator': 'x.mp4',
        'probe': probe.json,
      });
      expect(b['mediaId'], a['mediaId']);
      expect(b['existing'], isTrue);
      expect(((await e.getJson(p, 'media'))['media'] as List), hasLength(1));
    });

    test('split at time divides the main-track clip', () async {
      final (p, _, clipId) = await _projectWithClip(e);
      final r = await e.execute(p, {
        'cmd': 'clip.split',
        'atFl': Flicks.fromSeconds(4),
      });
      final items = await _mainItems(e, p);
      expect(items, hasLength(2));
      expect(items[0]['id'], clipId);
      expect(items[0]['srcOutFl'], Flicks.fromSeconds(4));
      expect(items[1]['id'], (r['created'] as List).single);
      expect(items[1]['startFl'], Flicks.fromSeconds(4));
      expect(items[1]['srcInFl'], Flicks.fromSeconds(4));
    });

    test('split too close to an edge is rejected', () async {
      final (p, _, _) = await _projectWithClip(e);
      await expectLater(
        e.execute(p, {'cmd': 'clip.split', 'atFl': Flicks.fromSeconds(0.05)}),
        throwsA(isA<EngineException>()),
      );
      await expectLater(
        e.execute(p, {'cmd': 'clip.split', 'atFl': Flicks.fromSeconds(99)}),
        throwsA(
          isA<EngineException>().having(
            (x) => x.message,
            'm',
            'no_clip_at_time',
          ),
        ),
      );
    });

    test(
      'trim clamps to source and keeps >= 0.1 s; main track ripples',
      () async {
        final (p, mediaId, clipId) = await _projectWithClip(e, seconds: 10);
        // Second clip after the first.
        await e.execute(p, {
          'cmd': 'clip.insert',
          'mediaId': mediaId,
          'atFl': Flicks.fromSeconds(10),
        });
        await e.execute(p, {
          'cmd': 'clip.trim',
          'clipId': clipId,
          'edge': 'start',
          'deltaFl': Flicks.fromSeconds(3),
        });
        var items = await _mainItems(e, p);
        expect(items[0]['srcInFl'], Flicks.fromSeconds(3));
        expect(items[1]['startFl'], Flicks.fromSeconds(7));

        // Extending past the source end clamps at the media duration.
        await e.execute(p, {
          'cmd': 'clip.trim',
          'clipId': clipId,
          'edge': 'end',
          'deltaFl': Flicks.fromSeconds(60),
        });
        items = await _mainItems(e, p);
        expect(items[0]['srcOutFl'], Flicks.fromSeconds(10));

        // Shrinking below 0.1 s clamps at 0.1 s.
        await e.execute(p, {
          'cmd': 'clip.trim',
          'clipId': clipId,
          'edge': 'end',
          'deltaFl': -Flicks.fromSeconds(60),
        });
        items = await _mainItems(e, p);
        expect(
          (items[0]['srcOutFl'] as int) - (items[0]['srcInFl'] as int),
          Flicks.fromSeconds(0.1),
        );
      },
    );

    test('delete ripples the main track; duplicate inserts after', () async {
      final (p, mediaId, first) = await _projectWithClip(e, seconds: 5);
      final dup = await e.execute(p, {
        'cmd': 'clip.duplicate',
        'clipId': first,
      });
      final copyId = (dup['created'] as List).single;
      var items = await _mainItems(e, p);
      expect(items.map((c) => c['id']), [first, copyId]);
      expect(items[1]['startFl'], Flicks.fromSeconds(5));

      await e.execute(p, {
        'cmd': 'clip.delete',
        'clipIds': [first],
      });
      items = await _mainItems(e, p);
      expect(items.single['id'], copyId);
      expect(items.single['startFl'], 0);
      expect(mediaId, isNotEmpty);
    });

    test('audio-only media goes to an audio track', () async {
      final p = await e.createProject('/p/1', name: 'A');
      final probe = await e.probe('music.mp3').result;
      final m = await e.execute(p, {
        'cmd': 'media.add',
        'locator': 'music.mp3',
        'probe': probe.json,
      });
      await e.execute(p, {
        'cmd': 'clip.insert',
        'mediaId': (m['created'] as List).single,
        'atFl': 0,
      });
      final doc = await e.getJson(p, 'project');
      final tracks = (doc['tracks'] as List).cast<Map>();
      expect(tracks.map((t) => t['type']), ['main', 'audio']);
      expect((tracks[1]['items'] as List), hasLength(1));
    });

    test('volume and mute validate and apply', () async {
      final (p, _, clipId) = await _projectWithClip(e);
      await e.execute(p, {
        'cmd': 'clip.set_volume',
        'clipIds': [clipId],
        'volume': 1.5,
      });
      await e.execute(p, {
        'cmd': 'clip.set_muted',
        'clipIds': [clipId],
        'muted': true,
      });
      final clip = await e.getJson(p, 'object:$clipId');
      expect((clip['audio'] as Map)['volume'], 1.5);
      expect((clip['audio'] as Map)['muted'], isTrue);
      await expectLater(
        e.execute(p, {
          'cmd': 'clip.set_volume',
          'clipIds': [clipId],
          'volume': 4.5, // 0-4 since BE-3 (F-014: up to 400%)
        }),
        throwsA(isA<EngineException>()),
      );
    });

    test(
      'unknown commands are NOT_IMPLEMENTED and leave state intact',
      () async {
        final (p, _, _) = await _projectWithClip(e);
        final before = await e.getJson(p, 'project');
        await expectLater(
          e.execute(p, {'cmd': 'region.add'}),
          throwsA(
            isA<EngineException>().having(
              (x) => x.error,
              'e',
              AcError.notImplemented,
            ),
          ),
        );
        expect(await e.getJson(p, 'project'), before);
      },
    );
  });

  group('undo / redo / transactions', () {
    late FakeEngine e;
    setUp(() async => e = await _engine());
    tearDown(() => e.dispose());

    test('undo and redo restore document states', () async {
      final (p, _, _) = await _projectWithClip(e);
      await e.execute(p, {'cmd': 'clip.split', 'atFl': Flicks.fromSeconds(5)});
      expect(await _mainItems(e, p), hasLength(2));
      var h = await e.getHistory(p);
      expect(h['canUndo'], isTrue);
      expect(h['undoLabel'], 'clip.split');

      await e.undo(p);
      expect(await _mainItems(e, p), hasLength(1));
      h = await e.getHistory(p);
      expect(h['canRedo'], isTrue);

      await e.redo(p);
      expect(await _mainItems(e, p), hasLength(2));
    });

    test('ui state is not part of undo', () async {
      final p = await e.createProject('/p/1', name: 'A');
      await e.execute(p, {
        'cmd': 'project.set_ui_state',
        'playheadFl': 123,
        'zoom': 2.0,
      });
      expect((await e.getHistory(p))['canUndo'], isFalse);
      await e.execute(p, {'cmd': 'project.set_name', 'name': 'B'});
      await e.undo(p);
      final doc = await e.getJson(p, 'project');
      expect(doc['name'], 'A');
      expect((doc['ui'] as Map)['playheadFl'], 123);
    });

    test('commit makes one undo step; rollback restores', () async {
      final (p, _, clipId) = await _projectWithClip(e);
      final depth0 = (await e.getHistory(p))['depth'] as int;

      await e.beginTransaction(p, 'Trim', coalesce: true);
      for (var i = 0; i < 3; i++) {
        await e.execute(p, {
          'cmd': 'clip.trim',
          'clipId': clipId,
          'edge': 'end',
          'deltaFl': -Flicks.fromSeconds(1),
        });
      }
      await e.commitTransaction(p);
      expect((await e.getHistory(p))['depth'], depth0 + 1);
      expect(
        (await _mainItems(e, p)).single['srcOutFl'],
        Flicks.fromSeconds(7),
      );
      await e.undo(p);
      expect(
        (await _mainItems(e, p)).single['srcOutFl'],
        Flicks.fromSeconds(10),
      );

      await e.beginTransaction(p, 'Drag');
      await e.execute(p, {
        'cmd': 'clip.trim',
        'clipId': clipId,
        'edge': 'end',
        'deltaFl': -Flicks.fromSeconds(2),
      });
      await e.rollbackTransaction(p);
      expect(
        (await _mainItems(e, p)).single['srcOutFl'],
        Flicks.fromSeconds(10),
      );
      await expectLater(
        e.commitTransaction(p),
        throwsA(isA<EngineException>()),
      );
    });

    test('nothing to undo is INVALID_STATE', () async {
      final p = await e.createProject('/p/1', name: 'A');
      await expectLater(
        e.undo(p),
        throwsA(
          isA<EngineException>().having(
            (x) => x.error,
            'e',
            AcError.invalidState,
          ),
        ),
      );
    });
  });

  group('export', () {
    test('estimate follows aspect and encoder', () async {
      final e = await _engine();
      addTearDown(e.dispose);
      final (p, _, _) = await _projectWithClip(e);
      final est = await e.estimateExport(
        p,
        const ExportSettings(shortSide: 1080, encoder: 'x264'),
      );
      expect(est['width'], 1080);
      expect(est['height'], 1920);
      expect(est['estimatedBytes'], greaterThan(0));
      expect(est['relativeSpeed'], 'slow');
      await expectLater(
        e.estimateExport(
          p,
          const ExportSettings(videoCodec: 'h264', encoder: 'x265'),
        ),
        throwsA(
          isA<EngineException>().having(
            (x) => x.message,
            'm',
            'encoder_codec_mismatch',
          ),
        ),
      );
    });

    test('progress is monotonic, ETA after 5%, result has encoder', () async {
      final e = await _engine();
      addTearDown(e.dispose);
      final (p, _, _) = await _projectWithClip(e);
      final task = e.startExport(p, const ExportSettings(), 'out.mp4');
      final updates = <TaskProgress>[];
      final sub = task.progress.listen(updates.add);
      final result = await task.result;
      await sub.cancel();
      expect(updates, isNotEmpty);
      for (var i = 1; i < updates.length; i++) {
        expect(
          updates[i].progress,
          greaterThanOrEqualTo(updates[i - 1].progress),
        );
      }
      for (final u in updates) {
        if (u.progress < 0.05) expect(u.eta, isNull);
      }
      expect(updates.last.detail!['frames'], 300);
      expect(result['path'], 'out.mp4');
      expect((result['encoder'] as Map)['fallback'], isFalse);
    });

    test('second export while running is BUSY; cancel stops it', () async {
      final e = await _engine();
      addTearDown(e.dispose);
      final (p, _, _) = await _projectWithClip(e);
      final task = e.startExport(p, const ExportSettings(), 'a.mp4');
      expect(
        () => e.startExport(p, const ExportSettings(), 'b.mp4'),
        throwsA(
          isA<EngineException>().having((x) => x.error, 'e', AcError.busy),
        ),
      );
      await task.progress.first;
      await e.cancelTask(task.id);
      await expectLater(task.result, throwsA(isA<TaskCancelledException>()));
      // Free again after cancel.
      final again = e.startExport(p, const ExportSettings(), 'c.mp4');
      await again.result;
    });

    test(
      'simulated encoder fallback emits event 53 and flags result',
      () async {
        final e = await _engine(
          const FakeEngineOptions(
            exportDuration: Duration(milliseconds: 60),
            progressInterval: Duration(milliseconds: 5),
            probeDelay: Duration(milliseconds: 1),
            simulateEncoderFallback: true,
          ),
        );
        addTearDown(e.dispose);
        final (p, _, _) = await _projectWithClip(e);
        final fallback = Completer<EngineEvent>();
        final sub = e.events
            .where((ev) => ev.type == EngineEventType.exportEncoderFallback)
            .listen(fallback.complete);
        final task = e.startExport(p, const ExportSettings(), 'out.mp4');
        final result = await task.result;
        final ev = await fallback.future;
        await sub.cancel();
        expect(ev.taskId, task.id);
        expect(ev.error, AcError.encoder);
        expect(ev.data!['used'], 'x264');
        final enc = result['encoder'] as Map;
        expect(enc['fallback'], isTrue);
        expect(enc['fallbackStage'], 'init');
      },
    );
  });
}
