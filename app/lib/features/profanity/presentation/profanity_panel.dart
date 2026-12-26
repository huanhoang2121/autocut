// "Từ cấm" panel (F-053, flow F-053-tat-tieng-tu-tuc): scan, review what was
// found, mute, and the muted places of the project.

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../captions/application/captions_controller.dart';
import '../../captions/presentation/caption_actions.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../../music_region/application/region_edit.dart';
import '../../music_region/application/region_ui.dart';
import '../../music_region/domain/music_region.dart';
import '../../music_region/presentation/region_actions.dart';
import '../../talkshow/application/shared_mutes.dart';
import '../../talkshow/presentation/shared_mutes_notice.dart';
import '../application/profanity_controller.dart';
import '../domain/mute_region.dart';
import 'profanity_actions.dart';

String soundName(AppLocalizations l, String id) => switch (id) {
  'horn' => l.soundHorn,
  'duck' => l.soundDuck,
  'boing' => l.soundBoing,
  'beep' => l.soundBeep,
  _ => l.soundPiu,
};

String styleName(AppLocalizations l, MuteStyle s) => switch (s.mode) {
  'mute' => l.muteSilence,
  'reduce' => l.mutePercent('${s.percent.round()}'),
  _ => soundName(l, s.sound),
};

/// A click adds to the selected regions.
bool _adding() {
  final keys = HardwareKeyboard.instance;
  return keys.isControlPressed || keys.isMetaPressed || keys.isShiftPressed;
}

class ProfanityPanel extends ConsumerWidget {
  const ProfanityPanel({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final provider = editorControllerProvider(projectId);
    // Not the whole state: it changes on every frame while playing.
    final timeline = ref.watch(provider.select((s) => s.value?.timeline));
    final scan = ref.watch(scanProvider(projectId));
    if (timeline == null) return const SizedBox.shrink();
    final act = ProfanityActions(context, ref, projectId);
    final ctl = ref.read(scanProvider(projectId).notifier);
    final edit = ref.read(muteEditorProvider(projectId));
    final editor = ref.read(provider.notifier);
    final found = timeline.pending(scan.found ?? const []);
    final chosen = found.where(scan.checked.contains).length;
    final mutes = timeline.mutes;
    final filter = ref.watch(
      regionUiProvider(projectId).select((u) => u.filter),
    );
    final regions = ref.read(regionUiProvider(projectId).notifier);
    // Counts and the menu above stay those of the words.
    final listed = switch (filter) {
      RegionFilter.words => mutes,
      RegionFilter.music => timeline.musicRegions,
      RegionFilter.all => timeline.allRegions,
    };
    final shared = ref.watch(
      missingMutesProvider(projectId).select((x) => x.length),
    );
    final selected = ref.watch(
      regionUiProvider(projectId).select((u) => u.selected),
    );
    final asr = asrProblem(l, ref.watch(asrInfoProvider).value);
    final hint = t.text.bodyS.copyWith(color: t.colors.text2);
    int line(BadWord m) {
      final c = timeline.clipById(m.clipId)!;
      return c.lineAt(m.srcStartFl);
    }

    void jump(int fl, String clipId) => editor
      ..select({clipId})
      ..setPlayhead(fl);

    return AcPanel(
      key: const ValueKey('profanity-panel'),
      border: const AcBorderSides(right: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AcSpace.s4,
              AcSpace.s3,
              AcSpace.s2,
              AcSpace.s2,
            ),
            child: Row(
              children: [
                Expanded(child: Text(l.railBannedWords, style: t.text.titleS)),
                PopupMenuButton<void>(
                  key: const ValueKey('profanity-menu'),
                  iconSize: t.iconSize,
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      key: const ValueKey('profanity-words'),
                      onTap: act.editWords,
                      child: Text(l.badList),
                    ),
                    if (shared > 0)
                      PopupMenuItem(
                        key: const ValueKey('profanity-shared'),
                        onTap: () => applySharedMutes(context, ref, projectId),
                        child: Text(l.tsSharedMenu(shared)),
                      ),
                    PopupMenuItem(
                      key: const ValueKey('profanity-restyle'),
                      enabled: mutes.isNotEmpty,
                      onTap: act.restyleAll,
                      child: Text(l.muteRestyle),
                    ),
                    PopupMenuItem(
                      key: const ValueKey('profanity-remove-all'),
                      enabled: mutes.isNotEmpty,
                      onTap: () => act.removeAll(mutes.length),
                      child: Text(l.muteRemoveAll),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              key: const ValueKey('profanity-list'),
              padding: const EdgeInsets.symmetric(horizontal: AcSpace.s4),
              children: [
                Wrap(
                  spacing: AcSpace.s2,
                  runSpacing: AcSpace.s2,
                  children: [
                    Tooltip(
                      message: AcKbd.format(
                        'Mod+Shift+B',
                        defaultTargetPlatform,
                      ),
                      child: FilledButton(
                        key: const ValueKey('profanity-scan'),
                        onPressed: scan.job.running || asr != null
                            ? null
                            : act.scan,
                        child: Text(l.badScan),
                      ),
                    ),
                    Tooltip(
                      message: AcKbd.format('M', defaultTargetPlatform),
                      child: OutlinedButton(
                        key: const ValueKey('profanity-here'),
                        onPressed: act.muteHere,
                        child: Text(l.badMuteHere),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AcSpace.s3),
                if (asr != null)
                  Text(asr, style: hint.copyWith(color: t.colors.warning))
                else if (scan.job.running)
                  _Progress(job: scan.job, onCancel: ctl.cancel)
                else if (scan.found == null)
                  Text(l.badIntro, style: hint)
                else if (found.isEmpty && mutes.isEmpty)
                  Text(l.badNone, style: hint),
                for (final (a, b) in scan.heavy)
                  Padding(
                    padding: const EdgeInsets.only(top: AcSpace.s3),
                    child: InkWell(
                      onTap: () => editor.setPlayhead(a),
                      child: Text(
                        l.badHeavy('${captionTime(a)}–${captionTime(b)}'),
                        style: hint.copyWith(color: t.colors.warning),
                      ),
                    ),
                  ),
                if (found.isNotEmpty) ...[
                  _Header(
                    l.badPending('${found.length}'),
                    trailing: TextButton(
                      key: const ValueKey('profanity-all'),
                      onPressed: () => ctl.checkAll(on: chosen < found.length),
                      child: Text(
                        chosen < found.length ? l.badAll : l.badNoneChecked,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: AcSpace.s2),
                    child: FilledButton(
                      key: const ValueKey('profanity-apply'),
                      onPressed: chosen == 0 ? null : act.apply,
                      child: Text(l.badApply('$chosen')),
                    ),
                  ),
                  for (final (i, m) in found.indexed)
                    _Row(
                      key: ValueKey('found-$i'),
                      leading: Checkbox(
                        key: ValueKey('found-check-$i'),
                        value: scan.checked.contains(m),
                        onChanged: (v) => ctl.check(m, on: v ?? false),
                      ),
                      time: line(m),
                      note: switch (m.reason) {
                        'risky' => l.badRisky,
                        'literal' => l.badLiteral,
                        _ when m.skipped => l.badSkipped,
                        _ when m.estimated => l.badEstimated,
                        _ => m.hinted ? l.badHinted : null,
                      },
                      text: TextSpan(
                        children: [
                          TextSpan(text: '${m.before} '),
                          TextSpan(
                            text: m.text,
                            style: TextStyle(
                              color: t.colors.danger,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          TextSpan(text: ' ${m.after}'),
                        ],
                      ),
                      onTap: () => jump(line(m), m.clipId),
                      onListen: () => edit.listen(
                        line(m),
                        line(m) + m.srcEndFl - m.srcStartFl,
                      ),
                    ),
                ],
                // Below what a scan found, which must be seen first.
                const SizedBox(height: AcSpace.s3),
                const _StyleEditor(),
                _Header(l.mutesTitle('${listed.length}')),
                Wrap(
                  spacing: AcSpace.s2,
                  children: [
                    for (final (f, label) in [
                      (RegionFilter.all, l.mregFilterAll),
                      (RegionFilter.words, l.railBannedWords),
                      (RegionFilter.music, l.mregMusic),
                    ])
                      ChoiceChip(
                        key: ValueKey('region-filter-${f.name}'),
                        showCheckmark: false,
                        label: Text(label),
                        selected: filter == f,
                        onSelected: (_) => regions.setFilter(f),
                      ),
                  ],
                ),
                const SizedBox(height: AcSpace.s2),
                if (listed.isEmpty)
                  Text(
                    filter == RegionFilter.music ? l.mregEmpty : l.badEmptyHint,
                    style: hint,
                  )
                else
                  for (final m in listed)
                    if (m.region.isMusic)
                      _MusicRow(
                        key: ValueKey('music-region-${m.region.id}'),
                        region: m,
                        music: timeline.musicOf(m),
                        selected: selected.contains(m.ref),
                        onTap: () {
                          if (_adding()) {
                            regions.toggle(m.ref);
                            return;
                          }
                          regions.select({m.ref});
                          editor.setPlayhead(m.startFl);
                        },
                        onListen: () => ref
                            .read(regionEditorProvider(projectId))
                            .listen(m.startFl, m.endFl),
                      )
                    else
                      _Row(
                        key: ValueKey('mute-${m.region.id}'),
                        time: m.startFl,
                        note: m.region.estimated ? l.badEstimated : null,
                        text: TextSpan(
                          text:
                              '${m.region.label.isEmpty ? l.muteByHand : m.region.label}'
                              ' → ${styleName(l, m.region.style)}',
                        ),
                        onTap: () => _adding()
                            ? regions.toggle(m.ref)
                            : jump(m.startFl, m.clip.id),
                        onListen: () => edit.listen(m.startFl, m.endFl),
                        menu: [
                          PopupMenuItem(
                            key: const ValueKey('mute-left'),
                            onTap: () => act.extend(m, right: false),
                            child: Text(l.muteLeft),
                          ),
                          PopupMenuItem(
                            key: const ValueKey('mute-right'),
                            onTap: () => act.extend(m, right: true),
                            child: Text(l.muteRight),
                          ),
                          PopupMenuItem(
                            key: const ValueKey('mute-to-music'),
                            onTap: () {
                              regions.select({m.ref});
                              RegionActions(
                                context,
                                ref,
                                projectId,
                              ).update([m], {'purpose': 'music'});
                            },
                            child: Text(l.mregToMusic),
                          ),
                          PopupMenuItem(
                            key: const ValueKey('mute-remove'),
                            onTap: () => act.remove(m),
                            child: Text(l.muteRemove),
                          ),
                        ],
                      ),
                const SizedBox(height: AcSpace.s4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A music region in the list (F-055).
class _MusicRow extends StatelessWidget {
  const _MusicRow({
    super.key,
    required this.region,
    required this.music,
    required this.selected,
    required this.onTap,
    required this.onListen,
  });

  final TimelineMute region;
  final RegionMusic? music;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onListen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final m = music;
    return Material(
      color: selected ? t.colors.accentSoft : Colors.transparent,
      child: _Row(
        leading: Padding(
          padding: const EdgeInsets.only(right: AcSpace.s2),
          child: Icon(Icons.music_note, size: 16, color: t.colors.regionMusic),
        ),
        time: region.startFl,
        note: m?.drift ?? false ? l.mregDrift : null,
        text: TextSpan(
          text: [
            '${formatDecimal(context, Flicks.toSeconds(region.durationFl), 1)} s',
            styleName(l, region.region.style),
            if (m != null) '⇄ ${m.clip.name}',
          ].join(' · '),
        ),
        onTap: onTap,
        onListen: onListen,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text, {this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AcSpace.s4, bottom: AcSpace.s2),
    child: Row(
      children: [
        Expanded(child: Text(text, style: context.ac.text.label)),
        ?trailing,
      ],
    ),
  );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.job, required this.onCancel});

  final CaptionJob job;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Row(
      key: const ValueKey('profanity-progress'),
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AcSpace.s2,
            children: [
              Text(
                job.loading
                    ? l.badLoading
                    : l.badRunning('${(job.progress * 100).floor()}%'),
                style: t.text.bodyS.copyWith(color: t.colors.text2),
              ),
              LinearProgressIndicator(value: job.loading ? null : job.progress),
            ],
          ),
        ),
        TextButton(
          key: const ValueKey('profanity-cancel'),
          onPressed: onCancel,
          child: Text(l.cancel),
        ),
      ],
    );
  }
}

/// How the next muted words sound.
class _StyleEditor extends ConsumerWidget {
  const _StyleEditor();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(muteStyleProvider);
    final set = ref.read(muteStyleProvider.notifier).set;
    final reduce = s.mode == 'reduce';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AcSpace.s2,
      children: [
        Text(l.muteStyle, style: t.text.label),
        Wrap(
          spacing: AcSpace.s2,
          runSpacing: AcSpace.s2,
          children: [
            for (final (mode, name) in [
              ('sound', l.muteSound),
              ('mute', l.muteSilence),
              ('reduce', l.muteReduce),
            ])
              ChoiceChip(
                key: ValueKey('mute-mode-$mode'),
                label: Text(name),
                selected: s.mode == mode,
                onSelected: (_) => set(s.copyWith(mode: mode)),
              ),
          ],
        ),
        if (s.mode == 'sound')
          Wrap(
            spacing: AcSpace.s2,
            runSpacing: AcSpace.s2,
            children: [
              for (final id in MuteStyle.sounds)
                ChoiceChip(
                  key: ValueKey('mute-sound-$id'),
                  label: Text(soundName(l, id)),
                  selected: s.sound == id,
                  onSelected: (_) => set(s.copyWith(sound: id)),
                ),
            ],
          ),
        if (s.mode != 'mute')
          Row(
            children: [
              SizedBox(
                width: 92,
                child: Text(
                  reduce
                      ? l.mutePercent('${s.percent.round()}')
                      : l.muteLevel('${s.levelDb.round()}'),
                  style: t.text.bodyS,
                ),
              ),
              Expanded(
                child: Slider(
                  key: const ValueKey('mute-level'),
                  value: reduce ? s.percent : s.levelDb,
                  min: reduce ? 0 : -40,
                  max: reduce ? 50 : -6,
                  divisions: reduce ? 50 : 34,
                  onChanged: (v) => set(
                    reduce ? s.copyWith(percent: v) : s.copyWith(levelDb: v),
                  ),
                ),
              ),
            ],
          ),
        Text(
          l.muteWholeSound,
          style: t.text.caption.copyWith(color: t.colors.text3),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    this.leading,
    required this.time,
    required this.text,
    required this.onTap,
    required this.onListen,
    this.note,
    this.menu,
  });

  final Widget? leading;
  final int time;
  final InlineSpan text;
  final String? note;
  final VoidCallback onTap;
  final VoidCallback onListen;
  final List<PopupMenuEntry<void>>? menu;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Row(
      children: [
        ?leading,
        Expanded(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AcSpace.s2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text.rich(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.text.body,
                  ),
                  Text(
                    note == null
                        ? captionTime(time)
                        : '${captionTime(time)} · $note',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.text.caption.copyWith(
                      color: note == null ? t.colors.text3 : t.colors.warning,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AcIconButton(
          icon: Icons.play_arrow,
          tooltip: l.badListen,
          onPressed: onListen,
        ),
        if (menu case final items?)
          PopupMenuButton<void>(
            iconSize: t.iconSize,
            itemBuilder: (_) => items,
          ),
      ],
    );
  }
}
