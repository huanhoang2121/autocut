// What the projects of one live share, and the ways between a live and the
// editor (F-063 1, 12, 13).

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/router/app_router.dart';
import 'package:autocut/features/editor/application/editor_controller.dart';
import 'package:autocut/features/editor/application/inspector_ui.dart';
import 'package:autocut/features/editor/presentation/editor_screen.dart';
import 'package:autocut/features/profanity/application/profanity_controller.dart';
import 'package:autocut/features/projects/application/projects_controller.dart';
import 'package:autocut/features/talkshow/application/shared_mutes.dart';
import 'package:autocut/features/talkshow/application/talkshow_controller.dart';
import 'package:autocut/features/talkshow/domain/session.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import 'talkshow_harness.dart';

const _second = Flicks.perSecond;

/// Both projects of one live, with [regions] muted in the highlights; their
/// times are from the start of the first clip.
Future<BuildResult> _made(
  TalkRig rig,
  List<JsonMap> regions, {
  required Future<void> Function(bool Function()) wait,
}) async {
  BuildResult? r;
  rig.lives
      .makeProjects(rig.live.id, highlight: true, long: true)
      .then((x) => r = x)
      .ignore();
  await wait(() => r != null);
  expect(r!.error, isNull);
  var done = false;
  Future<void> mute() async {
    final repo = await rig.c.read(projectRepositoryProvider.future);
    final dir = repo.dirOf(r!.highlight!.folder);
    final h = (await rig.engine.openProject(dir)).handle;
    final doc = await rig.engine.getJson(h, 'project');
    final clip = [
      for (final t in (doc['tracks']! as List).cast<Map>())
        for (final c in (t['items'] as List).cast<Map>())
          if (c['mediaId'] != null) c,
    ].first;
    final at = clip['srcInFl'] as int;
    await rig.engine.execute(h, {
      'cmd': 'regions.add',
      'regions': [
        for (final m in regions)
          {
            ...m,
            'clipId': clip['id'],
            'srcStartFl': at + (m['srcStartFl']! as int),
            'srcEndFl': at + (m['srcEndFl']! as int),
          },
      ],
    });
    await rig.engine.closeProject(h);
    done = true;
  }

  mute().ignore();
  await wait(() => done);
  return r!;
}

JsonMap _word(int at, [JsonMap more = const {}]) => {
  'srcStartFl': at * _second,
  'srcEndFl': at * _second + _second ~/ 2,
  'label': 'chữ $at',
  ...more,
};

void main() {
  test('the folders of every project are kept, also of older files', () {
    final s = TalkshowSession.fromJson({
      'version': 1,
      'id': 't_1',
      'createdAt': '2027-03-14T00:00:00Z',
      'locator': 'a.mp4',
      'probe': <String, Object?>{},
      'liveDate': {'date': '2027-03-14', 'source': 'name'},
      'status': 'waiting',
      'highlight': {'folder': 'p_1', 'name': 'A'},
      'long': {'folder': 'p_2', 'name': 'B'},
    });
    expect(s.projects, ['p_1', 'p_2']);
    final again = s.copyWith(highlight: const MadeProject('p_3', 'A (2)'));
    expect(again.projects, ['p_1', 'p_2', 'p_3']);
    expect(TalkshowSession.fromJson(again.toJson()).projects, again.projects);
  });

  testWidgets('words muted in the highlights are offered in the long one', (
    tester,
  ) async {
    final rig = await TalkRig.pump(tester);
    await rig.openReview();
    final r = await _made(rig, [
      _word(1, {'mode': 'mute', 'source': 'auto'}),
      _word(3, {'mode': 'reduce', 'percent': 25}),
      _word(5, {'purpose': 'music', 'mode': 'mute'}),
    ], wait: rig.pumpUntil);
    final long = r.long!.folder;
    rig.go(AppRoutes.editor(long));
    await rig.pumpUntil(() => rig.key('shared-mutes').evaluate().isNotEmpty);
    expect(find.textContaining('đã che 2 chỗ'), findsOneWidget);
    await rig.tap('shared-mutes-take');
    EditorState state() =>
        rig.c.read(editorControllerProvider(long)).requireValue;
    expect(
      [
        for (final m in state().timeline.mutes)
          (m.region.label, m.region.style.mode, m.region.auto),
      ],
      [('chữ 1', 'mute', true), ('chữ 3', 'reduce', false)],
    );
    expect(rig.key('shared-mutes'), findsNothing);

    // One undo step.
    rig.c.read(editorControllerProvider(long).notifier).undo().ignore();
    await rig.settle();
    expect(state().timeline.mutes, isEmpty);
    expect(rig.key('shared-mutes'), findsOneWidget);

    // Put away: the menu of the panel still has it.
    await rig.tap('shared-mutes-later');
    expect(rig.key('shared-mutes'), findsNothing);
    rig.c
        .read(inspectorUiProvider(long).notifier)
        .showLeft(LeftPanel.profanity);
    await rig.settle();
    await rig.tap('profanity-menu');
    await rig.tap('profanity-shared');
    expect(state().timeline.mutes, hasLength(2));

    // One that is taken off here is not offered again.
    final first = state().timeline.mutes.first;
    rig.c
        .read(muteEditorProvider(long))
        .remove(first.clip, first.region)
        .ignore();
    await rig.settle();
    expect(rig.c.read(missingMutesProvider(long)), isEmpty);
    await rig.close();
  });

  testWidgets('from a project back to its live', (tester) async {
    final rig = await TalkRig.pump(tester);
    await rig.openReview();
    final r = await _made(rig, [_word(1)], wait: rig.pumpUntil);
    rig.go(AppRoutes.editor(r.highlight!.folder));
    await rig.settle();
    // Nothing was muted in the long one.
    expect(rig.key('shared-mutes'), findsNothing);
    await rig.tap('project-info');
    await rig.tap('editor-open-live');
    await rig.settle();
    expect(rig.key('rv-create'), findsOneWidget);
    expect(rig.c.read(talkshowSelectedProvider), rig.live.id);
    await rig.close();
  });

  testWidgets('the long one is divided; its files carry the day of the live', (
    tester,
  ) async {
    final rig = await TalkRig.pump(tester);
    await rig.openReview();
    final r = await _made(rig, [_word(1)], wait: rig.pumpUntil);
    final folder = r.long!.folder;
    rig.go(AppRoutes.editor(folder));
    await rig.settle();
    EditorState s() =>
        rig.c.read(editorControllerProvider(folder)).requireValue;
    rig.c
        .read(editorControllerProvider(folder).notifier)
        .setPlayhead(s().timeline.durationFl ~/ 2);
    await rig.tap('rail-subclips');
    await rig.tap('part-split');
    await rig.pumpUntil(() => s().hasParts);
    expect(s().subclips, hasLength(2));
    expect(s().highlight.liveDate, rig.live.date.code);
    await rig.close();
  });

  testWidgets('from a file in the media library', (tester) async {
    final rig = await TalkRig.pump(tester);
    await rig.tap('aspect-9:16');
    await rig.settle();
    final folder = tester
        .widget<EditorScreen>(find.byType(EditorScreen))
        .projectId;
    final ctrl = rig.c.read(editorControllerProvider(folder).notifier);
    var done = false;
    ctrl.engine
        .probe(rig.file('03142027_203015.mp4'))
        .result
        .then(
          (p) => ctrl.execute({
            'cmd': 'media.add',
            'locator': p.locator,
            'probe': p.json,
          }),
        )
        .whenComplete(() => done = true)
        .ignore();
    await rig.pumpUntil(() => done);
    final item = rig.c
        .read(editorControllerProvider(folder))
        .requireValue
        .media
        .single;
    await tester.tap(
      rig.key('media-row-${item.id}'),
      buttons: kSecondaryMouseButton,
    );
    await rig.settle();
    await rig.tap('media-menu-talkshow');
    await rig.pumpUntil(() => rig.key('ts-start').evaluate().isNotEmpty);
    expect(rig.live.fileName, '03142027_203015.mp4');
    expect(rig.live.date.code, '03142027');
    await rig.settle();
    expect(find.text('Đang đọc tệp…'), findsNothing);
    // An ordinary project has no live to go back to.
    expect(rig.c.read(liveOfProjectProvider(folder)), isNull);
    await rig.close();
  });
}
