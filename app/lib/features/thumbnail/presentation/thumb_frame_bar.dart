// "Lấy khung hình": seek a video of the project, or the project as it is
// built, and put the frame on the page (F-066 2).

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/engine/engine_api.dart';
import '../../../core/engine/engine_providers.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/timeline_geometry.dart';
import '../../media/domain/media_item.dart';
import '../../region_layout/application/source_frame.dart';
import '../application/thumb_assets.dart';
import '../application/thumb_controller.dart';
import '../domain/thumb_model.dart';
import 'thumb_layers_panel.dart';

/// Where the frame bar begins: the moment at [fl] of the timeline, in the
/// file on the main track there.
({MediaItem media, int timeFl})? sourceAtTimeline(EditorState s, int fl) {
  for (final track in s.timeline.tracks) {
    final clip = track.clipAt(fl);
    if (clip == null || clip.kind != 'video') continue;
    for (final m in s.media) {
      if (m.id == clip.mediaId && m.kind == MediaKind.video) {
        return (media: m, timeFl: clip.sourceAt(fl));
      }
    }
  }
  return null;
}

class ThumbFrameBar extends ConsumerStatefulWidget {
  const ThumbFrameBar({super.key, required this.projectId, this.startFl});

  final String projectId;

  /// Place on the timeline to begin with; null = the playhead.
  final int? startFl;

  @override
  ConsumerState<ThumbFrameBar> createState() => _ThumbFrameBarState();
}

class _ThumbFrameBarState extends ConsumerState<ThumbFrameBar> {
  bool _built = false;
  String? _mediaId;
  int _rawFl = 0;
  int _builtFl = 0;
  bool _placed = false;

  SourceFrameLoader? _raw;
  ui.Image? _shot;
  int? _wanted, _shown;
  bool _drawing = false;

  final _strip = <ui.Image?>[];
  String? _stripOf;
  StreamSubscription<EngineEvent>? _stripSub;
  int? _stripTask;
  EngineApi? _engine;

  static const _stripCount = 12;

  ThumbController get _c => ref.read(thumbProvider(widget.projectId).notifier);

  @override
  void initState() {
    super.initState();
    ref.read(engineProvider.future).then((e) {
      if (!mounted) return;
      _engine = e;
      _raw = SourceFrameLoader(e)..addListener(_redraw);
      _stripSub = e.events.listen(_onStrip);
      _refresh();
    });
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _raw?.dispose();
    unawaited(_stripSub?.cancel());
    _cancelStrip();
    _shot?.dispose();
    for (final i in _strip) {
      i?.dispose();
    }
    super.dispose();
  }

  EditorState? get _s =>
      ref.read(editorControllerProvider(widget.projectId)).value;

  List<MediaItem> _videos(EditorState? s) => [
    for (final m in s?.media ?? const <MediaItem>[])
      if (m.kind == MediaKind.video) m,
  ];

  MediaItem? _media(EditorState? s) {
    final all = _videos(s);
    for (final m in all) {
      if (m.id == _mediaId) return m;
    }
    return all.firstOrNull;
  }

  void _place(EditorState s) {
    if (_placed) return;
    _placed = true;
    final at = (widget.startFl ?? s.playheadFl).clamp(0, s.timeline.durationFl);
    _builtFl = at;
    final src = sourceAtTimeline(s, at);
    _mediaId = src?.media.id;
    _rawFl = src?.timeFl ?? 0;
  }

  /// Shows the frame at the marker.
  void _refresh() {
    final s = _s;
    if (s == null || !mounted) return;
    _place(s);
    if (_built) {
      _wanted = _builtFl;
      unawaited(_drawBuilt());
      return;
    }
    final m = _media(s);
    if (m == null || m.offline) return;
    _raw?.show(m.locator, _rawFl);
    _loadStrip(m);
  }

  Future<void> _drawBuilt() async {
    if (_drawing) return;
    _drawing = true;
    try {
      final frames = await _c.builtFrames();
      while (mounted && frames != null && _wanted != _shown) {
        final t = _wanted!;
        final img = await frames.grab(t, maxSide: 480);
        if (!mounted) {
          img.dispose();
          return;
        }
        setState(() {
          _shot?.dispose();
          _shot = img;
          _shown = t;
        });
      }
    } on EngineException {
      _shown = _wanted; // The button says it when it is really wanted.
    } finally {
      _drawing = false;
    }
  }

  void _cancelStrip() {
    final id = _stripTask;
    _stripTask = null;
    if (id == null) return;
    // It may have ended just now.
    _engine?.cancelTask(id).ignore();
  }

  void _loadStrip(MediaItem m) {
    if (_stripOf == m.id || _engine == null || m.durationFl <= 0) return;
    _cancelStrip();
    _stripOf = m.id;
    for (final i in _strip) {
      i?.dispose();
    }
    _strip
      ..clear()
      ..addAll(List.filled(_stripCount, null));
    final task = _engine!.thumbnails(
      ThumbnailRequest(
        locator: m.locator,
        timesFl: [
          for (var i = 0; i < _stripCount; i++)
            m.durationFl * (2 * i + 1) ~/ (2 * _stripCount),
        ],
        maxWidth: 160,
        maxHeight: 90,
      ),
    );
    _stripTask = task.id;
    void ended() {
      if (_stripTask == task.id) _stripTask = null;
    }

    task.result.then((_) => ended(), onError: (Object _) => ended());
  }

  void _onStrip(EngineEvent e) {
    final of = _stripOf;
    if (e.type != EngineEventType.thumbnailReady || e.taskId != _stripTask) {
      return;
    }
    final px = e.buffer, d = e.data;
    if (px == null || d == null) return;
    final w = d['width'] as int? ?? 0, h = d['height'] as int? ?? 0;
    final i = e.valueI64;
    if (w <= 0 || h <= 0 || i < 0 || i >= _strip.length) return;
    imageFromRgba(px, w, h, stride: d['stride'] as int?).then((img) {
      if (!mounted || of != _stripOf) {
        img.dispose();
        return;
      }
      setState(() {
        _strip[i]?.dispose();
        _strip[i] = img;
      });
    });
  }

  int _length(EditorState s) =>
      _built ? s.timeline.durationFl : _media(s)?.durationFl ?? 0;

  int _frame(EditorState s) {
    if (_built) return s.timeline.frameFl;
    final fps = _media(s)?.fps ?? 30;
    return (Flicks.perSecond / (fps > 0 ? fps : 30)).round();
  }

  void _seek(int fl) {
    final s = _s;
    if (s == null) return;
    // The last frame begins one frame before the end.
    final last = _length(s) - _frame(s);
    final t = fl.clamp(0, last < 0 ? 0 : last);
    setState(() => _built ? _builtFl = t : _rawFl = t);
    _refresh();
  }

  int get _at => _built ? _builtFl : _rawFl;

  /// By whole frames: the marker may stand anywhere inside one.
  void _step(int frames) {
    final s = _s;
    if (s == null) return;
    final f = _frame(s);
    _seek(((_at / f).round() + frames) * f + (_built ? 0 : f ~/ 4));
  }

  ThumbSource? _source() {
    final s = _s;
    if (s == null) return null;
    if (_built) {
      return s.timeline.durationFl > 0
          ? ThumbSource('built', timeFl: _builtFl)
          : null;
    }
    final m = _media(s);
    return m == null || m.offline
        ? null
        : ThumbSource('raw', locator: m.locator, timeFl: _rawFl);
  }

  void _take() {
    if (_source() case final src?) unawaited(_c.addFrame(src));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(editorControllerProvider(widget.projectId)).value;
    final th = ref.watch(thumbProvider(widget.projectId));
    if (s == null) return const SizedBox.shrink();
    if (!_placed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
    }
    final videos = _videos(s);
    final media = _media(s);
    final length = _length(s);
    final frame = _frame(s);
    final layer = th.selected;
    final swappable = layer != null && layer.isImage && !layer.locked;
    final ready =
        th.current != null && !th.tooNew && !th.busy && _source() != null;
    final image = _built ? _shot : _raw?.image;
    final seconds = Flicks.toSeconds(_at);
    // Tenths alone cannot tell two frames apart.
    final clock =
        '${formatTimecode(seconds, s.timeline.fps, withFrames: false)}'
        '.${((seconds % 1) * 100).floor().toString().padLeft(2, '0')}';

    return Focus(
      onKeyEvent: (_, e) {
        if (e is KeyUpEvent) return KeyEventResult.ignored;
        final shift = HardwareKeyboard.instance.isShiftPressed;
        switch (e.logicalKey) {
          case LogicalKeyboardKey.arrowLeft:
            shift ? _seek(_at - Flicks.perSecond) : _step(-1);
          case LogicalKeyboardKey.arrowRight:
            shift ? _seek(_at + Flicks.perSecond) : _step(1);
          default:
            return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: Padding(
        padding: const EdgeInsets.all(AcSpace.s3),
        child: LayoutBuilder(
          builder: (context, box) => Flex(
            direction: box.maxWidth < 560 ? Axis.vertical : Axis.horizontal,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AcSpace.s4,
            children: [
              SizedBox(
                width: 200,
                height: box.maxWidth < 560 ? 90 : null,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(AcRadius.sm),
                  ),
                  child: image == null
                      ? null
                      : RawImage(
                          key: const ValueKey('thumb-frame'),
                          image: image,
                          fit: BoxFit.contain,
                        ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AcSpace.s2,
                    children: [
                      Wrap(
                        spacing: AcSpace.s2,
                        runSpacing: AcSpace.s2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(l.thFrames, style: t.text.titleS),
                          for (final (b, name, tip) in [
                            (false, l.thRaw, l.thRawTip),
                            (true, l.thBuilt, l.thBuiltTip),
                          ])
                            Tooltip(
                              message: tip,
                              child: ChoiceChip(
                                key: ValueKey(
                                  'thumb-kind-${b ? 'built' : 'raw'}',
                                ),
                                label: Text(name),
                                selected: _built == b,
                                onSelected: (_) {
                                  setState(() => _built = b);
                                  _refresh();
                                },
                              ),
                            ),
                          if (!_built && videos.length > 1)
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 220),
                              child: DropdownButton<String>(
                                key: const ValueKey('thumb-video'),
                                isDense: true,
                                isExpanded: true,
                                value: media?.id,
                                items: [
                                  for (final m in videos)
                                    DropdownMenuItem(
                                      value: m.id,
                                      child: Text(
                                        m.name,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: (id) {
                                  setState(() {
                                    _mediaId = id;
                                    _rawFl = 0;
                                  });
                                  _refresh();
                                },
                              ),
                            ),
                        ],
                      ),
                      if (!_built && media == null)
                        Text(
                          l.thNoVideo,
                          style: t.text.bodyS.copyWith(color: t.colors.text2),
                        )
                      else if (!_built && media!.offline)
                        Text(
                          l.thFrameLost,
                          style: t.text.bodyS.copyWith(color: t.colors.warning),
                        )
                      else ...[
                        if (!_built)
                          SizedBox(
                            height: 34,
                            child: Row(
                              children: [
                                for (final (i, img) in _strip.indexed)
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => _seek(
                                        length *
                                            (2 * i + 1) ~/
                                            (2 * _stripCount),
                                      ),
                                      child: img == null
                                          ? ColoredBox(color: t.colors.surface3)
                                          : RawImage(
                                              image: img,
                                              fit: BoxFit.cover,
                                              height: 34,
                                            ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        SizedBox(
                          height: 28,
                          child: Slider(
                            key: const ValueKey('thumb-seek'),
                            value: _at.clamp(0, length).toDouble(),
                            max: length <= 0 ? 1 : length.toDouble(),
                            onChanged: length <= 0
                                ? null
                                : (v) => _seek(v.round()),
                          ),
                        ),
                        Wrap(
                          spacing: AcSpace.s2,
                          runSpacing: AcSpace.s2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (final (key, icon, tip, act) in [
                              (
                                'sb',
                                Icons.keyboard_double_arrow_left,
                                l.thSecondBack,
                                () => _seek(_at - Flicks.perSecond),
                              ),
                              (
                                'fb',
                                Icons.chevron_left,
                                l.thFrameBack,
                                () => _step(-1),
                              ),
                              (
                                'fn',
                                Icons.chevron_right,
                                l.thFrameNext,
                                () => _step(1),
                              ),
                              (
                                'sn',
                                Icons.keyboard_double_arrow_right,
                                l.thSecondNext,
                                () => _seek(_at + Flicks.perSecond),
                              ),
                            ])
                              AcIconButton(
                                key: ValueKey('thumb-step-$key'),
                                icon: icon,
                                tooltip: tip,
                                onPressed: act,
                              ),
                            Text(
                              '$clock · ${(_at / frame).floor()}',
                              key: const ValueKey('thumb-time'),
                              style: t.text.monoS,
                            ),
                            FilledButton(
                              key: const ValueKey('thumb-take'),
                              onPressed: ready ? _take : null,
                              child: Text(l.thTake),
                            ),
                            OutlinedButton(
                              key: const ValueKey('thumb-swap'),
                              onPressed: ready && swappable
                                  ? () => _c.swapFrame(layer.id, _source()!)
                                  : null,
                              child: Text(l.thSwap),
                            ),
                            OutlinedButton(
                              key: const ValueKey('thumb-file'),
                              onPressed: th.current == null || th.busy
                                  ? null
                                  : () async {
                                      final path = await pickThumbPicture(ref);
                                      if (path != null) {
                                        await _c.addPictureFile(path);
                                      }
                                    },
                              child: Text(l.thPicture),
                            ),
                            if (th.busy)
                              const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
