// "Thu âm" (F-020, m2-inspector.html S6/P6): subpage of the right panel on
// computers, sheet on phones, plus what it draws over the rest of the editor.

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/inspector_ui.dart';
import '../../editor/application/playback_controller.dart';
import '../../editor/domain/timeline_geometry.dart';
import '../../editor/domain/timeline_model.dart';
import '../../media/presentation/media_panel.dart' show formatDuration;
import '../application/voice_controller.dart';

/// Opens the microphone page of the system settings; null where the app
/// cannot do that.
final openMicSettingsProvider = Provider<Future<void> Function()?>((_) {
  if (Platform.isWindows) {
    return () =>
        Process.start('explorer.exe', ['ms-settings:privacy-microphone']);
  }
  if (Platform.isMacOS) {
    return () => Process.start('open', [
      'x-apple.systempreferences:com.apple.preference.security'
          '?Privacy_Microphone',
    ]);
  }
  return null;
});

/// "04:55".
String _length(int fl) => formatDuration(Flicks.toSeconds(fl)).padLeft(5, '0');

/// "00:12,4".
String _tenths(BuildContext context, int fl) {
  final tenths = Flicks.toSeconds(fl) * 10 ~/ 1;
  final s = tenths ~/ 10;
  String two(int v) => '$v'.padLeft(2, '0');
  final comma = Localizations.localeOf(context).languageCode == 'vi';
  return '${two(s ~/ 60)}:${two(s % 60)}${comma ? ',' : '.'}${tenths % 10}';
}

/// "Thu âm 1", "Thu âm 2"…: the first one that is free.
String nextVoiceName(AppLocalizations l, Set<String> taken) {
  final names = {for (final t in taken) t.replaceFirst(RegExp(r'\.\w+$'), '')};
  var n = 1;
  while (names.contains(l.voiceClipName('$n'))) {
    n++;
  }
  return l.voiceClipName('$n');
}

/// Selects the new clip and shows its volume.
Future<void> finishVoice(WidgetRef ref, String projectId) async {
  final take = ref.read(voiceProvider(projectId)).take;
  final ui = ref.read(inspectorUiProvider(projectId).notifier);
  ref.read(playbackControllerProvider(projectId).notifier).pause();
  if (take != null) {
    ref.read(editorControllerProvider(projectId).notifier).select({
      take.clipId,
    });
    ui.open('audio', InspectorTab.audio);
  }
  ui.closeVoice();
}

/// Keys while the page is open (F-020 6). While counting down or recording
/// no other key does anything.
KeyEventResult onVoiceKey(
  WidgetRef ref,
  String projectId,
  KeyEvent e, {
  required bool typing,
}) {
  final phase = ref.read(voiceProvider(projectId)).phase;
  final voice = ref.read(voiceProvider(projectId).notifier);
  final locked = phase.locks;
  if (typing && !locked) return KeyEventResult.ignored;
  final keys = HardwareKeyboard.instance;
  final plain =
      !keys.isControlPressed && !keys.isMetaPressed && !keys.isAltPressed;
  final k = e.logicalKey;
  if (e is KeyDownEvent && plain) {
    if (k == LogicalKeyboardKey.keyV && keys.isShiftPressed) {
      voice.toggle();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.space && phase == VoicePhase.recording) {
      voice.stop();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.escape) {
      switch (phase) {
        case VoicePhase.counting:
          voice.cancelCountdown();
        case VoicePhase.recording:
          voice.stop();
        case VoicePhase.saving:
          break;
        default:
          ref.read(inspectorUiProvider(projectId).notifier).closeVoice();
      }
      return KeyEventResult.handled;
    }
    if ((k == LogicalKeyboardKey.enter ||
            k == LogicalKeyboardKey.numpadEnter) &&
        !locked &&
        ref.read(voiceProvider(projectId)).take != null) {
      finishVoice(ref, projectId);
      return KeyEventResult.handled;
    }
  }
  return locked ? KeyEventResult.handled : KeyEventResult.ignored;
}

class VoicePage extends ConsumerWidget {
  const VoicePage({
    super.key,
    required this.projectId,
    required this.state,
    this.compact = false,
  });

  final String projectId;
  final EditorState state;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final v = ref.watch(voiceProvider(projectId));
    final voice = ref.read(voiceProvider(projectId).notifier);
    final locked = v.phase.locks;
    final end = state.timeline.mainEndFl;
    final note = t.text.caption.copyWith(color: t.colors.text3);
    final full = VoiceController.tracksFull(state);
    final at = locked ? v.startFl + v.elapsedFl : state.playheadFl;
    final free = v.freeBytes;
    final notice = v.notice == null ? null : _notice(l, v);

    return Column(
      key: const ValueKey('voice-page'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('voice-back'),
            onPressed: locked
                ? null
                : ref.read(inspectorUiProvider(projectId).notifier).closeVoice,
            icon: const Icon(Icons.chevron_left, size: 18),
            label: Text(l.voiceTitle, style: t.text.titleS),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(t.panelPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (free != null && free < VoiceController.lowDiskBytes)
                  _Box(
                    key: const ValueKey('voice-low-disk'),
                    color: t.colors.warning,
                    text: l.voiceLowDisk(
                      '${free ~/ (1024 * 1024)}',
                      '${free ~/ VoiceController.bytesPerMinute}',
                    ),
                  ),
                if (v.phase == VoicePhase.failed)
                  _Problem(projectId: projectId, state: v)
                else ...[
                  _MicSelect(state: v, onSelect: voice.selectDevice),
                  const SizedBox(height: AcSpace.s3),
                  VoiceMeter(state: v),
                  if (v.input?.bluetooth ?? false)
                    Padding(
                      padding: const EdgeInsets.only(top: AcSpace.s2),
                      child: Text(
                        l.voiceBluetooth,
                        key: const ValueKey('voice-bluetooth'),
                        style: t.text.caption.copyWith(color: t.colors.info),
                      ),
                    ),
                  const SizedBox(height: AcSpace.s4),
                  if (full && !locked)
                    _Box(
                      key: const ValueKey('voice-tracks-full'),
                      color: t.colors.warning,
                      text: l.errMusicTracks,
                    ),
                  if (compact)
                    _phoneControls(context, l, t, v, voice, full)
                  else
                    ..._deskControls(context, l, t, v, voice, full),
                  if (v.phase == VoicePhase.counting)
                    Padding(
                      padding: const EdgeInsets.only(top: AcSpace.s2),
                      child: Text(
                        l.voiceCounting,
                        textAlign: TextAlign.center,
                        style: note,
                      ),
                    ),
                ],
                const SizedBox(height: AcSpace.s3),
                if (end == 0)
                  Text(
                    l.voiceNoClips,
                    key: const ValueKey('voice-no-clips'),
                    style: note,
                  )
                else if (at >= end)
                  Text(
                    l.voicePastEnd,
                    key: const ValueKey('voice-past-end'),
                    style: t.text.caption.copyWith(color: t.colors.warning),
                  ),
                if (notice != null)
                  _Box(
                    key: const ValueKey('voice-notice'),
                    color: v.notice == VoiceNotice.maxLength
                        ? t.colors.info
                        : t.colors.warning,
                    text: notice,
                  ),
                if (v.take case final take? when !locked) ...[
                  const SizedBox(height: AcSpace.s3),
                  Text(
                    l.voiceDone(take.name, _length(take.durationFl)),
                    key: const ValueKey('voice-take'),
                    style: t.text.bodyS,
                  ),
                  const SizedBox(height: AcSpace.s2),
                  Wrap(
                    spacing: AcSpace.s3,
                    runSpacing: AcSpace.s2,
                    children: [
                      OutlinedButton.icon(
                        key: const ValueKey('voice-listen'),
                        onPressed: voice.listen,
                        icon: const Icon(Icons.play_arrow, size: 16),
                        label: Text(l.voiceListen),
                      ),
                      OutlinedButton(
                        key: const ValueKey('voice-redo'),
                        onPressed: voice.redo,
                        child: Text(l.voiceRedo),
                      ),
                      FilledButton(
                        key: const ValueKey('voice-finish'),
                        onPressed: () => finishVoice(ref, projectId),
                        child: Text(l.voiceFinish),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String _notice(AppLocalizations l, VoiceState v) =>
      switch (v.notice!) {
        VoiceNotice.tooShort => l.voiceTooShort,
        VoiceNotice.silent => l.voiceSilent,
        VoiceNotice.maxLength => l.voiceStopMax,
        VoiceNotice.micLost => l.voiceStopMic(_length(v.noticeAtFl)),
        VoiceNotice.diskFull => l.voiceStopDisk,
        VoiceNotice.writeError => l.voiceStopWrite,
        VoiceNotice.interrupted => l.voiceStopInterrupted,
      };

  List<Widget> _deskControls(
    BuildContext context,
    AppLocalizations l,
    AcTokens t,
    VoiceState v,
    VoiceController voice,
    bool full,
  ) {
    final locked = v.phase.locks;
    Widget toggle(
      String key,
      String label,
      bool value,
      ValueChanged<bool> onChanged,
    ) => MergeSemantics(
      child: Row(
        children: [
          Expanded(child: Text(label, style: t.text.bodyS)),
          Switch(
            key: ValueKey(key),
            value: value,
            onChanged: locked ? null : onChanged,
          ),
        ],
      ),
    );
    return [
      toggle('voice-count-in', l.voiceCountIn, v.countIn, voice.setCountIn),
      toggle('voice-hear', l.voiceHear, v.hearProject, voice.setHearProject),
      const SizedBox(height: AcSpace.s4),
      if (v.phase == VoicePhase.recording || v.phase == VoicePhase.saving) ...[
        Text(
          '● ${l.voiceRecording(_tenths(context, v.elapsedFl))}',
          key: const ValueKey('voice-elapsed'),
          textAlign: TextAlign.center,
          style: t.text.titleS.copyWith(color: t.colors.danger),
        ),
        const SizedBox(height: AcSpace.s3),
        FilledButton.icon(
          key: const ValueKey('voice-stop'),
          onPressed: v.phase == VoicePhase.recording ? voice.stop : null,
          icon: const Icon(Icons.stop, size: 18),
          label: Text('${l.voiceStop}  Space'),
        ),
      ] else if (v.phase == VoicePhase.counting)
        OutlinedButton(
          key: const ValueKey('voice-cancel'),
          onPressed: voice.cancelCountdown,
          child: Text(l.voiceCancel),
        )
      else
        FilledButton.icon(
          key: const ValueKey('voice-record'),
          style: FilledButton.styleFrom(
            backgroundColor: t.colors.danger,
            foregroundColor: Colors.white,
          ),
          onPressed: v.phase == VoicePhase.ready && !full ? voice.record : null,
          icon: const Icon(Icons.fiber_manual_record, size: 16),
          label: Text(
            v.take != null
                ? l.voiceRecordAgain
                : l.voiceRecordAt(
                    formatTimecode(
                      Flicks.toSeconds(state.playheadFl),
                      state.timeline.fps,
                    ),
                  ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ];
  }

  Widget _phoneControls(
    BuildContext context,
    AppLocalizations l,
    AcTokens t,
    VoiceState v,
    VoiceController voice,
    bool full,
  ) {
    final locked = v.phase.locks;
    final recording = v.phase == VoicePhase.recording;
    Widget side(
      String key,
      IconData icon,
      String label,
      bool on,
      ValueChanged<bool> onChanged,
    ) => Expanded(
      child: Semantics(
        toggled: on,
        child: InkWell(
          key: ValueKey(key),
          onTap: locked ? null : () => onChanged(!on),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AcSpace.s2),
            child: Column(
              children: [
                Icon(icon, color: on ? t.colors.accent : t.colors.text3),
                Text(
                  '$label · ${on ? l.voiceOn : l.voiceOff}',
                  textAlign: TextAlign.center,
                  style: t.text.caption.copyWith(color: t.colors.text2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final label = locked ? l.voiceStop : l.voiceRecord;
    final onPressed = switch (v.phase) {
      VoicePhase.recording => voice.stop,
      VoicePhase.counting => voice.cancelCountdown,
      VoicePhase.ready when !full => voice.record,
      _ => null,
    };
    return Column(
      children: [
        if (recording || v.phase == VoicePhase.saving)
          Text(
            '● ${l.voiceRecording(_tenths(context, v.elapsedFl))}',
            key: const ValueKey('voice-elapsed'),
            style: t.text.titleS.copyWith(color: t.colors.danger),
          ),
        Row(
          children: [
            side(
              'voice-count-in',
              Icons.timer_3,
              l.voiceCountShort,
              v.countIn,
              voice.setCountIn,
            ),
            Semantics(
              button: true,
              label: label,
              child: SizedBox.square(
                dimension: 64,
                child: FilledButton(
                  key: ValueKey(switch (v.phase) {
                    VoicePhase.recording => 'voice-stop',
                    VoicePhase.counting => 'voice-cancel',
                    _ => 'voice-record',
                  }),
                  style: FilledButton.styleFrom(
                    shape: const CircleBorder(),
                    padding: EdgeInsets.zero,
                    backgroundColor: t.colors.danger,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: onPressed,
                  child: Icon(
                    v.phase.locks ? Icons.stop : Icons.fiber_manual_record,
                    size: 32,
                  ),
                ),
              ),
            ),
            side(
              'voice-hear',
              Icons.headphones,
              l.voiceHearShort,
              v.hearProject,
              voice.setHearProject,
            ),
          ],
        ),
      ],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({super.key, required this.color, required this.text, this.child});

  final Color color;
  final String text;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: AcSpace.s2),
    padding: const EdgeInsets.all(AcSpace.s3),
    decoration: BoxDecoration(
      border: Border.all(color: color),
      borderRadius: BorderRadius.circular(AcRadius.sm),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text, style: context.ac.text.bodyS),
        ?child,
      ],
    ),
  );
}

class _Problem extends ConsumerWidget {
  const _Problem({required this.projectId, required this.state});

  final String projectId;
  final VoiceState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final problem = state.problem ?? VoiceProblem.other;
    final open = ref.watch(openMicSettingsProvider);
    final denied = problem == VoiceProblem.denied;
    return _Box(
      key: ValueKey('voice-problem-${problem.name}'),
      color: denied ? t.colors.danger : t.colors.warning,
      text: switch (problem) {
        VoiceProblem.denied => l.voiceDenied,
        VoiceProblem.noMic => l.voiceNoMic,
        VoiceProblem.busy => l.voiceMicBusy,
        VoiceProblem.unsupported => l.voiceUnsupported,
        VoiceProblem.other => l.voiceOpenFailed,
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (denied)
            Text(switch (defaultTargetPlatform) {
              TargetPlatform.windows => l.voiceDeniedWindows,
              TargetPlatform.macOS => l.voiceDeniedMac,
              TargetPlatform.iOS => l.voiceDeniedIos,
              _ => l.voiceDeniedOther,
            }, style: t.text.caption.copyWith(color: t.colors.text2)),
          Wrap(
            spacing: AcSpace.s3,
            children: [
              if (denied && open != null)
                TextButton(
                  key: const ValueKey('voice-open-settings'),
                  onPressed: open,
                  child: Text(l.voiceOpenSettings),
                ),
              if (problem != VoiceProblem.noMic &&
                  problem != VoiceProblem.unsupported)
                TextButton(
                  key: const ValueKey('voice-retry'),
                  onPressed: ref.read(voiceProvider(projectId).notifier).retry,
                  child: Text(l.retry),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MicSelect extends StatelessWidget {
  const _MicSelect({required this.state, required this.onSelect});

  final VoiceState state;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    return Row(
      children: [
        Text(l.voiceMic, style: t.text.bodyS),
        const SizedBox(width: AcSpace.s3),
        Expanded(
          child: DropdownButton<String>(
            key: const ValueKey('voice-mic'),
            isExpanded: true,
            value: state.inputs.any((i) => i.id == state.deviceId)
                ? state.deviceId
                : '',
            onChanged: state.phase.locks
                ? null
                : (id) {
                    if (id != null) onSelect(id);
                  },
            items: [
              for (final (id, name) in [
                ('', l.voiceSystemMic),
                for (final i in state.inputs)
                  if (i.id.isNotEmpty) (i.id, i.name),
              ])
                DropdownMenuItem(
                  value: id,
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.text.bodyS,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// −60 to 0 dBFS with the peak of the last second, and what it means.
class VoiceMeter extends StatelessWidget {
  const VoiceMeter({super.key, required this.state});

  final VoiceState state;

  static double _part(double db) => 1 + db / -VoiceState.silenceDb;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final text = state.tooLoud
        ? l.voiceLevelHigh
        : state.peakDb <= -40
        ? l.voiceLevelTry
        : l.voiceLevelOk;
    final color = state.tooLoud
        ? t.colors.danger
        : state.peakDb > -6
        ? t.colors.warning
        : t.colors.success;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: l.voiceLevel,
          value: text,
          child: SizedBox(
            height: 10,
            child: CustomPaint(
              key: const ValueKey('voice-meter'),
              painter: _MeterPainter(
                level: _part(state.levelDb),
                peak: _part(state.peakDb),
                color: color,
                back: t.colors.surface3,
                mark: t.colors.text1,
              ),
            ),
          ),
        ),
        const SizedBox(height: AcSpace.s1),
        Text(
          text,
          key: const ValueKey('voice-level-text'),
          style: t.text.caption.copyWith(
            color: state.tooLoud ? t.colors.danger : t.colors.text2,
          ),
        ),
      ],
    );
  }
}

class _MeterPainter extends CustomPainter {
  const _MeterPainter({
    required this.level,
    required this.peak,
    required this.color,
    required this.back,
    required this.mark,
  });

  final double level;
  final double peak;
  final Color color;
  final Color back;
  final Color mark;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(3),
    );
    canvas
      ..clipRRect(r)
      ..drawRect(Offset.zero & size, Paint()..color = back)
      ..drawRect(
        Rect.fromLTWH(0, 0, size.width * level, size.height),
        Paint()..color = color,
      );
    if (peak > 0) {
      canvas.drawRect(
        Rect.fromLTWH(math.max(0, size.width * peak - 2), 0, 2, size.height),
        Paint()..color = mark,
      );
    }
  }

  @override
  bool shouldRepaint(_MeterPainter old) =>
      old.level != level || old.peak != peak || old.color != color;
}

/// Over the preview: the countdown, and the frame while recording.
class VoicePreviewOverlay extends ConsumerWidget {
  const VoicePreviewOverlay({
    super.key,
    required this.projectId,
    required this.child,
  });

  final String projectId;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final v = ref.watch(voiceProvider(projectId));
    final recording = v.phase == VoicePhase.recording;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (v.phase == VoicePhase.counting)
          IgnorePointer(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: 0.5),
              child: Center(
                child: Text(
                  '${v.countdown}',
                  key: const ValueKey('voice-countdown'),
                  style: const TextStyle(
                    fontSize: 96,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        if (recording)
          IgnorePointer(
            child: Container(
              key: const ValueKey('voice-recording-frame'),
              alignment: Alignment.topLeft,
              padding: const EdgeInsets.all(AcSpace.s3),
              decoration: BoxDecoration(
                border: Border.all(color: t.colors.danger, width: 2),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AcSpace.s3,
                  vertical: AcSpace.s1,
                ),
                decoration: BoxDecoration(
                  color: t.colors.danger,
                  borderRadius: BorderRadius.circular(AcRadius.sm),
                ),
                child: Text(
                  '● ${l.voiceRecording(_tenths(context, v.elapsedFl))}',
                  style: t.text.caption.copyWith(color: Colors.white),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Holds back clicks on [child] while counting down or recording.
class VoiceShield extends ConsumerWidget {
  const VoiceShield({super.key, required this.projectId, required this.child});

  final String projectId;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locked = ref.watch(
      voiceProvider(projectId).select((v) => v.phase.locks),
    );
    return GestureDetector(
      behavior: locked ? HitTestBehavior.opaque : HitTestBehavior.deferToChild,
      onTap: locked
          ? () => ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(AppLocalizations.of(context).voiceBusyEditing),
                ),
              )
          : null,
      child: AbsorbPointer(absorbing: locked, child: child),
    );
  }
}

/// The clip that grows on the timeline while recording.
class VoiceGrowingClip extends ConsumerWidget {
  const VoiceGrowingClip({
    super.key,
    required this.projectId,
    required this.timeline,
    required this.layout,
    required this.viewport,
    required this.height,
  });

  final String projectId;
  final TimelineModel timeline;
  final TrackLayout layout;
  final TimelineViewport viewport;

  /// Of an audio track.
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.ac;
    final v = ref.watch(voiceProvider(projectId));
    if (v.phase != VoicePhase.recording && v.phase != VoicePhase.saving) {
      return const SizedBox.shrink();
    }
    // The first audio track with room; else where a new one will be.
    final lane = layout.lanes
        .where(
          (l) =>
              l.track.kind == TrackKind.audio &&
              l.track.clips.every((c) => c.endFl <= v.startFl),
        )
        .firstOrNull;
    final top = (lane?.top ?? layout.contentHeight) - viewport.scrollY;
    final left = viewport.xOf(v.startFl);
    return Stack(
      children: [
        Positioned(
          left: left,
          top: top + 1,
          width: math.max(2, viewport.widthOf(v.elapsedFl)),
          height: height - 3,
          child: IgnorePointer(
            child: Container(
              key: const ValueKey('voice-growing-clip'),
              clipBehavior: Clip.hardEdge,
              padding: const EdgeInsets.only(left: 4, top: 2),
              decoration: BoxDecoration(
                color: t.colors.danger.withValues(alpha: 0.35),
                border: Border.all(color: t.colors.danger),
                borderRadius: BorderRadius.circular(AcRadius.xs),
              ),
              child: Text(
                '● ${AppLocalizations.of(context).voiceTitle}',
                maxLines: 1,
                overflow: TextOverflow.clip,
                softWrap: false,
                style: t.text.caption,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Recordings that never reached the timeline (the app ended unexpectedly).
class LostRecordingsNotice extends ConsumerWidget {
  const LostRecordingsNotice({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lost = ref.watch(voiceProvider(projectId).select((v) => v.lost));
    if (lost.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final voice = ref.read(voiceProvider(projectId).notifier);
    final r = lost.first;
    return Container(
      key: const ValueKey('voice-lost'),
      color: t.colors.surface2,
      padding: const EdgeInsets.symmetric(horizontal: AcSpace.s4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AcSpace.s3,
        children: [
          Text(l.voiceLost(_length(r.durationFl)), style: t.text.bodyS),
          TextButton(
            key: const ValueKey('voice-lost-add'),
            onPressed: () => voice.addLost(r),
            child: Text(l.voiceLostAdd),
          ),
          TextButton(
            key: const ValueKey('voice-lost-drop'),
            onPressed: () => voice.dropLost(r),
            child: Text(l.voiceLostDrop),
          ),
        ],
      ),
    );
  }
}
