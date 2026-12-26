// Lives, their queue and the projects made from them (F-063), on the fake
// engine.

import 'dart:convert';
import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/features/projects/application/projects_controller.dart';
import 'package:autocut/features/talkshow/application/review_controller.dart';
import 'package:autocut/features/talkshow/application/review_player.dart';
import 'package:autocut/features/talkshow/application/talkshow_controller.dart';
import 'package:autocut/features/talkshow/application/talkshow_settings.dart';
import 'package:autocut/features/talkshow/domain/live_date.dart';
import 'package:autocut/features/talkshow/domain/session.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'talkshow_harness.dart';

Future<TalkRig> _analysed({Directory? root}) async {
  final rig = await TalkRig.create(root: root);
  await rig.lives.addFiles([rig.file('03142027_203015.mp4')]);
  rig.lives.start(rig.live.id);
  await rig.until(() => rig.live.status == SessionStatus.ready);
  rig.c.listen(reviewControllerProvider(rig.live.id), (_, _) {});
  return rig;
}

void main() {
  test('one live per file, the same file once, no sound refused', () async {
    final rig = await TalkRig.create();
    final a = rig.file('20270314.mp4');
    rig.engine.registerMedia('D:/Lives/mute.mp4', {
      'locator': 'D:/Lives/mute.mp4',
      'fingerprint': 'mute',
      'audio': null,
    });
    final r = await rig.lives.addFiles([a, 'D:/Lives/mute.mp4']);
    expect(r.added, hasLength(1));
    expect(r.failed.single.$1, 'mute.mp4');
    expect(r.failed.single.$2.message, 'no_audio');
    expect(rig.live.date.code, '03142027');
    final again = await rig.lives.addFiles([a]);
    expect(again.known, [rig.live.id]);
    expect(rig.state.sessions, hasLength(1));
  });

  test('over four hours is not analysed', () async {
    final rig = await TalkRig.create();
    await rig.lives.addFiles([
      rig.file('a.mp4', length: const Duration(hours: 4)),
      rig.file('b.mp4', length: const Duration(hours: 4, seconds: 1)),
    ]);
    final [b, a] = rig.state.sessions;
    expect((a.tooLong, b.tooLong), (false, true));
    rig.lives.start(b.id);
    expect(rig.state[b.id]!.status, SessionStatus.waiting);
    final checks = await rig.c.read(preflightProvider(b.id).future);
    expect(
      checks.where((c) => c.level == CheckLevel.block).single.kind,
      CheckKind.tooLong,
    );
  });

  test('one after the other; the order and a cancel', () async {
    final rig = await TalkRig.create();
    await rig.lives.addFiles([
      for (final n in ['a', 'b', 'c']) rig.file('$n.mp4'),
    ]);
    final [c, b, a] = rig.state.sessions.map((s) => s.id).toList();
    rig.lives.startAll();
    expect(rig.state.run?.id, a);
    expect(rig.state.queue, [b, c]);
    rig.lives.runNext(c);
    expect(rig.state.queue, [c, b]);
    await rig.lives.cancel(b);
    expect(rig.state[b]!.status, SessionStatus.waiting);
    await rig.until(() => rig.state.run?.id == c);
    expect(rig.state[a]!.status, SessionStatus.ready);
    await rig.lives.cancel(c);
    await rig.until(() => rig.state.run == null);
    expect(rig.state[c]!.status, SessionStatus.waiting);
    expect(rig.shell.awake, [true, false]);
  });

  test('waits while speech is recognised for something else', () async {
    final rig = await TalkRig.create(retry: const Duration(milliseconds: 20));
    await rig.lives.addFiles([rig.file('a.mp4'), rig.file('b.mp4')]);
    // The engine is in use by an analysis that is not the queue's.
    final other = rig.engine.analyzeTalkshow(
      locator: 'D:/Lives/b.mp4',
      fingerprint: 'fp:b.mp4',
      durationFl: Flicks.fromSeconds(7200),
      names: const [],
    );
    final id = rig.state.sessions.last.id;
    rig.lives.start(id);
    await rig.until(() => rig.state[id]!.status == SessionStatus.queued);
    await other.result;
    await rig.until(() => rig.state[id]!.status == SessionStatus.ready);
  });

  test('a failure is told and can be tried again', () async {
    final rig = await TalkRig.create();
    await rig.lives.addFiles([rig.file('a.mp4')]);
    rig.fake.failWith = (AcError.io, 'read_failed');
    rig.lives.start(rig.live.id);
    await rig.until(() => rig.live.status == SessionStatus.failed);
    expect(rig.live.error, 'read_failed');
    expect(rig.state.news, rig.live.id);
    rig.fake.failWith = null;
    rig.lives.start(rig.live.id);
    await rig.until(() => rig.live.status == SessionStatus.ready);
    expect(rig.live.error, isNull);
  });

  test('without speech, without questions', () async {
    final rig = await TalkRig.create();
    await rig.lives.addFiles([rig.file('a.mp4'), rig.file('b.mp4')]);
    final [b, a] = rig.state.sessions.map((s) => s.id).toList();
    rig.fake.noSpeech = true;
    rig.lives.start(a);
    await rig.until(() => rig.state[a]!.status == SessionStatus.noSpeech);
    rig.fake
      ..noSpeech = false
      ..noQuestions = true;
    rig.lives.start(b);
    await rig.until(() => rig.state[b]!.status == SessionStatus.noQuestions);
    // The whole source as a project, without highlights.
    final r = await rig.lives.makeProjects(b, source: true);
    expect(r.error, isNull);
    expect(rig.state[b]!.source, isNotNull);
  });

  test('closed in the middle: goes on when asked, changes are kept', () async {
    final root = makeTempRoot();
    final rig = await _analysed(root: root);
    rig.edit.setTitle('q_1020', 'Của tôi');
    await rig.lives.addFiles([rig.file('b.mp4')]);
    rig.lives.start(rig.live.id);
    rig.c.dispose();

    final next = await TalkRig.create(root: root);
    expect(next.state.sessions, hasLength(2));
    expect(next.live.status, SessionStatus.interrupted);
    final old = next.state.sessions.last;
    expect(old.status, SessionStatus.ready);
    expect(old.review!['q_1020']!.title, 'Của tôi');
    next.lives.start(next.live.id);
    await next.until(() => next.live.status == SessionStatus.ready);
  });

  group('review', () {
    test('undo takes back one thing at a time', () async {
      final rig = await _analysed();
      final e = rig.edit..open('q_1020');
      final from = rig.current.startFl;
      e.nudge(-10);
      expect(rig.current.startFl, from - Flicks.perSecond ~/ 100);
      e
        ..beginGesture()
        ..moveEdge('q_1020', ClipEdge.start, from - Flicks.perSecond)
        ..moveEdge('q_1020', ClipEdge.start, from - 2 * Flicks.perSecond)
        ..endGesture();
      e.undo();
      expect(rig.current.startFl, from - Flicks.perSecond ~/ 100);
      e.undo();
      expect(rig.current.startFl, from);
      expect(rig.review.canUndo, isFalse);
      e.redo();
      expect(rig.current.startFl, from - Flicks.perSecond ~/ 100);
    });

    test('a clip by hand from I and O; rules again keep it', () async {
      final rig = await _analysed();
      final e = rig.edit
        ..open(null)
        ..setPlayhead(Flicks.fromSeconds(5000));
      expect(e.mark(ClipEdge.start), isNull);
      e.setPlayhead(Flicks.fromSeconds(5040));
      final id = e.mark(ClipEdge.end)!;
      expect(rig.review.review[id]!.manual, isTrue);
      expect(rig.review.review[id]!.span.lengthFl, Flicks.fromSeconds(40));
      e.setTitle('q_1020', 'Của tôi');
      await e.rerun(keepEdits: true);
      expect(rig.review.review[id], isNotNull);
      expect(rig.review.review['q_1020']!.title, 'Của tôi');
      await e.rerun(keepEdits: false);
      expect(rig.review.review[id], isNotNull);
      expect(rig.review.review['q_1020']!.title, isNot('Của tôi'));
      // One step.
      e.undo();
      expect(rig.review.review['q_1020']!.title, 'Của tôi');
    });

    test('names and rules reach the engine', () async {
      final rig = await _analysed();
      rig.c
          .read(talkshowSettingsProvider.notifier)
          .save(
            const TalkshowSettings(
              ruleChanges: {'maxSec': 60},
              names: [
                TalkshowName('BeeBo', ['Bi Bô']),
              ],
            ),
          );
      await rig.edit.rerun(keepEdits: true);
      expect(
        rig.review.review.clips.where((c) => c.title.contains('BeeBo')),
        isNotEmpty,
      );
      expect(
        rig.review.review['q_1020']!.flags,
        contains(TalkshowFlags.overLong),
      );
    });

    test('the analysis was cleared', () async {
      final rig = await _analysed();
      rig.fake.analysed.clear();
      await expectLater(
        rig.edit.rerun(keepEdits: true),
        throwsA(
          isA<EngineException>().having(
            (e) => e.message,
            'message',
            'not_analyzed',
          ),
        ),
      );
    });

    test('the preview project is hidden and plays without the cuts', () async {
      final rig = await _analysed();
      final id = rig.live.id;
      final provider = reviewPlayerProvider(id);
      rig.c.listen(provider, (_, _) {});
      rig.edit.open('q_1120');
      rig.c.read(provider.notifier).show(PlayerMode.highlight, rig.current);
      await rig.until(() => rig.c.read(provider).pieces.isNotEmpty);
      final p = rig.c.read(provider);
      expect(p.pieces, hasLength(3));
      expect(
        p.lengthFl,
        closeTo(rig.current.durationFl, Flicks.perSecond ~/ 5),
      );
      final cut = rig.current.cuts.first;
      expect(sourceAt(p.pieces, lineAt(p.pieces, cut.startFl)), cut.endFl);
      await rig.c.read(projectsControllerProvider.notifier).refresh();
      expect(await rig.c.read(projectsControllerProvider.future), isEmpty);
    });
  });

  group('projects', () {
    test('both, with the names, the day and what to scan', () async {
      final rig = await _analysed();
      final r = await rig.lives.makeProjects(
        rig.live.id,
        highlight: true,
        long: true,
      );
      expect(r.error, isNull);
      expect(r.highlight!.name, '03142027Talkshow');
      expect(r.long!.name, '03142027Talkshow_Full');
      expect(r.clips, rig.live.review!.selected.length);
      expect(rig.live.status, SessionStatus.created);
      expect(rig.c.read(pendingScansProvider), {r.highlight!.folder});
      final [hl, long] = rig.fake.builds
          .where((b) => b['mode'] != 'source')
          .toList();
      expect((hl['mode'], long['mode']), ('highlight', 'long'));
      expect(hl['liveDate'], '2027-03-14');
      expect(hl['captions'], isTrue);
      expect((hl['crop']! as Map)['w'], lessThan(1));
      expect(long['captions'], isFalse);
      expect(
        [for (final c in long['clips']! as List) (c as Map)['startFl']],
        [for (final s in rig.live.review!.longRanges) s.startFl],
      );
      final list = await rig.c.read(projectsControllerProvider.future);
      expect(list.map((p) => p.name).toSet(), {
        '03142027Talkshow',
        '03142027Talkshow_Full',
      });
      expect(jsonEncode(rig.fake.builds), isNot(contains('score')));

      // Making them again never writes over the ones that are there.
      final again = await rig.lives.makeProjects(rig.live.id, highlight: true);
      expect(again.highlight!.name, '03142027Talkshow (2)');
      expect(again.renamed, [('03142027Talkshow', '03142027Talkshow (2)')]);
    });

    test('one fails: the other stays, nothing half made is left', () async {
      final rig = await _analysed();
      rig.fake.buildErrors['long'] = AcError.io;
      final r = await rig.lives.makeProjects(
        rig.live.id,
        highlight: true,
        long: true,
      );
      expect(r.highlight, isNotNull);
      expect(r.long, isNull);
      expect(r.error?.error, AcError.io);
      final list = await rig.c.read(projectsControllerProvider.future);
      expect(list.map((p) => p.name), ['03142027Talkshow']);
    });

    test('a clip without a title is told by its code', () async {
      final rig = await _analysed();
      final first = rig.live.review!.selected.first;
      rig.edit.setTitle(first.id, '');
      final r = await rig.lives.makeProjects(rig.live.id, highlight: true);
      expect(r.untitled, ['HL01']);
    });

    test('deleting a live leaves its projects', () async {
      final rig = await _analysed();
      final id = rig.live.id;
      await rig.lives.makeProjects(id, highlight: true);
      await rig.lives.delete(id);
      expect(rig.state.sessions, isEmpty);
      expect(Directory('${rig.talkshowDir}/$id').existsSync(), isFalse);
      expect(await rig.c.read(projectsControllerProvider.future), hasLength(1));
    });
  });

  test('an older engine says so', () async {
    final rig = await TalkRig.create();
    rig.fake.available = false;
    await rig.lives.addFiles([rig.file('a.mp4')]);
    final checks = await rig.c.read(preflightProvider(rig.live.id).future);
    expect(checks.single.kind, CheckKind.engine);
    rig.lives.start(rig.live.id);
    await rig.until(() => rig.live.status == SessionStatus.failed);
    expect(rig.live.error, 'not_implemented');
  });

  test('the day can be typed', () async {
    final rig = await TalkRig.create();
    await rig.lives.addFiles([rig.file('a.mp4')]);
    rig.lives.setDate(rig.live.id, LiveDate.parseTyped('3/15/2027')!);
    expect(storeOf(rig.root).load().$1.single.date.code, '03152027');
  });
}
