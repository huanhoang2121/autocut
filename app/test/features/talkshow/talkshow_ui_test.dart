// Screens of the automatic talkshow (F-063) at the three layouts of the flow
// (§7), with its empty and error states (§5) and its keys (§6).

import 'dart:io';

import 'package:autocut/core/engine/engine_api.dart';
import 'package:autocut/core/router/app_router.dart';
import 'package:autocut/features/profanity/application/profanity_controller.dart';
import 'package:autocut/features/talkshow/application/review_controller.dart';
import 'package:autocut/features/talkshow/application/review_player.dart';
import 'package:autocut/features/talkshow/application/talkshow_settings.dart';
import 'package:autocut/features/talkshow/domain/live_date.dart';
import 'package:autocut/features/talkshow/domain/session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';
import 'talkshow_harness.dart';

const _sizes = [Size(1440, 900), Size(1100, 760), Size(700, 760)];

String _allText(WidgetTester t) =>
    t.widgetList<Text>(find.byType(Text)).map((x) => x.data ?? '').join('\n');

void main() {
  group('ways in', () {
    testWidgets('the entry on the start page opens the lives', (tester) async {
      final rig = await TalkRig.pump(tester);
      await rig.tap('home-talkshow');
      expect(rig.key('ts-pick'), findsOneWidget);
      rig.picker.next = [rig.file('live_03142027.mp4')];
      await rig.tap('ts-pick');
      await rig.pumpUntil(() => rig.state.sessions.isNotEmpty);
      expect(find.text('live_03142027.mp4'), findsWidgets);
      await rig.tap('ts-start');
      await rig.pumpUntil(() => rig.live.status == SessionStatus.ready);
      await rig.tap('ts-review');
      expect(rig.key('rv-create'), findsOneWidget);
      await rig.close();
    });

    testWidgets('a phone says where it can be done', (tester) async {
      final rig = await TalkRig.pump(
        tester,
        size: const Size(390, 844),
        desktop: false,
      );
      const why = 'Tự dựng talkshow chỉ có trên máy tính (Windows, macOS)';
      rig.go(AppRoutes.talkshow);
      await rig.settle();
      expect(find.textContaining(why), findsOneWidget);
      expect(rig.key('ts-pick'), findsNothing);
      await rig.close();
    });

    testWidgets('a tablet shows the entry switched off, with the reason', (
      tester,
    ) async {
      final rig = await TalkRig.pump(
        tester,
        size: const Size(1200, 800),
        desktop: false,
      );
      expect(rig.key('home-talkshow'), findsOneWidget);
      expect(
        find.byTooltip(
          'Tự dựng talkshow chỉ có trên máy tính (Windows, macOS)',
        ),
        findsWidgets,
      );
      await tester.tap(rig.key('home-talkshow'), warnIfMissed: false);
      await rig.settle();
      expect(rig.key('ts-pick'), findsNothing);
      await rig.close();
    });
  });

  group('setting up', () {
    for (final size in _sizes) {
      testWidgets('lives and one of them at ${size.width}', (tester) async {
        final rig = await TalkRig.pump(tester);
        await rig.add([
          rig.file('live_03142027.mp4'),
          rig.file('long.mp4', length: const Duration(hours: 4, minutes: 5)),
        ]);
        rig.go(AppRoutes.talkshow);
        await rig.settle();
        await rig.resize(size);
        final [long, live] = rig.state.sessions;
        await rig.choose(long.id);
        expect(
          find.text(
            'Nguồn dài 4:05:00 — tự dựng hỗ trợ tối đa 4 giờ. Hãy cắt nguồn '
            'thành các phần ≤ 4 giờ rồi chạy từng phần.',
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<ButtonStyleButton>(
                find.descendant(
                  of: rig.key('ts-start'),
                  matching: find.bySubtype<ButtonStyleButton>(),
                  matchRoot: true,
                ),
              )
              .onPressed,
          isNull,
        );
        await rig.choose(live.id);
        await rig.tap('ts-start');
        await rig.pumpUntil(
          () => rig.state[live.id]!.status == SessionStatus.ready,
        );
        expect(rig.key('ts-review'), findsOneWidget);
        await rig.close();
      });
    }

    testWidgets('the day is typed, a wrong one is not taken', (tester) async {
      final rig = await TalkRig.pump(tester);
      await rig.add([rig.file('live_03142027.mp4')]);
      rig.go(AppRoutes.talkshow);
      await rig.settle();
      await tester.enterText(rig.key('ts-date'), '14/03/2027');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await rig.settle();
      expect(rig.live.date.code, '03142027');
      await tester.enterText(rig.key('ts-date'), '03/16/2027');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await rig.settle();
      expect(rig.live.date.code, '03162027');
      expect(rig.live.date.source, LiveDateSource.user);
      await rig.close();
    });

    testWidgets('it goes on in the background and says when it is done', (
      tester,
    ) async {
      final rig = await TalkRig.pump(tester);
      await rig.add([rig.file('live_03142027.mp4')]);
      rig.go(AppRoutes.talkshow);
      await rig.settle();
      await rig.tap('ts-start');
      if (rig.live.status.running) await rig.tap('ts-background');
      rig.go(AppRoutes.home);
      await rig.pumpUntil(() => rig.live.status == SessionStatus.ready);
      expect(find.textContaining('03142027'), findsWidgets);
      await rig.close();
    });

    testWidgets('no speech model, an engine that is too old', (tester) async {
      final rig = await TalkRig.pump(tester);
      await rig.add([rig.file('a_03142027.mp4')]);
      rig.fake.modelMissing = true;
      rig.go(AppRoutes.talkshow);
      await rig.settle();
      expect(find.text('Chưa có mô hình nhận dạng tiếng Việt'), findsOneWidget);
      rig.fake.available = false;
      rig.go(AppRoutes.home);
      rig.c.invalidate(talkshowSupportProvider);
      await rig.settle();
      rig.go(AppRoutes.talkshow);
      await rig.settle();
      expect(find.text('Cần cập nhật app để tự dựng talkshow'), findsWidgets);
      expect(rig.key('ts-pick'), findsNothing);
      await rig.close();
    });

    testWidgets('no speech; no questions', (tester) async {
      final rig = await TalkRig.pump(tester);
      await rig.add([rig.file('a_03142027.mp4')]);
      rig.fake.noQuestions = true;
      rig.go(AppRoutes.talkshow);
      await rig.settle();
      await rig.tap('ts-start');
      await rig.pumpUntil(() => rig.live.status == SessionStatus.noQuestions);
      await rig.tap('ts-manual');
      expect(rig.key('rv-create'), findsOneWidget);
      // Making a clip by hand works all the same.
      await rig.tap('rv-manual');
      expect(rig.review.review.selected.single.manual, isTrue);
      await rig.close();
    });

    testWidgets('a damaged live can be removed, the others are there', (
      tester,
    ) async {
      final root = makeTempRoot();
      final dir = Directory('${storeOf(root).root}/t_broken')
        ..createSync(recursive: true);
      File('${dir.path}/session.json').writeAsStringSync('{');
      final rig = await TalkRig.pump(tester, root: root);
      await rig.add([rig.file('a_03142027.mp4')]);
      rig.go(AppRoutes.talkshow);
      await rig.settle();
      expect(rig.key('ts-live-${rig.live.id}'), findsOneWidget);
      expect(rig.key('ts-damaged-t_broken'), findsOneWidget);
      await rig.tap('ts-damaged-t_broken');
      await rig.tap('ts-damaged-delete');
      expect(dir.existsSync(), isTrue);
      await tester.tap(find.text('Xoá dữ liệu hỏng').last);
      await rig.settle();
      expect(dir.existsSync(), isFalse);
      expect(rig.state.sessions, hasLength(1));
      await rig.close();
    });

    testWidgets('rules are kept as changes of the default only', (
      tester,
    ) async {
      final rig = await TalkRig.pump(tester);
      await rig.add([rig.file('a_03142027.mp4')]);
      rig.go(AppRoutes.talkshow);
      await rig.settle();
      await rig.tap('ts-rules');
      final field = find.descendant(
        of: rig.key('rule-maxSec'),
        matching: find.byType(EditableText),
        matchRoot: true,
      );
      await tester.ensureVisible(field);
      await tester.enterText(field, '90');
      await rig.tap('rules-save');
      expect(
        (rig.c.read(talkshowSettingsProvider).ruleChanges['maxSec']! as num)
            .toDouble(),
        90,
      );
      expect(rig.c.read(talkshowSettingsProvider).ruleChanges, hasLength(1));
      await rig.close();
    });
  });

  group('review', () {
    for (final size in _sizes) {
      testWidgets('everything is there at ${size.width}', (tester) async {
        final rig = await TalkRig.pump(tester);
        await rig.openReview();
        await rig.resize(size);
        expect(rig.key('rv-overview'), findsOneWidget);
        expect(rig.key('rv-tier'), findsOneWidget);
        final narrow = size.width < 1024;
        expect(rig.key('rv-loupe-start'), findsOneWidget);
        expect(rig.key('rv-loupe-end'), narrow ? findsNothing : findsOneWidget);
        expect(rig.key('rv-detail'), narrow ? findsNothing : findsOneWidget);
        if (narrow) {
          await tester.tap(find.text('Chi tiết').first);
          await rig.settle();
          expect(rig.key('rv-detail'), findsOneWidget);
        }
        final text = _allText(tester).toLowerCase();
        expect(text, isNot(contains('điểm số')));
        expect(text, isNot(contains('score')));
        expect(text, isNot(contains('%')));
        await rig.close();
      });
    }

    testWidgets('too narrow to review', (tester) async {
      final rig = await TalkRig.pump(tester);
      await rig.openReview();
      await rig.resize(const Size(560, 760));
      expect(find.textContaining('Mở rộng cửa sổ để duyệt'), findsOneWidget);
      await rig.close();
    });

    testWidgets('lists, filters and choices', (tester) async {
      final rig = await TalkRig.pump(tester);
      await rig.openReview();
      final r = rig.review.review;
      expect(find.text('Đề xuất ${r.count(ProposalList.main)}'), findsWidgets);
      final first = r.selected.first.id;
      await rig.tap('rv-check-$first');
      expect(rig.review.review[first]!.selected, isFalse);
      await rig.tap('rv-undo');
      expect(rig.review.review[first]!.selected, isTrue);

      await rig.tap('rv-tab-dropped');
      final dropped = r.clips.firstWhere((c) => c.list == ProposalList.dropped);
      await rig.tap('rv-restore-${dropped.id}');
      expect(rig.review.review[dropped.id]!.list, ProposalList.main);

      await rig.tap('rv-tab-main');
      await rig.tap('rv-filter-flagged');
      expect(rig.key('rv-row-q_1020'), findsNothing);
      await rig.close();
    });

    testWidgets('keys', (tester) async {
      final rig = await TalkRig.pump(tester);
      await rig.openReview();
      rig.edit.open('q_1020');
      await rig.settle();
      await rig.press(LogicalKeyboardKey.arrowDown);
      expect(rig.review.currentId, 'q_1120');
      await rig.press(LogicalKeyboardKey.arrowUp);
      expect(rig.review.currentId, 'q_1020');
      expect(rig.current.seen, isTrue);

      await rig.press(LogicalKeyboardKey.keyX);
      expect(rig.current.selected, isFalse);
      await rig.press(LogicalKeyboardKey.keyZ, ctrl: true);
      expect(rig.current.selected, isTrue);
      await rig.press(LogicalKeyboardKey.keyZ, ctrl: true, shift: true);
      expect(rig.current.selected, isFalse);

      final start = rig.current.startFl;
      const ms = Flicks.perSecond ~/ 1000;
      await rig.press(LogicalKeyboardKey.arrowRight, alt: true);
      expect(rig.current.startFl, start + 10 * ms);
      await rig.press(LogicalKeyboardKey.arrowLeft, alt: true, shift: true);
      expect(rig.current.startFl, start - 40 * ms);
      await rig.press(LogicalKeyboardKey.keyE);
      expect(rig.review.edge, ClipEdge.end);

      final head = rig.review.playheadFl;
      await rig.press(LogicalKeyboardKey.arrowRight, shift: true);
      expect(rig.review.playheadFl, head + Flicks.perSecond);
      await rig.press(LogicalKeyboardKey.keyI);
      expect(
        (rig.current.startFl - rig.review.playheadFl).abs(),
        lessThan(Flicks.perSecond),
      );

      // Escape leaves the proposal; I and O then make one.
      await rig.press(LogicalKeyboardKey.escape);
      expect(rig.review.current, isNull);
      final n = rig.review.review.clips.length;
      rig.edit.setPlayhead(Flicks.fromSeconds(6000));
      await rig.press(LogicalKeyboardKey.keyI);
      rig.edit.setPlayhead(Flicks.fromSeconds(6030));
      await rig.press(LogicalKeyboardKey.keyO);
      expect(rig.review.review.clips, hasLength(n + 1));
      expect(rig.current.manual, isTrue);
      await rig.close();
    });

    testWidgets('typing in the title is one step and takes no keys', (
      tester,
    ) async {
      final rig = await TalkRig.pump(tester);
      await rig.openReview();
      rig.edit.open('q_1020');
      await rig.settle();
      final was = rig.current.title;
      await rig.press(LogicalKeyboardKey.f2);
      await tester.enterText(rig.key('rv-title'), 'Một');
      await tester.enterText(rig.key('rv-title'), 'Một câu khác');
      await rig.press(LogicalKeyboardKey.keyX);
      expect(rig.current.selected, isTrue);
      expect(rig.current.title, 'Một câu khác');
      await rig.press(LogicalKeyboardKey.escape);
      await rig.press(LogicalKeyboardKey.keyZ, ctrl: true);
      expect(rig.current.title, was);
      await rig.close();
    });

    testWidgets('a part is dragged and cut out, and put back', (tester) async {
      final rig = await TalkRig.pump(tester);
      await rig.openReview();
      rig.edit.open('q_1020');
      rig.c.read(reviewUiProvider(rig.live.id).notifier).fit(rig.current);
      await rig.settle();
      final box = tester.getRect(rig.key('rv-tier'));
      final length = rig.current.durationFl;
      await tester.dragFrom(
        Offset(box.left + box.width * 0.4, box.center.dy),
        Offset(box.width * 0.2, 0),
      );
      await rig.settle();
      expect(rig.key('rv-cut'), findsOneWidget);
      await rig.press(LogicalKeyboardKey.delete);
      expect(rig.current.cuts, hasLength(1));
      expect(rig.current.durationFl, lessThan(length));
      await rig.tap('rv-cut-remove-0');
      expect(rig.current.durationFl, length);
      await rig.close();
    });

    testWidgets('a word that is cut is told, with the way out', (tester) async {
      final rig = await TalkRig.pump(tester);
      await rig.openReview();
      rig.edit.open('q_1020');
      await rig.settle();
      // Into the middle of the first word of the question.
      final word = rig.current.question!.span.startFl;
      rig.edit.moveEdge('q_1020', ClipEdge.start, word + Flicks.perSecond ~/ 8);
      await rig.settle();
      expect(rig.key('rv-loupe-fix-start'), findsOneWidget);
      await rig.tap('rv-loupe-fix-start');
      expect(rig.current.startFl, lessThanOrEqualTo(word));
      expect(rig.key('rv-loupe-fix-start'), findsNothing);
      await rig.close();
    });

    testWidgets('plays over the cuts', (tester) async {
      final rig = await TalkRig.pump(tester);
      await rig.openReview();
      rig.edit.open('q_1120');
      await rig.settle();
      final player = reviewPlayerProvider(rig.live.id);
      await rig.pumpUntil(() => rig.c.read(player).pieces.length == 3);
      final cut = rig.current.cuts.first;
      rig.edit.setPlayhead(cut.startFl - Flicks.perSecond ~/ 4);
      rig.c.read(player.notifier).seek(rig.review.playheadFl);
      await rig.press(LogicalKeyboardKey.space);
      expect(rig.c.read(player).playing, isTrue);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 100));
      expect(rig.review.playheadFl, greaterThanOrEqualTo(cut.endFl));
      await rig.press(LogicalKeyboardKey.space);
      expect(rig.c.read(player).playing, isFalse);
      await rig.close();
    });

    testWidgets('rules again: what was changed stays unless said otherwise', (
      tester,
    ) async {
      final rig = await TalkRig.pump(tester);
      await rig.openReview();
      rig.edit.setTitle('q_1020', 'Của tôi');
      await rig.settle();
      await rig.tap('rv-rerun');
      await rig.tap('rerun-do');
      expect(rig.review.review['q_1020']!.title, 'Của tôi');
      await rig.tap('rv-rerun');
      await rig.tap('rerun-replace');
      await rig.tap('rerun-do');
      expect(rig.review.review['q_1020']!.title, isNot('Của tôi'));
      await rig.close();
    });

    testWidgets('the analysis was cleared: can be run again', (tester) async {
      final rig = await TalkRig.pump(tester);
      await rig.add([rig.file('a_03142027.mp4')]);
      rig.lives.start(rig.live.id);
      await rig.pumpUntil(() => rig.live.status == SessionStatus.ready);
      rig.fake.analysed.clear();
      rig.go(AppRoutes.talkshowReview(rig.live.id));
      await rig.settle();
      await rig.tap('rv-again');
      await rig.pumpUntil(() => rig.live.status == SessionStatus.ready);
      expect(rig.fake.analysed, isNotEmpty);
      await rig.close();
    });
  });

  group('projects', () {
    testWidgets('made, told, opened; swear words are looked for once', (
      tester,
    ) async {
      final rig = await TalkRig.pump(tester);
      await rig.openReview();
      await rig.press(LogicalKeyboardKey.enter, ctrl: true);
      expect(find.textContaining('03142027Talkshow_Full'), findsOneWidget);
      await rig.tap('create-do');
      await rig.pumpUntil(() => rig.key('done-open').evaluate().isNotEmpty);
      final folder = rig.live.highlight!.folder;
      expect(rig.c.read(pendingScansProvider), {folder});
      final before = rig.engine.asrRuns;
      await rig.tap('done-open');
      await rig.pumpUntil(() => rig.c.read(pendingScansProvider).isEmpty);
      expect(rig.engine.asrRuns, before + 1);
      final scan = rig.c.read(scanProvider(folder));
      expect(scan.job.running, isFalse);
      // Shown only: nothing was muted by itself.
      rig.go(AppRoutes.home);
      await rig.settle();
      rig.go(AppRoutes.editor(folder));
      await rig.settle();
      expect(rig.engine.asrRuns, before + 1);
      await rig.close();
    });

    testWidgets('only what was ticked; an error is told', (tester) async {
      final rig = await TalkRig.pump(tester);
      await rig.openReview();
      rig.fake.buildErrors['long'] = AcError.io;
      await rig.tap('rv-create');
      await rig.tap('create-highlight');
      await rig.tap('create-do');
      await rig.pumpUntil(() => find.text('Đóng').evaluate().isNotEmpty);
      expect(rig.live.highlight, isNull);
      expect(rig.live.long, isNull);
      await rig.close();
    });

    testWidgets('flagged ones that were not looked at are shown first', (
      tester,
    ) async {
      final rig = await TalkRig.pump(tester);
      await rig.openReview();
      expect(rig.review.review.unseenFlagged, isNotEmpty);
      final first = rig.review.review.unseenFlagged.first.id;
      await rig.tap('rv-create');
      await rig.tap('create-see');
      expect(rig.review.currentId, first);
      await rig.close();
    });
  });
}
