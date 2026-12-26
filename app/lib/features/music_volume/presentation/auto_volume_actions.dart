// What the switch, the panel, the timeline and the menus do about automatic
// music volume (F-071): questions before, messages after.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/timeline_model.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../application/auto_volume.dart';
import '../domain/volume_points.dart';

String sceneName(AppLocalizations l, SceneKind k, VolumeMode mode) =>
    switch (k) {
      SceneKind.speech => l.avolKindSpeech,
      SceneKind.broll =>
        mode == VolumeMode.voice ? l.avolKindQuiet : l.avolKindBroll,
      SceneKind.timelapse => l.avolKindTimelapse,
      SceneKind.teaser => l.avolKindTeaser,
      SceneKind.montage => l.avolKindMontage,
      SceneKind.magic => l.avolKindMagic,
      SceneKind.film => l.avolKindFilm,
    };

/// "0,2", "0,15".
String levelText(BuildContext context, double v) {
  final two = formatDecimal(context, v, 2);
  return two.endsWith('0') ? two.substring(0, two.length - 1) : two;
}

/// "−14 dB".
String dbText(BuildContext context, double gain) {
  final db = gainToDb(gain);
  if (db == null) return AppLocalizations.of(context).avolSilent;
  final n = db.round();
  return '${n < 0
      ? '−'
      : n > 0
      ? '+'
      : ''}${n.abs()} dB';
}

/// Names of clips that could not be listened to; null = all were.
String? unheardText(
  AppLocalizations l,
  TimelineModel timeline,
  List<({String clipId, String reason})> unheard,
) {
  if (unheard.isEmpty) return null;
  final names = {
    for (final u in unheard) timeline.clipById(u.clipId)?.name ?? u.clipId,
  };
  return l.avolUnheard(
    unheard.length,
    [...names.take(3), if (names.length > 3) '…'].join(', '),
  );
}

class AutoVolumeActions {
  AutoVolumeActions(this.context, this.ref, this.projectId);

  final BuildContext context;
  final WidgetRef ref;
  final String projectId;

  AppLocalizations get _l => AppLocalizations.of(context);
  AutoVolumeController get _c =>
      ref.read(autoVolumeProvider(projectId).notifier);

  void _say(String text, {bool undo = false}) {
    final editor = ref.read(editorControllerProvider(projectId).notifier);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('avol-message'),
          content: Text(text),
          persist: false,
          action: undo
              ? SnackBarAction(label: _l.undoAction, onPressed: editor.undo)
              : null,
        ),
      );
  }

  /// Finds the scenes and sets the points of [clipIds] (null = all music).
  Future<void> apply(VolumeMode mode, {List<String>? clipIds}) async {
    if (ref.read(autoVolumeProvider(projectId)).applying) return;
    final s = ref.read(editorControllerProvider(projectId)).value;
    if (s == null) return;
    final clips = clipIds == null
        ? s.timeline.musicClips.toList()
        : [for (final id in clipIds) ?s.timeline.clipById(id)];

    // Only the first time (F-018 8).
    final first = [
      for (final c in clips)
        if (c.volumeKf == null && (c.volume - 1).abs() > 0.005) c,
    ];
    var reset = false;
    if (first.isNotEmpty) {
      final answer = await _askReset(first);
      if (answer == null || !context.mounted) return;
      reset = answer;
    }
    final mine = clips.fold(0, (n, c) => n + (c.volumeKf?.userPoints ?? 0));
    String? keep;
    if (mine > 0) {
      keep = await _askKeep(mine);
      if (keep == null || !context.mounted) return;
    }
    while (true) {
      try {
        final r = await _c.apply(
          mode: mode,
          clipIds: clipIds,
          resetVolume: reset,
          userPoints: keep,
        );
        if (r != null && context.mounted) _report(r);
        return;
      } on EngineException catch (e) {
        if (!context.mounted) return;
        // Points changed by hand while the engine was listening.
        if (e.message == 'user_points_exist' && keep == null) {
          keep = await _askKeep(e.data?['userPoints'] as int? ?? 1);
          if (keep == null || !context.mounted) return;
          continue;
        }
        return _say(engineErrorText(_l, e));
      }
    }
  }

  void _report(AutoVolumeResult r) => _say(
    [
      if (r.noSpeech) _l.avolNoSpeech,
      _l.avolDone(r.points),
      if (ref.read(editorControllerProvider(projectId)).value case final s?)
        ?unheardText(_l, s.timeline, r.unheard),
      if (r.kept > 0) _l.avolKept(r.kept),
      if (r.skipped > 0) _l.avolSkipped(r.skipped),
      if (r.clamped) _l.avolClamped,
    ].join(' · '),
    undo: true,
  );

  Future<void> clear(List<String> clipIds) async {
    if (await _c.clear(clipIds) && context.mounted) {
      _say(_l.avolCleared, undo: true);
    }
  }

  /// The switch "Giảm nhạc khi có giọng".
  Future<void> setVoice(TimelineClip clip, {required bool on}) =>
      on ? apply(VolumeMode.voice, clipIds: [clip.id]) : clear([clip.id]);

  Future<bool?> _askReset(List<TimelineClip> clips) {
    final percents = {for (final c in clips) (c.volume * 100).round()};
    final percent = percents.join(' / ');
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('avol-reset-dialog'),
        title: Text(_l.avolResetTitle),
        content: Text(_l.avolResetBody(percent)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(_l.cancel),
          ),
          OutlinedButton(
            key: const ValueKey('avol-reset-no'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_l.avolResetNo(percent)),
          ),
          FilledButton(
            key: const ValueKey('avol-reset-yes'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(_l.avolResetYes),
          ),
        ],
      ),
    );
  }

  Future<String?> _askKeep(int count) => showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('avol-keep-dialog'),
      title: Text(_l.avolKeepTitle),
      content: Text(_l.avolKeepBody(count)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_l.cancel),
        ),
        OutlinedButton(
          key: const ValueKey('avol-overwrite'),
          onPressed: () => Navigator.of(context).pop('overwrite'),
          child: Text(_l.avolOverwrite),
        ),
        FilledButton(
          key: const ValueKey('avol-keep'),
          autofocus: true,
          onPressed: () => Navigator.of(context).pop('keep'),
          child: Text(_l.avolKeep),
        ),
      ],
    ),
  );

  /// Right-click or long press on a point.
  Future<void> pointMenu(
    TimelineClip clip,
    VolumePoint p,
    RelativeRect position,
  ) async {
    _c.selectPoint(clip.id, p.id);
    final level = _c.sceneLevel(clip, p);
    PopupMenuItem<String> item(String v, String text) => PopupMenuItem(
      value: v,
      height: 36,
      child: Text(text, key: ValueKey('avol-point-$v')),
    );
    final action = await showMenu<String>(
      context: context,
      position: position,
      items: [
        item('delete', _l.avolPointDelete),
        item('level', _l.avolPointSet),
        if (level != null) item('scene', _l.avolPointScene),
      ],
    );
    switch (action) {
      case 'delete':
        _c
          ..selectPoint(clip.id, p.id)
          ..deletePoint();
      case 'level':
        _c.editLevel();
      case 'scene':
        await _c.updatePoint(clip.id, p.id, gain: level);
    }
  }
}
