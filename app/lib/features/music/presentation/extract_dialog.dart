// "Trích nhạc từ clip" (F-058 1, music.html A2, B2, C6): a part of the sound
// of a clip or of a video file becomes a song of its own.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../core/platform/media_picker.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/media_visuals.dart';
import '../../editor/application/playback_controller.dart';
import '../../editor/domain/timeline_model.dart';
import '../../editor/presentation/engine_error_text.dart';
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../../media/domain/media_item.dart';
import '../application/audition_controller.dart';
import '../application/music_library.dart';
import '../domain/song.dart';
import 'extract_waveform.dart';
import 'music_log_dialogs.dart';

/// What the song is taken out for; decides the main button.
enum ExtractPurpose { library, project, replacement }

/// Opens the dialog, on the used part of [clipId] in the open project.
///
/// The song is always kept in the library first. Returns it only when it is
/// to be used for [purpose]: the caller then adds it to the project or puts
/// it in place. Null = cancelled, or "only keep it in the library".
Future<Song?> showExtractDialog(
  BuildContext context,
  WidgetRef ref, {
  String? clipId,
  required ExtractPurpose purpose,
}) {
  final open = ref.read(openEditorsProvider).current?.projectFolder;
  if (open != null) {
    ref.read(playbackControllerProvider(open).notifier).pause();
  }
  ref.read(auditionProvider.notifier).stop();
  return showDialog<Song>(
    context: context,
    barrierDismissible: false,
    routeSettings: const RouteSettings(name: 'extract-music'),
    builder: (_) =>
        ExtractDialog(projectId: open, clipId: clipId, purpose: purpose),
  );
}

/// A file with sound and the part of it to begin with.
class _Source {
  const _Source({
    required this.locator,
    required this.fingerprint,
    required this.name,
    required this.durationFl,
    this.startFl = 0,
    int? endFl,
  }) : endFl = endFl ?? durationFl;

  final String locator;
  final String fingerprint;
  final String name;
  final int durationFl;
  final int startFl;
  final int endFl;
}

const _msFl = Flicks.perSecond ~/ 1000;
const _minMs = 1000, _maxMs = 60 * 60 * 1000;

class ExtractDialog extends ConsumerStatefulWidget {
  const ExtractDialog({
    super.key,
    required this.projectId,
    required this.clipId,
    required this.purpose,
  });

  final String? projectId;
  final String? clipId;
  final ExtractPurpose purpose;

  @override
  ConsumerState<ExtractDialog> createState() => _ExtractDialogState();
}

class _ExtractDialogState extends ConsumerState<ExtractDialog> {
  final _wave = GlobalKey<ExtractWaveformState>();
  final _keys = FocusNode(debugLabel: 'extract keys');
  final _inText = TextEditingController();
  final _outText = TextEditingController();
  final _name = TextEditingController();
  bool _named = false;

  _Source? _source;
  bool _probing = false;
  String? _error;
  bool _badIn = false, _badOut = false;
  int _in = 0, _out = 0, _cursor = 0;
  int _fadeIn = 0, _fadeOut = 0;

  // Listening.
  EngineApi? _engine;
  Timer? _poll;
  int _stopAt = 0;
  bool get _listening => _poll != null;

  // Extracting.
  bool _running = false;
  bool _cancelled = false;
  int _task = 0;
  double _progress = 0;
  Duration? _eta;

  int get _length => _out - _in;
  int get _durationMs => (_source?.durationFl ?? 0) ~/ _msFl;

  @override
  void initState() {
    super.initState();
    ref.read(engineProvider.future).then((e) => _engine = e).ignore();
    final clip = widget.clipId == null
        ? null
        : _timeline?.clipById(widget.clipId!);
    if (clip != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _useClip(clip);
      });
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    if (_listening) _engine?.stopAudition().ignore();
    _keys.dispose();
    _inText.dispose();
    _outText.dispose();
    _name.dispose();
    super.dispose();
  }

  EditorState? get _editor => widget.projectId == null
      ? null
      : ref.read(editorControllerProvider(widget.projectId!)).value;
  TimelineModel? get _timeline => _editor?.timeline;

  // ---------------------------------------------------------------- source

  void _use(_Source s) {
    _stop();
    setState(() {
      _source = s;
      _error = null;
      _named = false;
      _fadeIn = _fadeOut = 0;
      _badIn = _badOut = false;
    });
    // The end of the file may not be a whole step.
    int ms(int fl) => (fl / _msFl / 10).round() * 10;
    final end = s.durationFl ~/ _msFl ~/ 10 * 10;
    final a = ms(s.startFl).clamp(0, end), b = ms(s.endFl).clamp(0, end);
    _setRange(a < b ? a : 0, a < b ? b : end);
    _cursor = _in;
  }

  static bool _usable(TimelineClip c) =>
      c.hasAudioTab && c.locator.isNotEmpty && c.sourceHasAudio;

  void _useClip(TimelineClip c) {
    if (!_usable(c)) {
      return setState(
        () => _error = AppLocalizations.of(context).extractNoAudio,
      );
    }
    _use(
      _Source(
        locator: c.locator,
        fingerprint: c.fingerprint,
        name: c.name,
        durationFl: c.srcDurationFl,
        startFl: c.srcInFl,
        endFl: c.srcOutFl,
      ),
    );
  }

  Future<void> _pickClip() async {
    final l = AppLocalizations.of(context);
    final clips = [
      for (final t in _timeline?.tracks ?? const <TimelineTrack>[])
        for (final c in t.clips)
          if (_usable(c)) c,
    ];
    final media = [
      for (final m in _editor?.media ?? const <MediaItem>[])
        if (m.hasAudio && !m.offline) m,
    ];
    final picked = await showDialog<Object>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.extractFromProject),
        content: SizedBox(
          width: 420,
          height: 360,
          child: clips.isEmpty && media.isEmpty
              ? Center(child: Text(l.extractNoClips))
              : ListView.builder(
                  itemCount: clips.length + media.length,
                  itemBuilder: (context, i) {
                    final item = i < clips.length
                        ? clips[i]
                        : media[i - clips.length];
                    final (name, part) = switch (item) {
                      final TimelineClip c => (c.name, _span(c)),
                      final MediaItem m => (
                        m.name,
                        '${l.extractWholeFile} · '
                            '${clockShort(Flicks.toSeconds(m.durationFl))}',
                      ),
                      _ => ('', ''),
                    };
                    return ListTile(
                      key: ValueKey('extract-source-$i'),
                      dense: true,
                      title: Text(name, overflow: TextOverflow.ellipsis),
                      subtitle: Text(part),
                      onTap: () => Navigator.of(context).pop(item),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (picked) {
      case final TimelineClip c:
        _useClip(c);
      case final MediaItem m:
        _use(
          _Source(
            locator: m.locator,
            fingerprint: m.fingerprint,
            name: m.name,
            durationFl: m.durationFl,
          ),
        );
    }
  }

  static String _span(TimelineClip c) =>
      '${clockShort(Flicks.toSeconds(c.srcInFl))}–'
      '${clockShort(Flicks.toSeconds(c.srcOutFl))}';

  Future<void> _pickFile() async {
    final l = AppLocalizations.of(context);
    _stop();
    final List<String> files;
    try {
      files = await ref.read(mediaPickerProvider).pick(MediaSource.files);
    } on Exception catch (e) {
      if (mounted) setState(() => _error = l.extractFailed('$e'));
      return;
    }
    if (files.isEmpty || !mounted) return;
    setState(() {
      _probing = true;
      _error = null;
    });
    String? error;
    ProbeResult? probe;
    try {
      final engine = await ref.read(engineProvider.future);
      probe = await engine.probe(files.first).result;
      if (!probe.hasAudio) error = l.extractNoAudio;
    } on EngineException catch (e) {
      error = importErrorText(l, e.error);
    }
    if (!mounted) return;
    setState(() {
      _probing = false;
      _error = error;
    });
    if (error == null) {
      _use(
        _Source(
          locator: files.first,
          fingerprint: probe!.fingerprint,
          name: MusicLibraryController.nameOf(files.first),
          durationFl: probe.durationFl,
        ),
      );
    }
  }

  // ----------------------------------------------------------------- range

  void _setRange(int a, int b) {
    setState(() {
      _in = a;
      _out = b;
      _badIn = _badOut = false;
      _inText.text = clockMs(a);
      _outText.text = clockMs(b);
      if (!_named) {
        _name.text =
            '${_source!.name} ${clockShort(a / 1000)}–${clockShort(b / 1000)}';
      }
    });
  }

  void _markIn([int? at]) {
    final v = at ?? _cursor;
    // Set behind the end: the rest of the source from there.
    if (_source != null) _setRange(v, v < _out ? _out : _durationMs ~/ 10 * 10);
  }

  void _markOut([int? at]) {
    final v = at ?? _cursor;
    if (_source != null) _setRange(v > _in ? _in : 0, v);
  }

  void _typed(String text, {required bool start}) {
    final ms = parseClock(text);
    final max = _durationMs ~/ 10 * 10;
    final v = ms == null ? null : (ms / 10).round() * 10;
    final ok = v != null && v <= max && (start ? v < _out : v > _in);
    if (!ok) {
      return setState(() => start ? _badIn = true : _badOut = true);
    }
    start ? _setRange(v, _out) : _setRange(_in, v);
  }

  /// Why the part cannot be taken, null = it can.
  String? _problem(AppLocalizations l) => _length < _minMs
      ? l.extractTooShort
      : _length > _maxMs
      ? l.extractTooLong
      : null;

  // ------------------------------------------------------------- listening

  Future<void> _listen({int? from}) async {
    final s = _source;
    if (s == null || _running) return;
    if (_listening) return _stop();
    final l = AppLocalizations.of(context);
    final engine = await ref.read(engineProvider.future);
    if (!mounted || _listening) return;
    _engine = engine;
    _stopAt = _out;
    final start = math.max(_in, from ?? _in);
    setState(() {
      _error = null;
      _cursor = start;
      _poll = Timer.periodic(const Duration(milliseconds: 50), (_) => _tick(l));
    });
    try {
      await engine.playAudition(s.locator, startFl: start * _msFl);
    } on EngineException catch (e) {
      _stop();
      if (mounted) setState(() => _error = engineErrorText(l, e));
    }
  }

  void _tick(AppLocalizations l) {
    final AuditionState s;
    try {
      s = _engine!.auditionState();
    } on EngineException {
      return _stop();
    }
    if (s.error case final code?) {
      setState(
        () => _error = engineErrorText(
          l,
          EngineException(AcError.invalidState, code),
        ),
      );
      return _stop();
    }
    final at = s.positionFl ~/ _msFl ~/ 10 * 10;
    if (!s.playing || at >= _stopAt) return _stop();
    if (at > _cursor) setState(() => _cursor = at);
  }

  void _stop() {
    if (!_listening) return;
    _poll?.cancel();
    _engine?.stopAudition().ignore();
    if (mounted) setState(() => _poll = null);
  }

  // ---------------------------------------------------------------- saving

  Future<void> _save({required bool use}) async {
    final s = _source;
    final l = AppLocalizations.of(context);
    final title = _name.text.trim();
    if (s == null ||
        _running ||
        _problem(l) != null ||
        title.isEmpty ||
        ref.read(canExtractProvider) != true) {
      return;
    }
    _stop();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final library = ref.read(musicLibraryProvider.notifier);
    setState(() {
      _running = true;
      _cancelled = false;
      _error = null;
      _progress = 0;
      _eta = null;
      _task = 0;
    });
    String? error;
    Song? song;
    try {
      final log = (await library.loaded()).log;
      final named =
          log.byName(fileName: title) ??
          log.byName(fileName: p.basenameWithoutExtension(s.name));
      final apart = named?.banned ?? false;
      if (apart) {
        if (!mounted ||
            !await askBannedSong(
              context,
              ref,
              named!,
              title,
              sameSound: false,
            )) {
          if (mounted) setState(() => _running = false);
          return;
        }
      }
      song = await library.extract(
        locator: s.locator,
        startFl: _in * _msFl,
        endFl: _out * _msFl,
        fadeInFl: _fadeIn * _msFl,
        fadeOutFl: _fadeOut * _msFl,
        title: title,
        sourceName: l.extractSourceName(s.name),
        keptApart: apart,
        cancelled: () => _cancelled,
        onTask: (task) {
          _task = task.id;
          if (_cancelled) _cancelTask();
          task.progress.listen((x) {
            if (!mounted) return;
            setState(() {
              _progress = x.progress;
              _eta = x.eta;
            });
          });
        },
      );
    } on TaskCancelledException {
      // Back to the choices.
    } on BannedSongException catch (e) {
      if (mounted) {
        await askBannedSong(context, ref, e.record, title, sameSound: true);
      }
    } on EngineException catch (e) {
      error = _errorOf(l, e);
    }
    if (song != null) {
      if (!use || widget.purpose == ExtractPurpose.library) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              key: const ValueKey('extract-saved'),
              content: Text(l.extractSaved(song.title)),
            ),
          );
      }
      if (mounted) navigator.pop(use ? song : null);
      return;
    }
    if (mounted) {
      setState(() {
        _running = false;
        _error = error;
      });
    }
  }

  static String _errorOf(AppLocalizations l, EngineException e) =>
      switch ((e.error, e.message?.split(':').first)) {
        (AcError.notImplemented, _) => l.extractUpdate,
        (_, 'no_audio') => l.extractNoAudio,
        (AcError.diskFull, _) => l.extractDisk,
        (_, 'bad_range') => '${l.extractTooShort} · ${l.extractTooLong}',
        _ => l.extractFailed(importErrorText(l, e.error)),
      };

  void _cancelTask() {
    if (_task != 0) _engine?.cancelTask(_task).ignore();
  }

  void _cancel() {
    if (!_running) return Navigator.of(context).pop();
    _cancelled = true;
    _cancelTask();
  }

  // ------------------------------------------------------------------ keys

  bool get _typing {
    final c = FocusManager.instance.primaryFocus?.context;
    return c != null &&
        (c.widget is EditableText ||
            c.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  KeyEventResult _onKey(KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final keys = HardwareKeyboard.instance;
    if (k == LogicalKeyboardKey.escape) {
      _cancel();
    } else if (_running ||
        _typing ||
        keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed) {
      return KeyEventResult.ignored;
    } else if (k == LogicalKeyboardKey.space) {
      _listen();
    } else if (k == LogicalKeyboardKey.keyI) {
      _markIn();
    } else if (k == LogicalKeyboardKey.keyO) {
      _markOut();
    } else if (k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.numpadEnter) {
      _save(use: true);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ---------------------------------------------------------------- layout

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final compact = AcWindowClass.of(MediaQuery.sizeOf(context).width)
        .isCompact;
    final can = ref.watch(canExtractProvider);
    final notice = ref.watch(
      musicLibraryProvider.select((v) => v.value?.noticeSeen == false),
    );
    final s = _source;
    final problem = s == null ? null : _problem(l);
    final ready =
        s != null &&
        problem == null &&
        can == true &&
        _name.text.trim().isNotEmpty;
    final note = t.text.caption.copyWith(color: t.colors.text3);

    final body = [
      if (!compact) ...[
        Text(l.extractIntro, style: note),
        const SizedBox(height: AcSpace.s4),
      ],
      if (can == false) ...[
        AcNoteBox(
          l.extractUpdate,
          key: const ValueKey('extract-update'),
          color: t.colors.warning,
        ),
        const SizedBox(height: AcSpace.s3),
      ],
      Wrap(
        spacing: AcSpace.s3,
        runSpacing: AcSpace.s2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (widget.projectId != null)
            OutlinedButton(
              key: const ValueKey('extract-from-project'),
              onPressed: _pickClip,
              child: Text(l.extractFromProject),
            ),
          OutlinedButton(
            key: const ValueKey('extract-from-file'),
            onPressed: _probing ? null : _pickFile,
            child: Text(l.extractOtherFile),
          ),
          Text(
            s == null
                ? l.extractPickSource
                : '${s.name} · ${clockShort(Flicks.toSeconds(s.durationFl))}',
            key: const ValueKey('extract-source'),
            overflow: TextOverflow.ellipsis,
            style: t.text.bodyS,
          ),
        ],
      ),
      if (_probing) const LinearProgressIndicator(),
      if (_error != null) ...[
        const SizedBox(height: AcSpace.s3),
        AcNoteBox(
          _error!,
          key: const ValueKey('extract-error'),
          color: t.colors.danger,
        ),
      ],
      if (s != null) ..._part(l, t, s, compact, problem),
      const SizedBox(height: AcSpace.s4),
      Text(l.extractNote, style: note),
      if (notice) ...[
        const SizedBox(height: AcSpace.s3),
        AcNoteBox(
          l.musicCopyright,
          key: const ValueKey('extract-copyright'),
          color: t.colors.info,
          action: TextButton(
            key: const ValueKey('extract-copyright-hide'),
            onPressed: () =>
                ref.read(musicLibraryProvider.notifier).dismissNotice(),
            child: Text(l.extractHideNotice),
          ),
        ),
      ],
    ];

    Widget button(
      String key,
      String text,
      VoidCallback? run, {
      bool main = false,
    }) {
      final style = compact
          ? ButtonStyle(
              minimumSize: WidgetStateProperty.all(
                const Size(64, AcLayout.mobileTouchTarget),
              ),
            )
          : null;
      return Tooltip(
        message: run == null && can == false ? l.extractUpdate : '',
        child: main
            ? FilledButton(
                key: ValueKey(key),
                style: style,
                onPressed: run,
                child: Text(text, textAlign: TextAlign.center),
              )
            : OutlinedButton(
                key: ValueKey(key),
                style: style,
                onPressed: run,
                child: Text(text, textAlign: TextAlign.center),
              ),
      );
    }

    final library = widget.purpose == ExtractPurpose.library;
    final actions = [
      if (!compact) button('extract-cancel', l.cancel, _cancel),
      button(
        'extract-save',
        l.extractSave,
        ready ? () => _save(use: library) : null,
        main: library,
      ),
      if (!library)
        button(
          'extract-use',
          widget.purpose == ExtractPurpose.project
              ? l.extractSaveProject
              : l.extractSaveReplace,
          ready ? () => _save(use: true) : null,
          main: true,
        ),
    ];
    final percent = '${(_progress * 100).floor()}';
    final Widget footer = _running
        ? Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _eta == null
                          ? l.extractRunning(percent)
                          : l.extractRunningEta(percent, '${_eta!.inSeconds}'),
                      key: const ValueKey('extract-progress'),
                      style: t.text.bodyS,
                    ),
                    const SizedBox(height: AcSpace.s2),
                    LinearProgressIndicator(value: _progress),
                  ],
                ),
              ),
              const SizedBox(width: AcSpace.s4),
              button('extract-stop', l.cancel, _cancel),
            ],
          )
        : compact
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AcSpace.s3,
            children: actions.reversed.toList(),
          )
        : Wrap(
            alignment: WrapAlignment.end,
            spacing: AcSpace.s3,
            runSpacing: AcSpace.s2,
            children: actions,
          );

    final content = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, e) => _onKey(e),
      child: Focus(
        focusNode: _keys,
        autofocus: true,
        child: Padding(
          padding: EdgeInsets.all(compact ? AcSpace.s5 : AcSpace.s7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: Text(l.extractTitle, style: t.text.titleL)),
                  AcIconButton(
                    key: const ValueKey('extract-close'),
                    icon: Icons.close,
                    tooltip: l.cancel,
                    shortcut: 'Esc',
                    onPressed: _cancel,
                  ),
                ],
              ),
              const SizedBox(height: AcSpace.s3),
              Flexible(
                fit: compact ? FlexFit.tight : FlexFit.loose,
                child: SingleChildScrollView(
                  child: AbsorbPointer(
                    absorbing: _running,
                    child: Opacity(
                      opacity: _running ? 0.5 : 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: body,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AcSpace.s4),
              footer,
            ],
          ),
        ),
      ),
    );
    return PopScope(
      canPop: !_running,
      child: compact
          ? Dialog.fullscreen(
              backgroundColor: t.colors.surface1,
              child: SafeArea(child: content),
            )
          : Dialog(
              backgroundColor: t.colors.surface1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 960,
                  maxHeight: 700,
                ),
                child: content,
              ),
            ),
    );
  }

  List<Widget> _part(
    AppLocalizations l,
    AcTokens t,
    _Source s,
    bool compact,
    String? problem,
  ) {
    final note = t.text.caption.copyWith(color: t.colors.text3);
    Widget time(String key, String label, TextEditingController c, bool start) {
      final bad = start ? _badIn : _badOut;
      return SizedBox(
        width: compact ? 150 : 130,
        child: Focus(
          skipTraversal: true,
          canRequestFocus: false,
          onFocusChange: (on) {
            if (!on && mounted) _typed(c.text, start: start);
          },
          onKeyEvent: (_, e) {
            final up = e.logicalKey == LogicalKeyboardKey.arrowUp;
            if (e is KeyUpEvent ||
                (!up && e.logicalKey != LogicalKeyboardKey.arrowDown)) {
              return KeyEventResult.ignored;
            }
            final by = up ? 10 : -10;
            start
                ? _setRange((_in + by).clamp(0, _out - 10), _out)
                : _setRange(
                    _in,
                    (_out + by).clamp(_in + 10, _durationMs ~/ 10 * 10),
                  );
            return KeyEventResult.handled;
          },
          child: TextField(
            key: ValueKey(key),
            controller: c,
            onSubmitted: (v) {
              _typed(v, start: start);
              _keys.requestFocus();
            },
            decoration: InputDecoration(
              labelText: label,
              errorText: bad ? l.extractBadTime : null,
              errorMaxLines: 3,
            ),
          ),
        ),
      );
    }

    Widget fade(String key, String text, int value, ValueChanged<int> set) =>
        SizedBox(
          width: compact ? double.infinity : 280,
          child: Row(
            children: [
              SizedBox(width: 132, child: Text(text, style: t.text.bodyS)),
              Expanded(
                child: Slider(
                  key: ValueKey(key),
                  max: 5000,
                  divisions: 50,
                  value: value.toDouble(),
                  onChanged: (v) => setState(() => set(v.round())),
                ),
              ),
            ],
          ),
        );

    return [
      const SizedBox(height: AcSpace.s4),
      SizedBox(
        height: compact ? 130 : 170,
        child: ExtractWaveform(
          key: _wave,
          visuals: ref.watch(mediaVisualsProvider('extract-music')),
          media: VisualMedia(
            locator: s.locator,
            fingerprint: s.fingerprint,
            isImage: false,
          ),
          durationMs: _durationMs,
          inMs: _in,
          outMs: _out,
          cursorMs: _cursor,
          fadeInMs: _fadeIn,
          fadeOutMs: _fadeOut,
          touch: compact || t.mobile,
          onRange: _setRange,
          onCursor: (ms) {
            _stop();
            _keys.requestFocus();
            setState(() => _cursor = ms);
          },
        ),
      ),
      const SizedBox(height: AcSpace.s2),
      Row(
        children: [
          Expanded(
            child: Text(
              compact || t.mobile ? l.extractHintTouch : l.extractHint,
              style: note,
            ),
          ),
          AcIconButton(
            key: const ValueKey('extract-zoom-out'),
            icon: Icons.remove,
            tooltip: l.extractZoomOut,
            onPressed: () => _wave.currentState?.zoom(1 / 2),
          ),
          AcIconButton(
            key: const ValueKey('extract-zoom-in'),
            icon: Icons.add,
            tooltip: l.extractZoomIn,
            onPressed: () => _wave.currentState?.zoom(2),
          ),
          TextButton(
            onPressed: () => _wave.currentState?.fit(),
            child: Text(l.extractZoomFit),
          ),
        ],
      ),
      const SizedBox(height: AcSpace.s3),
      Wrap(
        spacing: AcSpace.s4,
        runSpacing: AcSpace.s3,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          time('extract-in', l.extractIn, _inText, true),
          TextButton(
            key: const ValueKey('extract-set-in'),
            onPressed: _markIn,
            child: Text(l.extractSetIn),
          ),
          time('extract-out', l.extractOut, _outText, false),
          TextButton(
            key: const ValueKey('extract-set-out'),
            onPressed: _markOut,
            child: Text(l.extractSetOut),
          ),
          Tooltip(
            message: 'Space',
            child: OutlinedButton.icon(
              key: const ValueKey('extract-listen'),
              onPressed: _listen,
              icon: Icon(_listening ? Icons.stop : Icons.play_arrow, size: 16),
              label: Text(_listening ? l.musicStop : l.extractListen),
            ),
          ),
          TextButton(
            key: const ValueKey('extract-listen-end'),
            onPressed: () {
              _stop();
              _listen(from: _out - 3000);
            },
            child: Text(l.extractListenEnd),
          ),
          Text(
            [
              l.extractLength(formatDecimal(context, _length / 1000, 2)),
              ?problem,
            ].join(' · '),
            key: const ValueKey('extract-length'),
            style: t.text.bodyS.copyWith(
              color: problem == null ? t.colors.text2 : t.colors.danger,
            ),
          ),
        ],
      ),
      const SizedBox(height: AcSpace.s3),
      Wrap(
        spacing: AcSpace.s5,
        children: [
          fade(
            'extract-fade-in',
            l.extractFadeIn('$_fadeIn'),
            _fadeIn,
            (v) => _fadeIn = v,
          ),
          fade(
            'extract-fade-out',
            l.extractFadeOut('$_fadeOut'),
            _fadeOut,
            (v) => _fadeOut = v,
          ),
        ],
      ),
      const SizedBox(height: AcSpace.s3),
      TextField(
        key: const ValueKey('extract-name'),
        controller: _name,
        inputFormatters: [LengthLimitingTextInputFormatter(200)],
        onChanged: (v) => setState(() => _named = v.trim().isNotEmpty),
        onSubmitted: (_) => _save(use: true),
        decoration: InputDecoration(labelText: l.extractName),
      ),
    ];
  }
}
