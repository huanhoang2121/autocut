// The editor with the fake engine, for the music and voiceover tests. No
// microphone and no sound: both are made up.

import 'dart:io';

import 'package:autocut/app.dart';
import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/engine/engine_providers.dart';
import 'package:autocut/core/engine/fake_engine.dart';
import 'package:autocut/core/platform/media_picker.dart';
import 'package:autocut/core/platform/system_shell.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/application/inspector_ui.dart';
import 'package:autocut/features/editor/domain/timeline_model.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/music/application/music_library.dart';
import 'package:autocut/features/music/application/music_log_io.dart';
import 'package:autocut/features/music/domain/music_log.dart';
import 'package:autocut/features/music/domain/song.dart';
import 'package:autocut/features/music_gen/application/music_gen_controller.dart';
import 'package:autocut/features/music_gen/data/music_generator.dart';
import 'package:autocut/features/voiceover/application/voice_controller.dart';
import 'package:autocut/features/voiceover/presentation/voice_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'helpers.dart';

int sec(num s) => Flicks.fromSeconds(s.toDouble());

/// Copies at once: real file work never ends inside a widget test.
class SyncMusicFiles implements MusicFiles {
  final List<String> deleted = [];

  @override
  Future<void> copy(String from, String to) async {
    Directory(p.dirname(to)).createSync(recursive: true);
    File(to).writeAsStringSync(from);
  }

  @override
  Future<void> deleteFolder(String dir) async => deleted.add(dir);

  @override
  Future<bool> usedByProjects(String projectsDir, String songId) async => false;
}

class FakeShell implements SystemShell {
  int? free;

  @override
  int? freeBytes(String dir) => free;

  @override
  void keepAwake(bool on) {}

  @override
  String defaultExportFolder() => '/out';

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class Rig {
  Rig(this.tester, this.c, this.folder, this.engine, this.picker, this.shell);

  final WidgetTester tester;
  final ProviderContainer c;
  final String folder;
  final FakeEngine engine;
  final FakeMediaPicker picker;
  final FakeShell shell;
  int settingsOpened = 0;

  /// Audio clips of the sample project.
  final Set<String> _own = {};

  static Future<Rig> open(
    WidgetTester tester, {
    bool phone = false,
    bool clips = true,
    MusicGenerator? generator,
  }) async {
    tester.view.physicalSize = phone
        ? const Size(390, 844)
        : const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final picker = FakeMediaPicker();
    final shell = FakeShell();
    late final Rig rig;
    final c = ProviderContainer(
      overrides: [
        ...tempAppOverrides(makeTempRoot()),
        mediaPickerProvider.overrideWithValue(picker),
        musicFilesProvider.overrideWithValue(SyncMusicFiles()),
        systemShellProvider.overrideWithValue(shell),
        musicGeneratorProvider.overrideWithValue(generator),
        openMicSettingsProvider.overrideWithValue(
          () async => rig.settingsOpened++,
        ),
      ],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const AutocutApp()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('aspect-9:16')));
    await tester.pumpAndSettle();
    rig = Rig(
      tester,
      c,
      tester.widget<EditorScreen>(find.byType(EditorScreen)).projectId,
      await c.read(engineProvider.future) as FakeEngine,
      picker,
      shell,
    );
    if (clips) {
      await rig.tap(phone ? 'add-sample-10-mobile' : 'add-sample-10');
    }
    rig._own.addAll([for (final c in rig.audio) c.id]);
    return rig;
  }

  EditorController get ctrl =>
      c.read(editorControllerProvider(folder).notifier);
  EditorState get state =>
      c.read(editorControllerProvider(folder)).requireValue;
  InspectorUi get ui => c.read(inspectorUiProvider(folder));
  VoiceState get voice => c.read(voiceProvider(folder));
  int get end => state.timeline.mainEndFl;

  /// Audio clips added by the test.
  List<TimelineClip> get audio => [
    for (final t in state.timeline.tracks)
      if (t.kind == TrackKind.audio)
        for (final c in t.clips)
          if (!_own.contains(c.id)) c,
  ];
  TimelineClip clip(String id) => state.timeline.clipById(id)!;
  Finder key(String k) => find.byKey(ValueKey(k));

  Future<void> tap(String k) async {
    await tester.ensureVisible(key(k));
    await tester.pumpAndSettle();
    await tester.tap(key(k));
    await tester.pumpAndSettle();
  }

  /// For moments that never settle (recording).
  Future<void> press(String k) async {
    await tester.tap(key(k));
    await tester.pump(const Duration(milliseconds: 20));
  }

  Future<void> run(num seconds) async {
    for (var i = 0; i < seconds * 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shift(LogicalKeyboardKey k) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(k);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump(const Duration(milliseconds: 20));
  }

  Future<int> depth() async =>
      (await ctrl.engine.getHistory(state.handle))['depth']! as int;

  FakeMusicLogIo get io => c.read(musicLogIoProvider) as FakeMusicLogIo;
  MusicLibraryController get library => c.read(musicLibraryProvider.notifier);
  List<Song> get songs => c.read(musicLibraryProvider).requireValue.songs;
  MusicLog get log => c.read(musicLibraryProvider).requireValue.log;

  /// Puts songs of these lengths (seconds) into the library.
  Future<void> addSongs(Map<String, num> songs, {bool notice = false}) async {
    c.listen(musicLibraryProvider, (_, _) {});
    await tester.pumpAndSettle();
    if (!notice) library.dismissNotice();
    for (final e in songs.entries) {
      engine.registerMedia('/in/${e.key}.mp3', _probe(e));
    }
    final done = library.import([for (final k in songs.keys) '/in/$k.mp3']);
    await run(songs.length); // Reading each one takes time.
    await done;
    await tester.pumpAndSettle();
    for (final s in this.songs) {
      final e = songs.entries.where((e) => e.key == s.title).firstOrNull;
      if (e != null) engine.registerMedia(library.pathOf(s), _probe(e));
    }
  }

  JsonMap _probe(MapEntry<String, num> e) => {
    'durationFl': sec(e.value),
    'fingerprint': 'song:${e.key}',
    'video': null,
  };

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }
}
