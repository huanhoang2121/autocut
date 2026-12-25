// Role tag of audio clips and the "Nhạc nền" group of the Audio tab
// (F-018, m2-inspector.html S4/P4).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/inspector_ui.dart';
import '../../editor/domain/timeline_model.dart';
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../../music_region/application/region_edit.dart';
import '../../music_region/domain/music_region.dart';
import '../application/music_edit.dart';
import '../application/music_library.dart';
import '../domain/song_loop.dart';
import 'music_panel.dart';

String roleName(AppLocalizations l, AudioRole r) => switch (r) {
  AudioRole.music => l.roleMusic,
  AudioRole.voice => l.roleVoice,
  AudioRole.other => l.roleOther,
};

class AudioRoleSelect extends ConsumerWidget {
  const AudioRoleSelect({
    super.key,
    required this.projectId,
    required this.clips,
  });

  final String projectId;

  /// Audio clips only.
  final List<TimelineClip> clips;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final role = clips.every((c) => c.role == clips.first.role)
        ? clips.first.role
        : null;
    return PopupMenuButton<AudioRole>(
      key: const ValueKey('audio-role'),
      tooltip: l.roleTooltip,
      initialValue: role,
      onSelected: (r) => ref
          .read(editorControllerProvider(projectId).notifier)
          .setRole([for (final c in clips) c.id], r),
      itemBuilder: (_) => [
        for (final r in AudioRole.values)
          PopupMenuItem(
            value: r,
            child: Text(
              '${r.glyph}  ${roleName(l, r)}',
              key: ValueKey('audio-role-${r.name}'),
            ),
          ),
        PopupMenuItem(
          enabled: false,
          child: Text(
            l.roleNote,
            style: t.text.caption.copyWith(color: t.colors.text3),
          ),
        ),
      ],
      child: Container(
        constraints: BoxConstraints(
          minHeight: t.mobile ? AcLayout.mobileTouchTarget : 24,
        ),
        padding: const EdgeInsets.symmetric(horizontal: AcSpace.s3),
        decoration: BoxDecoration(
          color: t.colors.surface3,
          borderRadius: BorderRadius.circular(AcRadius.sm),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              role == null ? '—' : '${role.glyph} ${roleName(l, role)}',
              style: t.text.caption.copyWith(color: t.colors.text1),
            ),
            Icon(Icons.arrow_drop_down, size: 16, color: t.colors.text2),
          ],
        ),
      ),
    );
  }
}

/// Four one-click volumes for the whole clip.
class MusicLevels extends ConsumerStatefulWidget {
  const MusicLevels({super.key, required this.projectId, required this.clips});

  final String projectId;
  final List<TimelineClip> clips;

  @override
  ConsumerState<MusicLevels> createState() => _MusicLevelsState();
}

class _MusicLevelsState extends ConsumerState<MusicLevels> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final note = t.text.caption.copyWith(color: t.colors.text3);
    final added = ref.watch(
      inspectorUiProvider(widget.projectId).select((u) => u.addedMusic),
    );
    final hint = widget.clips.every((c) => added.contains(c.id));
    if (hint && !_shown) {
      _shown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Scrollable.ensureVisible(context, alignment: 0.2);
      });
    }
    Widget level(double v, String Function(String) label, String name) {
      final on = widget.clips.every((c) => (c.volume - v).abs() < 0.005);
      final style = OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: AcSpace.s2),
        minimumSize: Size(0, t.mobile ? AcLayout.mobileTouchTarget : 32),
        backgroundColor: on ? t.colors.accentSoft : null,
        side: BorderSide(color: on ? t.colors.accent : t.colors.border),
      );
      return Expanded(
        child: Semantics(
          selected: on,
          child: OutlinedButton(
            key: ValueKey('music-level-$name'),
            style: style,
            onPressed: () {
              ref
                  .read(inspectorUiProvider(widget.projectId).notifier)
                  .musicLevelChosen();
              ref
                  .read(editorControllerProvider(widget.projectId).notifier)
                  .setVolume([for (final c in widget.clips) c.id], v);
            },
            child: Text(
              label('${(v * 100).round()}'),
              textAlign: TextAlign.center,
              style: t.text.caption.copyWith(color: t.colors.text1),
            ),
          ),
        ),
      );
    }

    return Column(
      key: const ValueKey('music-levels'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.musicLevels, style: t.text.label),
        const SizedBox(height: AcSpace.s2),
        Row(
          children: [
            level(1, l.levelMusicOnly, 'music'),
            const SizedBox(width: AcSpace.s2),
            level(0.7, l.levelNoSpeech, 'no-speech'),
          ],
        ),
        const SizedBox(height: AcSpace.s2),
        Row(
          children: [
            level(0.2, l.levelUnderVoice, 'voice'),
            const SizedBox(width: AcSpace.s2),
            level(0.15, l.levelKeepOriginal, 'original'),
          ],
        ),
        if (hint)
          Padding(
            padding: const EdgeInsets.only(top: AcSpace.s2),
            child: Text(
              l.musicVoiceHint,
              key: const ValueKey('music-voice-hint'),
              style: t.text.caption.copyWith(color: t.colors.info),
            ),
          ),
        const SizedBox(height: AcSpace.s2),
        Text(l.musicLevelsNote, style: note),
        const SizedBox(height: AcSpace.s4),
      ],
    );
  }
}

/// Fit to the end and replace, for one music clip.
class MusicClipGroup extends ConsumerWidget {
  const MusicClipGroup({
    super.key,
    required this.projectId,
    required this.clip,
    required this.timeline,
  });

  final String projectId;
  final TimelineClip clip;
  final TimelineModel timeline;

  Future<void> _fit(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final missing = await MusicEdit(ref, projectId).fitEnd(clip.id);
    if (missing == null || missing < timeline.frameFl || !context.mounted) {
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            l.musicFitShort(
              formatDecimal(context, Flicks.toSeconds(missing), 1),
            ),
          ),
        ),
      );
  }

  void _replace(BuildContext context, WidgetRef ref) {
    ref
        .read(inspectorUiProvider(projectId).notifier)
        .openMusic(replaceClipId: clip.id);
    if (!AcWindowClass.of(MediaQuery.sizeOf(context).width).isDesktopLayout) {
      showMusicSheet(context, projectId);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final end = timeline.mainEndFl;
    final off = end == 0 ? 0 : clip.endFl - end;
    // Only the last song has to reach the end.
    // Music put into a region ends with it (F-055), not with the video.
    final region = timeline.musicById(clip.id);
    final short =
        region == null &&
        off < -timeline.frameFl &&
        timeline.lastMusic?.id == clip.id;
    final long = off > timeline.frameFl;
    final seconds = formatDecimal(context, Flicks.toSeconds(off.abs()), 1);
    final banned = ref.watch(
      musicLibraryProvider.select(
        (v) => v.value?.isBanned(clip.fingerprint) ?? false,
      ),
    );
    Widget box(String text, Color color, String key) => Container(
      key: ValueKey(key),
      margin: const EdgeInsets.only(bottom: AcSpace.s3),
      padding: const EdgeInsets.all(AcSpace.s3),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(AcRadius.sm),
      ),
      child: Text(text, style: t.text.bodyS),
    );
    return Column(
      key: const ValueKey('music-group'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.musicGroup, style: t.text.label),
        const SizedBox(height: AcSpace.s2),
        if (banned) box(l.musicClipBanned, t.colors.danger, 'music-banned'),
        if (long)
          box(l.musicLonger(seconds), t.colors.warning, 'music-longer')
        else if (short)
          box(l.musicShorter(seconds), t.colors.warning, 'music-shorter'),
        Wrap(
          spacing: AcSpace.s3,
          runSpacing: AcSpace.s2,
          children: [
            OutlinedButton(
              key: const ValueKey('music-fit'),
              onPressed: (long && clip.startFl < end) || short
                  ? () => _fit(context, ref)
                  : null,
              child: Text(l.musicFit),
            ),
            OutlinedButton(
              key: const ValueKey('music-replace'),
              onPressed: () => _replace(context, ref),
              child: Text(l.musicReplace),
            ),
          ],
        ),
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            key: const ValueKey('music-loop'),
            dense: !t.mobile,
            contentPadding: EdgeInsets.zero,
            value: clip.loop,
            // Said by the engine too; here it is seen before trying.
            onChanged: !clip.loop && clip.srcDurationFl < minLoopFl
                ? null
                : (v) => ref
                      .read(regionEditorProvider(projectId))
                      .setLoop(clip.id, loop: v),
            title: Text(
              region == null ? l.musicLoop : l.mregLoop,
              style: t.text.bodyS,
            ),
            subtitle: !clip.loop && clip.srcDurationFl < minLoopFl
                ? Text(
                    l.errTooShortToLoop,
                    style: t.text.caption.copyWith(color: t.colors.text3),
                  )
                : null,
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                l.musicScenes,
                style: t.text.bodyS.copyWith(color: t.colors.text3),
              ),
            ),
            Text(
              l.musicScenesSoon,
              style: t.text.caption.copyWith(color: t.colors.text3),
            ),
          ],
        ),
        const SizedBox(height: AcSpace.s4),
      ],
    );
  }
}
