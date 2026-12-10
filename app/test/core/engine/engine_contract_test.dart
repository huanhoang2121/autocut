// One contract suite run against FakeEngine and the real engine (FfiEngine
// over autocut_engine.dll, AC_WITH_FFMPEG=OFF) for the parts the engine
// implements today: lifecycle, project create/open/save/close, project list
// (folder scan + read_summary), execute, transactions, undo/redo, history,
// PROJECT_CHANGED, error reasons. The FFI group is skipped when the DLL has
// not been built (engine/build/windows-msvc-*/bin) and AUTOCUT_ENGINE_LIB is
// not set.

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/engine/ffi_engine.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/media/domain/media_item.dart';
import 'package:autocut/features/projects/data/project_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../helpers.dart';

/// Probe JSON as the engine will return it (engine-api.md 7.1).
JsonMap _probe(String locator, {num seconds = 4, bool audio = true}) => {
  'locator': locator,
  'fingerprint': 'fp:$locator',
  'container': 'mov,mp4',
  'durationFl': Flicks.fromSeconds(seconds),
  'video': {
    'codec': 'h264',
    'width': 1920,
    'height': 1080,
    'rotation': 0,
    'fps': {'num': 30, 'den': 1},
    'vfr': false,
  },
  'audio': audio
      ? {'codec': 'aac', 'channels': 2, 'sampleRate': 48000, 'streamCount': 1}
      : null,
  'image': null,
  'warnings': <String>[],
};

class _Backend {
  _Backend(this.name, this.create, {this.skip});
  final String name;
  final EngineApi Function() create;
  final String? skip;
}

void main() {
  final dll = findEngineDll();
  final backends = [
    _Backend(
      'FakeEngine',
      () => FakeEngine(
        options: const FakeEngineOptions(
          persistToDisk: true,
          autosaveDelay: Duration(milliseconds: 50),
        ),
      ),
    ),
    _Backend(
      'FfiEngine',
      () => FfiEngine(libraryPath: dll),
      skip: dll == null ? 'autocut_engine.dll not built' : null,
    ),
  ];

  for (final backend in backends) {
    group(backend.name, skip: backend.skip, () {
      late EngineApi e;
      late Directory root;
      late String projects;

      // One engine per process run (ac_engine_create is called once).
      setUpAll(() async {
        root = Directory.systemTemp.createTempSync('autocut_contract_');
        projects = p.join(root.path, 'Autocut', 'projects');
        Directory(projects).createSync(recursive: true);
        e = backend.create();
        await e.initialize(
          EngineConfig(
            appDataDir: p.join(root.path, 'Autocut'),
            cacheDir: p.join(root.path, 'Autocut', 'Cache'),
          ),
        );
      });
      tearDownAll(() async {
        await e.dispose();
        try {
          root.deleteSync(recursive: true);
        } on FileSystemException {
          // Windows may hold a handle briefly.
        }
      });

      var n = 0;
      String newDir() => p.join(projects, 'p_contract_${n++}');

      Future<(ProjectHandle, String)> twoClips() async {
        final h = await e.createProject(newDir(), name: 'Cắt thử');
        final m = await e.execute(h, {
          'cmd': 'media.add',
          'locator': 'D:/Videos/a.mp4',
          'probe': _probe('D:/Videos/a.mp4'),
        });
        final mediaId = m['mediaId'] as String;
        await e.execute(h, {'cmd': 'clip.insert', 'mediaId': mediaId});
        await e.execute(h, {'cmd': 'clip.insert', 'mediaId': mediaId});
        return (h, mediaId);
      }

      test('ABI and version', () {
        expect(e.abiVersion.$1, kExpectedAbiMajor);
        expect(e.versionString, isNotEmpty);
      });

      test('create, close, list (scan + read_summary), reopen', () async {
        final repo = ProjectRepository(e, projects);
        final folder = await repo.create(
          name: 'Talkshow 01-12 🎮',
          aspect: ProjectAspect.landscape,
          creatorId: 'PewPew',
        );
        final list = await repo.list();
        final s = list.firstWhere((x) => x.folder == folder);
        expect(s.name, 'Talkshow 01-12 🎮');
        expect(s.aspect, ProjectAspect.landscape);
        expect(s.creatorId, 'PewPew');

        final opened = await e.openProject(repo.dirOf(folder));
        final doc = await e.getJson(opened.handle, 'project');
        expect(doc['name'], 'Talkshow 01-12 🎮');
        expect((doc['settings'] as Map)['aspect'], '16:9');
        await e.closeProject(opened.handle);

        await repo.rename(folder, 'Đổi tên');
        expect(
          (await repo.list()).firstWhere((x) => x.folder == folder).name,
          'Đổi tên',
        );
        final copy = await repo.duplicate(folder, 'Bản sao');
        expect((await repo.list()).map((x) => x.folder), contains(copy));
        await repo.delete(copy);
        expect(Directory(repo.dirOf(copy)).existsSync(), isFalse);
      });

      test('a project cannot be opened twice', () async {
        final dir = newDir();
        final h = await e.createProject(dir, name: 'A');
        await expectLater(
          e.openProject(dir),
          throwsA(
            isA<EngineException>().having(
              (x) => x.error,
              'error',
              AcError.projectLocked,
            ),
          ),
        );
        await e.closeProject(h);
      });

      test('execute, timeline parse, split, undo/redo, revision', () async {
        final (h, mediaId) = await twoClips();
        final again = await e.execute(h, {
          'cmd': 'media.add',
          'locator': 'D:/Videos/a.mp4',
          'probe': _probe('D:/Videos/a.mp4'),
        });
        expect(again['mediaId'], mediaId);
        expect(again['existing'], isTrue);

        var doc = await e.getJson(h, 'project');
        var tl = TimelineModel.fromProjectJson(doc);
        final main = tl.trackById('t_main')!;
        expect(main.clips, hasLength(2));
        expect(main.clips[1].startFl, Flicks.fromSeconds(4));
        expect(main.clips.first.hasAudio, isTrue);
        expect(main.clips.first.sourceSize.width, 1920);
        final media = MediaItem.listFromProjectJson(doc);
        expect(media.single.useCount, 2);
        expect(media.single.name, 'a.mp4');

        final rev0 = await e.getRevision(h);
        final r = await e.execute(h, {
          'cmd': 'clip.split',
          'atFl': Flicks.fromSeconds(2),
        });
        expect(r['ok'], isTrue);
        expect(r['created'], hasLength(1));
        expect(await e.getRevision(h), greaterThan(rev0));

        doc = await e.getJson(h, 'project');
        tl = TimelineModel.fromProjectJson(doc);
        expect(tl.trackById('t_main')!.clips, hasLength(3));

        var hist = await e.getHistory(h);
        expect(hist['canUndo'], isTrue);
        await e.undo(h);
        doc = await e.getJson(h, 'project');
        expect(
          TimelineModel.fromProjectJson(doc).trackById('t_main')!.clips,
          hasLength(2),
        );
        hist = await e.getHistory(h);
        expect(hist['canRedo'], isTrue);
        await e.redo(h);
        expect(
          TimelineModel.fromProjectJson(await e.getJson(h, 'project'))
              .trackById('t_main')!
              .clips,
          hasLength(3),
        );
        await e.closeProject(h);
      });

      test('engine errors carry a machine-readable reason', () async {
        final (h, _) = await twoClips();
        await expectLater(
          e.execute(h, {'cmd': 'clip.split', 'atFl': Flicks.fromSeconds(0.05)}),
          throwsA(
            isA<EngineException>()
                .having((x) => x.error, 'error', AcError.invalidArgument)
                .having((x) => x.message, 'reason', 'clip_too_short'),
          ),
        );
        await e.closeProject(h);
      });

      test(
        'coalesced transaction is one undo step; rollback restores',
        () async {
          final (h, _) = await twoClips();
          final clip = TimelineModel.fromProjectJson(
            await e.getJson(h, 'project'),
          ).trackById('t_main')!.clips.first;
          final depth0 = (await e.getHistory(h))['depth'] as int;
          await e.beginTransaction(h, 'Volume', coalesce: true);
          for (final v in [0.5, 1.5, 2.5]) {
            await e.execute(h, {
              'cmd': 'clip.set_volume',
              'clipIds': [clip.id],
              'volume': v,
            });
          }
          await e.commitTransaction(h);
          expect((await e.getHistory(h))['depth'], depth0 + 1);
          Future<double> volume() async =>
              (((await e.getJson(h, 'object:${clip.id}'))['audio']
                          as Map)['volume']
                      as num)
                  .toDouble();
          expect(await volume(), 2.5);

          await e.beginTransaction(h, 'Volume', coalesce: true);
          await e.execute(h, {
            'cmd': 'clip.set_volume',
            'clipIds': [clip.id],
            'volume': 0.1,
          });
          await e.rollbackTransaction(h);
          expect(await volume(), 2.5);
          expect((await e.getHistory(h))['depth'], depth0 + 1);
          await e.closeProject(h);
        },
      );

      test('PROJECT_CHANGED carries the project id', () async {
        final (h, _) = await twoClips();
        final docId = (await e.getJson(h, 'project'))['id'];
        final changed = e.events
            .firstWhere(
              (ev) =>
                  ev.type == EngineEventType.projectChanged &&
                  ev.objectId == docId,
            )
            .timeout(const Duration(seconds: 5));
        await e.execute(h, {'cmd': 'project.set_name', 'name': 'Mới'});
        expect((await changed).objectId, docId);
        await e.closeProject(h);
      });

      test(
        'close discards an open transaction unless committed first',
        () async {
          final (h, _) = await twoClips();
          final dir = h.dir;
          await e.saveProjectNow(h);
          await e.beginTransaction(h, 'Rename');
          await e.execute(h, {'cmd': 'project.set_name', 'name': 'Bỏ'});
          await e.closeProject(h);
          var reopened = await e.openProject(dir);
          expect(
            (await e.getJson(reopened.handle, 'project'))['name'],
            'Cắt thử',
          );

          // What the editor does on dispose.
          await e.beginTransaction(reopened.handle, 'Rename');
          await e.execute(reopened.handle, {
            'cmd': 'project.set_name',
            'name': 'Giữ',
          });
          await closeProjectCommitting(e, reopened.handle);
          reopened = await e.openProject(dir);
          expect((await e.getJson(reopened.handle, 'project'))['name'], 'Giữ');
          await e.closeProject(reopened.handle);
        },
      );

      test('project.set_creator and summary', () async {
        final h = await e.createProject(newDir(), name: 'C');
        await e.execute(h, {
          'cmd': 'project.set_creator',
          'creatorId': 'Pewnoy',
        });
        expect((await e.getJson(h, 'summary'))['creatorId'], 'Pewnoy');
        await e.closeProject(h);
        expect((await e.readProjectSummary(h.dir))['creatorId'], 'Pewnoy');
      });
    });
  }

  group(
    'FfiEngine only (engine without FFmpeg)',
    skip: dll == null ? 'autocut_engine.dll not built' : null,
    () {
      late FfiEngine e;
      late Directory root;
      setUpAll(() async {
        root = Directory.systemTemp.createTempSync('autocut_ffi_');
        e = FfiEngine(libraryPath: dll);
        await e.initialize(
          EngineConfig(
            appDataDir: p.join(root.path, 'Autocut'),
            cacheDir: p.join(root.path, 'Cache'),
          ),
        );
      });
      tearDownAll(() async {
        await e.dispose();
        try {
          root.deleteSync(recursive: true);
        } on FileSystemException {
          // ignore
        }
      });

      test(
        'probe / export are NOT_IMPLEMENTED (reported, not crashing)',
        () async {
          final notImpl = throwsA(
            isA<EngineException>().having(
              (x) => x.error,
              'error',
              AcError.notImplemented,
            ),
          );
          if (!engineDllHasFfmpeg(dll!)) {
            await expectLater(e.probe('D:/a.mp4').result, notImpl);
          }
          final h = await e.createProject(p.join(root.path, 'p1'), name: 'X');
          // BE-8 (in progress) implements the estimate first: either a
          // result or NOT_IMPLEMENTED, never a crash.
          try {
            expect(await e.estimateExport(h, const ExportSettings()), isMap);
          } on EngineException catch (x) {
            expect(x.error, AcError.notImplemented);
          }
          // Empty timeline: NOT_IMPLEMENTED before BE-8, INVALID_STATE after.
          await expectLater(
            e
                .startExport(
                  h,
                  const ExportSettings(),
                  p.join(root.path, 'o.mp4'),
                )
                .result,
            throwsA(
              isA<EngineException>().having(
                (x) => x.error,
                'error',
                anyOf(AcError.notImplemented, AcError.invalidState),
              ),
            ),
          );
          await e.closeProject(h);
        },
      );

      test('capabilities JSON', () async {
        expect(await e.getCapabilities(), isA<Map<String, Object?>>());
      });

      test('missing library is a clear error', () async {
        final bad = FfiEngine(libraryPath: p.join(root.path, 'nope.dll'));
        await expectLater(
          bad.initialize(
            EngineConfig(appDataDir: root.path, cacheDir: root.path),
          ),
          throwsA(
            isA<EngineException>().having(
              (x) => x.message,
              'reason',
              'engine_library_not_found',
            ),
          ),
        );
      });
    },
  );
}
