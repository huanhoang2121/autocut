// "Tạo nhạc nền" (F-081): describe the music, choose a kind and a length,
// wait, listen, add it. The work goes on when the window is closed.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/engine/engine_api.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../../music/application/audition_controller.dart';
import '../../music/application/music_library.dart';
import '../../music/domain/song.dart';
import '../application/music_gen_controller.dart';
import '../data/music_generator.dart';
import '../domain/music_request.dart';

String moodText(AppLocalizations l, MusicMood m) => switch (m) {
  MusicMood.travel => l.mgenTravel,
  MusicMood.chill => l.mgenChill,
  MusicMood.food => l.mgenFood,
  MusicMood.cinematic => l.mgenCinematic,
  MusicMood.review => l.mgenReview,
  MusicMood.calm => l.mgenCalm,
};

String lengthText(AppLocalizations l, int seconds) =>
    seconds < 60 ? l.mgenSeconds(seconds) : l.mgenMinutes(seconds ~/ 60);

String phaseText(AppLocalizations l, MusicGenState s) {
  final what = switch (s.phase) {
    GenPhase.compose => l.mgenCompose,
    GenPhase.sound => l.mgenSound,
    GenPhase.finish || null => l.mgenFinish,
  };
  final left = s.remaining(DateTime.now());
  if (left == null) return what;
  return '$what · ${left < 60 ? l.mgenLeftSeconds : l.mgenLeftMinutes((left / 60).ceil())}';
}

String errorText(AppLocalizations l, GenError e) => switch (e) {
  GenError.missing => l.mgenBlockMissing,
  GenError.memory => l.mgenErrorMemory,
  GenError.disk => l.mgenErrorDisk,
  GenError.failed => l.mgenErrorFailed,
};

/// The song to add to the project, or null.
Future<Song?> showMusicGenDialog(BuildContext context) =>
    showDialog<Song>(context: context, builder: (_) => const MusicGenDialog());

class MusicGenDialog extends ConsumerStatefulWidget {
  const MusicGenDialog({super.key});

  @override
  ConsumerState<MusicGenDialog> createState() => _MusicGenDialogState();
}

class _MusicGenDialogState extends ConsumerState<MusicGenDialog> {
  late final _text = TextEditingController(
    text: ref.read(musicGenProvider).request.text,
  );
  late final _audition = ref.read(auditionProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Both read providers, which is too late when the window goes away.
    _audition;
    _text;
  }

  @override
  void dispose() {
    _text.dispose();
    // Not while the tree is being taken down.
    Future.microtask(_audition.stop);
    super.dispose();
  }

  void _edit(MusicRequest Function(MusicRequest r) f) {
    final c = ref.read(musicGenProvider.notifier);
    c.edit(f(ref.read(musicGenProvider).request));
  }

  void _make() {
    final l = AppLocalizations.of(context);
    final r = ref.read(musicGenProvider).request;
    final own = r.text.trim();
    _audition.stop();
    ref
        .read(musicGenProvider.notifier)
        .make(
          own.isEmpty
              ? moodText(l, r.mood ?? MusicMood.travel)
              : own.characters.take(40).toString().trim(),
        );
  }

  Future<void> _listen(Song s) async {
    if (ref.read(auditionProvider) == s.id) return _audition.stop();
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    void tell(EngineException e) {
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(engineErrorText(l, e))));
      }
    }

    try {
      await _audition.play(
        s.id,
        ref.read(musicLibraryProvider.notifier).pathOf(s),
        onError: tell,
      );
    } on EngineException catch (e) {
      tell(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(musicGenProvider);
    final gen = ref.watch(musicGeneratorProvider);
    final block = gen == null ? GenBlock.missing : gen.check();
    final lib = ref.watch(musicLibraryProvider).value;
    final playing = ref.watch(auditionProvider);
    final made = [for (final id in s.made) ?lib?.byId(id)];
    final note = t.text.caption.copyWith(color: t.colors.text2);
    final can = block == null && !s.running && s.request.valid;

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: AcSpace.s4, bottom: AcSpace.s2),
      child: Text(text, style: t.text.label),
    );

    return AlertDialog(
      key: const ValueKey('mgen-dialog'),
      title: Text(l.mgenTitle),
      scrollable: true,
      content: SizedBox(
        width: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (block != null)
              _Note(
                key: const ValueKey('mgen-block'),
                icon: Icons.info_outline,
                color: t.colors.warning,
                text: block == GenBlock.memory
                    ? l.mgenBlockMemory
                    : l.mgenBlockMissing,
              )
            else ...[
              Text(l.mgenDescribe, style: t.text.label),
              const SizedBox(height: AcSpace.s2),
              TextField(
                key: const ValueKey('mgen-text'),
                controller: _text,
                enabled: !s.running,
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                maxLength: maxDescription,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                onChanged: (v) => _edit((r) => r.copyWith(text: v)),
                decoration: InputDecoration(hintText: l.mgenHint),
              ),
              heading(l.mgenMood),
              Wrap(
                spacing: AcSpace.s2,
                runSpacing: AcSpace.s2,
                children: [
                  for (final m in MusicMood.values)
                    ChoiceChip(
                      key: ValueKey('mgen-mood-${m.name}'),
                      showCheckmark: false,
                      label: Text(moodText(l, m)),
                      selected: s.request.mood == m,
                      onSelected: s.running
                          ? null
                          : (on) => _edit(
                              (r) => r.copyWith(mood: () => on ? m : null),
                            ),
                    ),
                ],
              ),
              heading(l.mgenLength),
              Wrap(
                spacing: AcSpace.s2,
                runSpacing: AcSpace.s2,
                children: [
                  for (final n in musicLengths)
                    ChoiceChip(
                      key: ValueKey('mgen-length-$n'),
                      showCheckmark: false,
                      label: Text(lengthText(l, n)),
                      selected: s.request.seconds == n,
                      onSelected: s.running
                          ? null
                          : (_) => _edit((r) => r.copyWith(seconds: n)),
                    ),
                ],
              ),
              const SizedBox(height: AcSpace.s4),
              Text(l.mgenLocal, style: note),
              if (!s.running) ...[
                const SizedBox(height: AcSpace.s2),
                Text(
                  [
                    if (gen?.exactLength == false) l.mgenAbout,
                    switch (s.estimate) {
                      final n? => l.mgenEstimate(n),
                      null => l.mgenSlow,
                    },
                  ].join('\n'),
                  key: const ValueKey('mgen-estimate'),
                  style: note,
                ),
              ],
            ],
            if (s.running) ...[
              const SizedBox(height: AcSpace.s4),
              const MusicGenProgress(),
            ],
            if (s.error case final e?) ...[
              const SizedBox(height: AcSpace.s4),
              _Note(
                key: const ValueKey('mgen-error'),
                icon: Icons.error_outline,
                color: t.colors.danger,
                text: errorText(l, e.error),
              ),
            ],
            if (made.isNotEmpty) ...[
              heading(l.mgenMade),
              for (final song in made)
                Row(
                  key: ValueKey('mgen-song-${song.id}'),
                  children: [
                    IconButton(
                      key: ValueKey('mgen-play-${song.id}'),
                      tooltip: playing == song.id ? l.musicStop : l.musicPlay,
                      onPressed: () => _listen(song),
                      icon: Icon(
                        playing == song.id ? Icons.stop : Icons.play_arrow,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AcSpace.s2),
                    FilledButton(
                      key: ValueKey('mgen-add-${song.id}'),
                      onPressed: () => Navigator.of(context).pop(song),
                      child: Text(l.musicAdd),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('mgen-close'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.running ? l.mgenBackground : l.closeLabel),
        ),
        if (s.running)
          OutlinedButton(
            key: const ValueKey('mgen-stop'),
            onPressed: ref.read(musicGenProvider.notifier).stop,
            child: Text(l.mgenStop),
          )
        else if (block == null)
          FilledButton(
            key: const ValueKey('mgen-make'),
            onPressed: can ? _make : null,
            child: Text(made.isEmpty ? l.mgenMake : l.mgenMakeAnother),
          ),
      ],
    );
  }
}

/// How far the music being made is.
class MusicGenProgress extends ConsumerWidget {
  const MusicGenProgress({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(musicGenProvider);
    return Column(
      key: const ValueKey('mgen-progress'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(phaseText(l, s), style: t.text.caption),
        const SizedBox(height: AcSpace.s2),
        LinearProgressIndicator(value: s.fraction == 0 ? null : s.fraction),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({
    super.key,
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 16, color: color),
      const SizedBox(width: AcSpace.s2),
      Expanded(child: Text(text, style: context.ac.text.caption)),
    ],
  );
}
