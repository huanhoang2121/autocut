// Font picker (F-015, font-picker.html): replaces the inspector while open.
// Moving over a font tries it on the preview; Enter / click keeps it as one
// undo step; Esc or leaving puts the old font back.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/ac_theme.dart';
import '../../../../core/design_system/tokens.dart';
import '../../../../core/design_system/widgets.dart';
import '../../../../core/engine/engine_api.dart';
import '../../../../core/settings/prefs_store.dart';
import '../../../../core/text/vn_fold.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../application/editor_controller.dart';
import '../../application/font_library.dart';
import '../../application/inspector_ui.dart';
import '../../domain/timeline_model.dart';
import 'font_text.dart';

const _sample = 'Phượng, Nguyễn, Đắk Lắk, ỷ, ữ';
const _recentKey = 'recentFonts';
const _previewKey = 'fontPreviewOwnText';
const _maxRecent = 5;

enum _Group { bold, sans, serif, hand, decor }

/// Style groups of the app fonts (F-015 2a.1).
const _groups = <_Group, List<String>>{
  _Group.bold: ['Baloo 2', 'Paytone One', 'Francois One', 'Anton', 'Oswald'],
  _Group.sans: ['Be Vietnam Pro', 'Montserrat', 'Nunito', 'Lexend', 'Roboto'],
  _Group.serif: ['Lora', 'Merriweather', 'Playfair Display'],
  _Group.hand: ['Dancing Script', 'Patrick Hand', 'Lobster'],
  _Group.decor: ['Texturina'],
};

sealed class _Item {
  const _Item(this.height);
  final double height;
}

class _HeaderItem extends _Item {
  const _HeaderItem(this.text, {this.sub = false, this.system = false})
    : super(28);
  final String text;
  final bool sub;

  /// Header of the machine fonts: has the rescan button.
  final bool system;
}

enum _Notice { scanning, systemError, appError }

class _NoticeItem extends _Item {
  const _NoticeItem(this.notice) : super(40);
  final _Notice notice;
}

class _FontItem extends _Item {
  const _FontItem(this.info, {required double height, this.showSource = false})
    : super(height);
  final FontFamilyInfo info;
  final bool showSource;
}

class FontPicker extends ConsumerStatefulWidget {
  const FontPicker({
    super.key,
    required this.projectId,
    required this.clip,
    this.compact = false,
  });

  final String projectId;
  final TimelineClip clip;
  final bool compact;

  @override
  ConsumerState<FontPicker> createState() => _FontPickerState();
}

class _FontPickerState extends ConsumerState<FontPicker> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();
  late final EditorController _ctrl;
  late final InspectorUiController _ui;

  /// Font before the picker opened; Esc returns to it.
  late final FontRef _original;
  PrefsStore? _prefs;
  bool _ownText = false;

  /// Row being tried. Null = nothing tried yet.
  FontFamilyInfo? _tried;

  /// List index of the row last reached with the keys; a font can be listed
  /// twice (recent + its group).
  int _cursor = -1;
  Timer? _hover;
  bool _asking = false;
  bool _revealed = false;

  static bool get _touch =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    _ctrl = ref.read(editorControllerProvider(widget.projectId).notifier);
    _ui = ref.read(inspectorUiProvider(widget.projectId).notifier);
    _original = widget.clip.text!.wantedFont;
    if (!_touch) _focus.requestFocus();
    // Fonts installed since the list was read (F-015); the first opening
    // scans anyway.
    if (ref.read(systemFontsProvider).hasValue) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _rescan();
      });
    }
    ref.read(prefsStoreProvider.future).then((p) {
      if (!mounted) return;
      setState(() {
        _prefs = p;
        _ownText = p.get<bool>(_previewKey) ?? false;
      });
    });
  }

  @override
  void dispose() {
    _hover?.cancel();
    // No-op after a font was chosen.
    _ctrl.cancelFontTrial();
    _search.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------- actions

  void _try(FontFamilyInfo info) {
    if (_asking || _sameEntry(info, _tried)) return;
    setState(() => _tried = info);
    _ctrl.tryFont(widget.clip.id, info.refFor(_original.weight));
  }

  void _onHover(FontFamilyInfo info) {
    _hover?.cancel();
    _hover = Timer(const Duration(milliseconds: 120), () {
      if (mounted) _try(info);
    });
  }

  void _close() => _ui.closeFontPicker();

  void _rescan() {
    if (!ref.read(systemFontsProvider).isLoading) {
      ref.invalidate(systemFontsProvider);
    }
  }

  Future<void> _choose(FontFamilyInfo info) async {
    if (_asking) return;
    _hover?.cancel();
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final font = info.refFor(_original.weight);
    if (font == _original) {
      _close();
      return;
    }
    if (!info.faceFor(font.weight).supportsVietnamese) {
      _try(info); // seen on the preview behind the question
      _asking = true;
      final use = await showDialog<bool>(
        context: context,
        builder: (_) => MissingGlyphDialog(family: info.family),
      );
      _asking = false;
      if (!mounted) return;
      if (use != true) {
        _focus.requestFocus();
        return;
      }
    }
    final ok = await _ctrl.chooseFont(widget.clip.id, font);
    if (!ok) return;
    _remember(info);
    if (font.weight != _original.weight) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(l.fontWeightChanged(_original.weight, font.weight)),
        ),
      );
    }
    if (mounted) _close();
  }

  /// A rescan replaces the list entries, so they are compared by name.
  static bool _sameEntry(FontFamilyInfo a, FontFamilyInfo? b) =>
      b != null && _idOf(a) == _idOf(b);

  static String _idOf(FontFamilyInfo f) => '${f.source.name}:${f.family}';

  List<String> get _recent =>
      (_prefs?.get<List<Object?>>(_recentKey) ?? const [])
          .whereType<String>()
          .toList();

  void _remember(FontFamilyInfo info) {
    final id = _idOf(info);
    _prefs?.set(
      _recentKey,
      [id, ..._recent.where((r) => r != id)].take(_maxRecent).toList(),
    );
  }

  KeyEventResult _onKey(List<_Item> items, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    // Enter, Esc and arrows belong to the input method while composing.
    if (_search.value.isComposingRangeValid) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape) {
      _close();
    } else if (k == LogicalKeyboardKey.arrowDown) {
      _move(items, 1);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      _move(items, -1);
    } else if (k == LogicalKeyboardKey.pageDown) {
      _move(items, 8);
    } else if (k == LogicalKeyboardKey.pageUp) {
      _move(items, -8);
    } else if (k == LogicalKeyboardKey.home) {
      _move(items, -1 << 20);
    } else if (k == LogicalKeyboardKey.end) {
      _move(items, 1 << 20);
    } else if (k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.numpadEnter) {
      final f = _tried;
      if (f != null) {
        _choose(f);
      } else {
        _close();
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _move(List<_Item> items, int by) {
    final rows = [
      for (final (i, it) in items.indexed)
        if (it is _FontItem) i,
    ];
    if (rows.isEmpty) return;
    final at = rows.indexOf(_cursor);
    final cur = at >= 0 && _isCurrent((items[_cursor] as _FontItem).info)
        ? at
        : rows.indexWhere((i) => _isCurrent((items[i] as _FontItem).info));
    final next = cur < 0
        ? (by > 0 ? 0 : rows.length - 1)
        : (cur + by).clamp(0, rows.length - 1);
    _hover?.cancel();
    _cursor = rows[next];
    _try((items[_cursor] as _FontItem).info);
    _reveal(items, rows[next]);
  }

  bool _isCurrent(FontFamilyInfo f) =>
      _tried == null ? f.matches(_original) : _sameEntry(f, _tried);

  void _reveal(List<_Item> items, int index) {
    if (!_scroll.hasClients) return;
    var top = 0.0;
    for (var i = 0; i < index; i++) {
      top += items[i].height;
    }
    final bottom = top + items[index].height;
    final p = _scroll.position;
    if (top < p.pixels) {
      _scroll.jumpTo(top.clamp(0, p.maxScrollExtent));
    } else if (bottom > p.pixels + p.viewportDimension) {
      _scroll.jumpTo(
        (bottom - p.viewportDimension).clamp(0, p.maxScrollExtent),
      );
    }
  }

  // ---------------------------------------------------------- list

  List<_Item> _items(
    AppLocalizations l,
    AsyncValue<List<FontFamilyInfo>> app,
    AsyncValue<List<FontFamilyInfo>> system,
  ) {
    final rowHeight = widget.compact || _touch ? 60.0 : 52.0;
    final query = _search.text.trim();
    final appFonts = app.value ?? const <FontFamilyInfo>[];
    final sysFonts = system.value ?? const <FontFamilyInfo>[];
    final appNames = {for (final f in appFonts) f.family.toLowerCase()};
    final sysNames = {for (final f in sysFonts) f.family.toLowerCase()};
    _FontItem row(FontFamilyInfo f, {bool always = false}) => _FontItem(
      f,
      height: rowHeight,
      showSource:
          always ||
          (f.source == FontSource.system ? appNames : sysNames).contains(
            f.family.toLowerCase(),
          ),
    );
    bool hit(FontFamilyInfo f) => query.isEmpty || vnContains(f.family, query);

    final out = <_Item>[];
    if (query.isEmpty) {
      final byId = {
        for (final f in [...appFonts, ...sysFonts]) _idOf(f): f,
      };
      // Rows reuse the list entry, so the current mark appears in its group
      // and here; arrows continue from the first one.
      final recent = [for (final id in _recent) ?byId[id]];
      if (recent.isNotEmpty) {
        out
          ..add(_HeaderItem(l.fontGroupRecent))
          ..addAll(recent.map((f) => row(f, always: true)));
      }
    }

    final appHits = appFonts.where(hit).toList();
    if (app.hasError) {
      out.add(const _NoticeItem(_Notice.appError));
    } else if (appHits.isNotEmpty) {
      out.add(_HeaderItem(l.fontGroupApp(appHits.length)));
      if (query.isEmpty) {
        final left = {...appHits};
        for (final MapEntry(key: g, value: names) in _groups.entries) {
          final fonts = [
            for (final n in names) ...appHits.where((f) => f.family == n),
          ];
          if (fonts.isEmpty) continue;
          out
            ..add(_HeaderItem(_groupName(l, g), sub: true))
            ..addAll(fonts.map(row));
          left.removeAll(fonts);
        }
        out.addAll(left.map(row));
      } else {
        out.addAll(appHits.map(row));
      }
    }

    final sysHits = sysFonts.where(hit).toList();
    if (system.hasError && !system.isLoading) {
      out.add(const _NoticeItem(_Notice.systemError));
    } else if (!system.hasValue) {
      out.add(const _NoticeItem(_Notice.scanning));
    } else if (sysHits.isNotEmpty) {
      out
        ..add(_HeaderItem(l.fontGroupSystem(sysHits.length), system: true))
        ..addAll(sysHits.map(row));
    }
    return out;
  }

  static String _groupName(AppLocalizations l, _Group g) => switch (g) {
    _Group.bold => l.fontGroupBold,
    _Group.sans => l.fontGroupSans,
    _Group.serif => l.fontGroupSerif,
    _Group.hand => l.fontGroupHand,
    _Group.decor => l.fontGroupDecor,
  };

  String get _previewText {
    if (!_ownText) return _sample;
    final s = widget.clip.text!.content.replaceAll('\n', ' ').trim();
    return s.characters.length <= 30 ? s : s.characters.take(30).toString();
  }

  // ---------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final app = ref.watch(bundledFontsProvider);
    final system = ref.watch(systemFontsProvider);
    final items = _items(l, app, system);
    final hasFonts = items.any((i) => i is _FontItem);
    final tried = _tried;
    if (!_revealed && hasFonts) {
      // Opens on the font in use.
      _revealed = true;
      final at = items.indexWhere((i) => i is _FontItem && _isCurrent(i.info));
      if (at > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _reveal(items, at);
        });
      }
    }

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, e) => _onKey(items, e),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: t.panelPadding,
              vertical: AcSpace.s2,
            ),
            child: Row(
              children: [
                if (!widget.compact)
                  AcIconButton(
                    key: const ValueKey('font-picker-back'),
                    icon: Icons.chevron_left,
                    tooltip: l.cancel,
                    shortcut: 'Esc',
                    onPressed: _close,
                  )
                else
                  TextButton(
                    key: const ValueKey('font-picker-back'),
                    onPressed: _close,
                    child: Text(l.cancel),
                  ),
                Expanded(
                  child: Text(
                    l.fontPickerTitle,
                    style: t.text.titleS,
                    textAlign: widget.compact ? TextAlign.center : null,
                  ),
                ),
                if (widget.compact || _touch)
                  TextButton(
                    key: const ValueKey('font-picker-done'),
                    onPressed: tried == null ? _close : () => _choose(tried),
                    child: Text(l.fontDone),
                  ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: t.panelPadding),
            child: TextField(
              key: const ValueKey('font-search'),
              controller: _search,
              focusNode: _focus,
              style: t.text.body,
              decoration: InputDecoration(
                isDense: true,
                hintText: l.fontSearchHint,
                prefixIcon: const Icon(Icons.search, size: 16),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) {
                setState(() {});
                if (_scroll.hasClients) _scroll.jumpTo(0);
              },
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: t.panelPadding,
              vertical: AcSpace.s3,
            ),
            child: SegmentedButton<bool>(
              key: const ValueKey('font-preview-mode'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, label: Text(l.fontPreviewSample)),
                ButtonSegment(value: true, label: Text(l.fontPreviewText)),
              ],
              selected: {_ownText},
              onSelectionChanged: (v) {
                setState(() => _ownText = v.first);
                _prefs?.set(_previewKey, v.first);
              },
            ),
          ),
          Expanded(
            child: !hasFonts && _search.text.trim().isNotEmpty
                ? AcEmptyState(
                    icon: Icons.search_off,
                    title: l.fontNoResult(_search.text.trim()),
                    description: system.isLoading ? l.fontSystemScanning : null,
                    action: TextButton(
                      key: const ValueKey('font-clear-search'),
                      onPressed: () => setState(_search.clear),
                      child: Text(l.fontClearSearch),
                    ),
                  )
                : ListView.builder(
                    key: const ValueKey('font-list'),
                    controller: _scroll,
                    itemCount: items.length,
                    itemExtentBuilder: (i, _) =>
                        i < items.length ? items[i].height : null,
                    itemBuilder: (context, i) => switch (items[i]) {
                      final _HeaderItem h => _header(l, t, h, system.isLoading),
                      final _NoticeItem n => _notice(l, t, n.notice),
                      final _FontItem f => _row(l, t, f),
                    },
                  ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: t.panelPadding,
              vertical: AcSpace.s2,
            ),
            child: Text(
              tried != null
                  ? l.fontTrying(tried.family)
                  : (_touch ? '' : l.fontKeysHint),
              key: const ValueKey('font-picker-status'),
              overflow: TextOverflow.ellipsis,
              style: t.text.caption.copyWith(color: t.colors.text3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(AppLocalizations l, AcTokens t, _HeaderItem h, bool scanning) {
    final text = Text(
      h.text,
      style: h.sub
          ? t.text.caption.copyWith(color: t.colors.text3)
          : t.text.label.copyWith(color: t.colors.text1),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        t.panelPadding,
        AcSpace.s3,
        h.system ? t.panelPadding : 0,
        0,
      ),
      child: !h.system
          ? text
          : Row(
              children: [
                Expanded(child: text),
                InkWell(
                  key: const ValueKey('font-rescan'),
                  canRequestFocus: false,
                  onTap: scanning ? null : _rescan,
                  child: Text(
                    scanning ? l.fontRescanning : '↻ ${l.fontRescan}',
                    style: t.text.caption.copyWith(color: t.colors.text2),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _notice(AppLocalizations l, AcTokens t, _Notice n) => Padding(
    padding: EdgeInsets.symmetric(horizontal: t.panelPadding),
    child: Row(
      children: [
        Expanded(
          child: Text(switch (n) {
            _Notice.scanning => l.fontSystemScanning,
            _Notice.systemError => l.fontSystemError,
            _Notice.appError => l.fontAppError,
          }, style: t.text.caption.copyWith(color: t.colors.text3)),
        ),
        if (n != _Notice.scanning)
          TextButton(
            onPressed: () => ref.invalidate(
              n == _Notice.appError
                  ? bundledFontsProvider
                  : systemFontsProvider,
            ),
            child: Text(l.retry),
          ),
      ],
    ),
  );

  Widget _row(AppLocalizations l, AcTokens t, _FontItem item) {
    final f = item.info;
    final weight = f.nearestWeight(_original.weight);
    final current = _isCurrent(f);
    final caption = t.text.caption.copyWith(color: t.colors.text3);
    final source = f.source == FontSource.system
        ? l.fontSourceSystem
        : l.fontSourceApp;
    return MouseRegion(
      onEnter: _touch ? null : (_) => _onHover(f),
      onExit: (_) => _hover?.cancel(),
      child: InkWell(
        key: ValueKey('font-row-${_idOf(f)}'),
        canRequestFocus: false,
        onTap: () => widget.compact || _touch ? _try(f) : _choose(f),
        child: Container(
          color: current ? t.colors.accentSoft : null,
          padding: EdgeInsets.symmetric(horizontal: t.panelPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                spacing: AcSpace.s2,
                children: [
                  Expanded(child: _name(t, f.family)),
                  if (!f.faceFor(weight).supportsVietnamese)
                    Text(
                      l.fontNoVietnamese,
                      style: caption.copyWith(color: t.colors.warning),
                    ),
                  Text(
                    [
                      if (item.showSource) source,
                      l.fontWeights(f.weights.length),
                    ].join(' · '),
                    style: caption,
                  ),
                  if (f.matches(_original))
                    Icon(Icons.check, size: 14, color: t.colors.accent),
                ],
              ),
              FontText(
                _previewText,
                info: f,
                weight: weight,
                loadingColor: t.colors.border,
                style: t.text.body.copyWith(
                  fontSize: 18,
                  height: 1.3,
                  color: t.colors.text1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Name with the searched part in bold.
  Widget _name(AcTokens t, String name) {
    final style = t.text.bodyS.copyWith(color: t.colors.text2);
    final q = foldVietnamese(_search.text.trim());
    final folded = foldVietnamese(name);
    final at = q.isEmpty || folded.length != name.length
        ? -1
        : folded.indexOf(q);
    if (at < 0) {
      return Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: name.substring(0, at)),
          TextSpan(
            text: name.substring(at, at + q.length),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: t.colors.text1,
            ),
          ),
          TextSpan(text: name.substring(at + q.length)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

/// Asked before keeping a font without full Vietnamese support. The engine
/// only reports yes/no, so the missing characters are not listed.
class MissingGlyphDialog extends StatelessWidget {
  const MissingGlyphDialog({super.key, required this.family});

  final String family;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      key: const ValueKey('missing-glyph-dialog'),
      title: Text(l.missingGlyphTitle),
      content: SizedBox(width: 420, child: Text(l.missingGlyphBody(family))),
      actions: [
        TextButton(
          key: const ValueKey('missing-glyph-use'),
          onPressed: () => Navigator.pop(context, true),
          child: Text(l.missingGlyphUse),
        ),
        FilledButton(
          key: const ValueKey('missing-glyph-other'),
          autofocus: true,
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.missingGlyphOther),
        ),
      ],
    );
  }
}
