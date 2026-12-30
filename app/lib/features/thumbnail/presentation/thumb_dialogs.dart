// Names, saving a layout, comparison and export of thumbnails.

import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/platform/system_shell.dart';
import '../../../core/settings/prefs_store.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/subclip_names.dart';
import '../../editor/presentation/inspector/inspector_fields.dart';
import '../../media/domain/media_item.dart';
import '../../projects/application/projects_controller.dart';
import '../application/thumb_controller.dart';
import '../application/thumb_export.dart';
import '../domain/thumb_model.dart';
import 'thumb_layers_panel.dart' show layerName;
import 'thumb_variants_panel.dart' show ThumbView;

const maxTemplateName = 50;

Future<String?> askThumbName(
  BuildContext context, {
  required String title,
  required String name,
  bool Function(String)? taken,
}) => showDialog<String>(
  context: context,
  builder: (_) => _NameDialog(title: title, name: name, taken: taken),
);

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.name, this.taken});

  final String title, name;
  final bool Function(String)? taken;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(
    text: widget.name,
  )..selection = TextSelection(baseOffset: 0, extentOffset: widget.name.length);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final n = _name.text.trim();
    final taken = n.isNotEmpty && (widget.taken?.call(n) ?? false);
    final ok = n.isNotEmpty && !taken;
    void done() => Navigator.pop(context, n);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const ValueKey('thumb-name'),
        controller: _name,
        autofocus: true,
        maxLength: maxTemplateName,
        decoration: InputDecoration(
          errorText: taken ? l.thTemplateNameTaken : null,
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: ok ? (_) => done() : null,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(onPressed: ok ? done : null, child: Text(l.save)),
      ],
    );
  }
}

Future<void> showSaveTemplate(BuildContext context, String projectId) =>
    showDialog<void>(
      context: context,
      builder: (_) => _SaveTemplate(projectId: projectId),
    );

class _SaveTemplate extends ConsumerStatefulWidget {
  const _SaveTemplate({required this.projectId});

  final String projectId;

  @override
  ConsumerState<_SaveTemplate> createState() => _SaveTemplateState();
}

class _SaveTemplateState extends ConsumerState<_SaveTemplate> {
  final _name = TextEditingController();
  late String _creator =
      ref.read(editorControllerProvider(widget.projectId)).value?.creatorId ??
      ref.read(creatorsProvider).first;
  late final _keep = {
    for (final l
        in ref.read(thumbProvider(widget.projectId)).current?.layers ??
            const <ThumbLayer>[])
      if (l.isText && l.slot == 'label') l.id,
  };

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(thumbProvider(widget.projectId));
    final c = ref.read(thumbProvider(widget.projectId).notifier);
    final n = _name.text.trim();
    final taken = n.isNotEmpty && c.nameTaken(n, _creator);
    final creators = {_creator, ...ref.watch(creatorsProvider)};
    return AlertDialog(
      title: Text(l.thTemplateSaveTitle),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('thumb-template-name'),
                controller: _name,
                autofocus: true,
                maxLength: maxTemplateName,
                decoration: InputDecoration(
                  labelText: l.thTemplateName,
                  errorText: taken ? l.thTemplateNameTaken : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
              InspectorRow(
                label: l.thCreator,
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _creator,
                  items: [
                    for (final x in creators)
                      DropdownMenuItem(value: x, child: Text(x)),
                  ],
                  onChanged: (x) => setState(() => _creator = x!),
                ),
              ),
              Text(
                l.thTemplateSaveHint,
                style: t.text.bodyS.copyWith(color: t.colors.text2),
              ),
              const SizedBox(height: AcSpace.s3),
              for (final x in s.current?.layers ?? const <ThumbLayer>[])
                if (x.isText && x.text.trim().isNotEmpty)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${l.thTemplateKeepText}: ${layerName(l, x)}'),
                    value: _keep.contains(x.id),
                    onChanged: (on) => setState(
                      () => on! ? _keep.add(x.id) : _keep.remove(x.id),
                    ),
                  ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('thumb-template-ok'),
          onPressed: n.isEmpty || taken
              ? null
              : () async {
                  final nav = Navigator.of(context);
                  if (await c.saveTemplate(
                    name: n,
                    creator: _creator,
                    keepText: _keep,
                  )) {
                    nav.pop();
                  }
                },
          child: Text(l.save),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ compare

Future<void> showThumbCompare(BuildContext context, String projectId) =>
    showDialog<void>(
      context: context,
      builder: (_) => ThumbCompare(projectId: projectId),
    );

class ThumbCompare extends ConsumerStatefulWidget {
  const ThumbCompare({super.key, required this.projectId});

  final String projectId;

  @override
  ConsumerState<ThumbCompare> createState() => _ThumbCompareState();
}

class _ThumbCompareState extends ConsumerState<ThumbCompare> {
  static const _max = 6;
  late final _shown = {
    for (final v
        in ref.read(thumbProvider(widget.projectId)).doc.variants.take(_max))
      v.id,
  };
  double? _width = 360;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(thumbProvider(widget.projectId));
    final c = ref.read(thumbProvider(widget.projectId).notifier);
    return Dialog.fullscreen(
      child: Padding(
        padding: const EdgeInsets.all(AcSpace.s5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AcSpace.s4,
          children: [
            Row(
              spacing: AcSpace.s3,
              children: [
                Expanded(child: Text(l.thCompare, style: t.text.titleS)),
                for (final (w, name) in [
                  (168.0, '168 px'),
                  (360.0, '360 px'),
                  (null, l.thFullSize),
                ])
                  ChoiceChip(
                    key: ValueKey('thumb-compare-${w?.round() ?? 'full'}'),
                    label: Text(name),
                    selected: _width == w,
                    onSelected: (_) => setState(() => _width = w),
                  ),
                IconButton(
                  key: const ValueKey('thumb-compare-close'),
                  tooltip: l.thClose,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Wrap(
              spacing: AcSpace.s2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  l.thCompareHint,
                  style: t.text.bodyS.copyWith(color: t.colors.text2),
                ),
                for (final v in s.doc.variants)
                  FilterChip(
                    label: Text(v.name),
                    selected: _shown.contains(v.id),
                    onSelected: !_shown.contains(v.id) && _shown.length >= _max
                        ? null
                        : (on) => setState(
                            () => on ? _shown.add(v.id) : _shown.remove(v.id),
                          ),
                  ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                child: SingleChildScrollView(
                  scrollDirection: _width == null
                      ? Axis.horizontal
                      : Axis.vertical,
                  child: Wrap(
                    direction: _width == null ? Axis.vertical : Axis.horizontal,
                    spacing: AcSpace.s5,
                    runSpacing: AcSpace.s5,
                    children: [
                      for (final v in s.doc.variants)
                        if (_shown.contains(v.id))
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Real pixels of the screen, as a site shows it.
                              ThumbView(
                                v,
                                c.assets,
                                key: ValueKey('thumb-compared-${v.id}'),
                                width:
                                    _width ??
                                    v.size.width /
                                        MediaQuery.devicePixelRatioOf(context),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: l.thChoose,
                                    onPressed: () {
                                      c.endEdit();
                                      c.choose(v.id);
                                    },
                                    icon: Icon(
                                      s.doc.chosenId == v.id
                                          ? Icons.star
                                          : Icons.star_border,
                                      color: s.doc.chosenId == v.id
                                          ? t.colors.accent
                                          : null,
                                    ),
                                  ),
                                  Text(v.name, style: t.text.bodyS),
                                ],
                              ),
                            ],
                          ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- export

Future<void> showThumbExport(BuildContext context, String projectId) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ThumbExportDialog(projectId: projectId),
    );

class ThumbExportDialog extends ConsumerStatefulWidget {
  const ThumbExportDialog({super.key, required this.projectId});

  final String projectId;

  @override
  ConsumerState<ThumbExportDialog> createState() => _ThumbExportDialogState();
}

class _ThumbExportDialogState extends ConsumerState<ThumbExportDialog> {
  static const _folderKey = 'thumb.folder';
  static const _limitKey = 'thumb.limitMB';

  late final Set<String> _chosen;
  ThumbFormat _format = ThumbFormat.jpg;
  double _quality = 90;
  double _limitMb = 2;
  String _dir = '';
  bool _running = false;
  final _results = <String, String>{};
  final _failed = <String>{};
  String? _lastFile;

  @override
  void initState() {
    super.initState();
    final s = ref.read(thumbProvider(widget.projectId));
    _chosen = {?(s.doc.chosenId ?? s.currentId)};
    final first = s.doc.variant(_chosen.firstOrNull);
    if (first?.json['exportAs'] == 'png') _format = ThumbFormat.png;
    _dir = _defaultFolder();
    final prefs = ref.read(prefsStoreProvider).value;
    _limitMb = prefs?.get<num>(_limitKey)?.toDouble() ?? 2;
    final saved = prefs?.get<String>(_folderKey);
    if (saved != null && Directory(saved).existsSync()) _dir = saved;
  }

  /// Beside the first video of the project.
  String _defaultFolder() {
    final s = ref.read(editorControllerProvider(widget.projectId)).value;
    for (final m in s?.media ?? const <MediaItem>[]) {
      if (m.kind != MediaKind.video || !p.isAbsolute(m.locator)) continue;
      final d = p.dirname(m.locator);
      if (!m.offline && Directory(d).existsSync()) return d;
    }
    return ref.read(systemShellProvider).defaultExportFolder();
  }

  String _name(ThumbVariant v) {
    final e = ref.read(editorControllerProvider(widget.projectId)).value;
    final name = thumbFileName(
      v,
      projectName: e?.name ?? '',
      subclips: e?.subclips ?? const [],
      liveDate:
          e?.highlight.liveDate ??
          ((e?.hasParts ?? false) && e?.highlight.createdAt != null
              ? liveDateOf(e!.highlight.createdAt!)
              : null),
      taken: (n) =>
          ['png', 'jpg'].any((x) => File(p.join(_dir, '$n.$x')).existsSync()),
    );
    final clean = cleanTitleForName(name, max: 150);
    return clean.isEmpty ? 'thumb' : clean;
  }

  static String _mb(num bytes) => (bytes / 1e6).toStringAsFixed(1);

  Future<OverLimit> _over(ThumbFormat f, int bytes) async {
    if (!mounted) return OverLimit.skip;
    final l = AppLocalizations.of(context);
    final png = f == ThumbFormat.png;
    final limit = _limitMb.toStringAsFixed(1);
    return await showDialog<OverLimit>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            content: Text(
              png
                  ? l.thOverPng(_mb(bytes), limit)
                  : l.thOverJpg(_mb(bytes), limit),
            ),
            actions: [
              if (!png)
                TextButton(
                  onPressed: () => Navigator.pop(context, OverLimit.skip),
                  child: Text(l.thSkip),
                ),
              if (png)
                TextButton(
                  key: const ValueKey('thumb-to-jpg'),
                  onPressed: () => Navigator.pop(context, OverLimit.toJpg),
                  child: Text(l.thToJpg),
                ),
              FilledButton(
                key: const ValueKey('thumb-save-over'),
                onPressed: () => Navigator.pop(context, OverLimit.save),
                child: Text(png ? l.thSavePng : l.thSaveAnyway),
              ),
            ],
          ),
        ) ??
        OverLimit.skip;
  }

  Future<void> _run() async {
    final l = AppLocalizations.of(context);
    final c = ref.read(thumbProvider(widget.projectId).notifier);
    final s = ref.read(thumbProvider(widget.projectId));
    setState(() {
      _running = true;
      _results.clear();
      _failed.clear();
    });
    // One after the other: a big page takes some memory.
    for (final v in s.doc.variants) {
      if (!_chosen.contains(v.id)) continue;
      try {
        final r = await exportThumb(
          v,
          c.assets,
          format: _format,
          quality: _quality.round(),
          maxBytes: (_limitMb * 1e6).round(),
          dir: _dir,
          name: _name(v),
          overLimit: _over,
        );
        if (r != null) {
          _lastFile = r.path;
          _results[v.id] = [
            l.thDone(p.basename(r.path), '${_mb(r.bytes)} MB'),
            if (r.quality != null && r.quality! < _quality.round())
              l.thLowered(r.quality!),
          ].join(' · ');
        }
      } on Object catch (e) {
        debugPrint('thumbnail export: ${e.runtimeType}');
        _failed.add(v.id);
        _results[v.id] = l.thExportFailed(v.name);
      }
      if (!mounted) return;
      setState(() {});
    }
    setState(() => _running = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(thumbProvider(widget.projectId));
    final c = ref.read(thumbProvider(widget.projectId).notifier);
    final n = s.doc.variants.where((v) => _chosen.contains(v.id)).length;
    return AlertDialog(
      title: Text(l.thExportTitle),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final v in s.doc.variants)
                CheckboxListTile(
                  key: ValueKey('thumb-export-${v.id}'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _chosen.contains(v.id),
                  onChanged: _running
                      ? null
                      : (on) => setState(
                          () => on! ? _chosen.add(v.id) : _chosen.remove(v.id),
                        ),
                  secondary: ThumbView(v, c.assets, width: 80, maxHeight: 60),
                  title: Text(v.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _results[v.id] ??
                            '${_name(v)}.${_format.name} · '
                                '${v.size.width.round()}×'
                                '${v.size.height.round()}',
                        style: t.text.caption.copyWith(
                          color: _failed.contains(v.id)
                              ? t.colors.danger
                              : t.colors.text2,
                        ),
                      ),
                      for (final warn in [
                        if (v.layers.isEmpty) l.thEmptyVariant,
                        if (v.emptySlots > 0) l.thEmptyWarn(v.emptySlots),
                        if (v.layers.any((x) => !x.hidden && v.upscaled(x)))
                          l.thUpscaled,
                      ])
                        Text(
                          warn,
                          style: t.text.caption.copyWith(
                            color: t.colors.warning,
                          ),
                        ),
                    ],
                  ),
                ),
              const Divider(),
              InspectorRow(
                label: l.thFormat,
                child: Wrap(
                  spacing: AcSpace.s2,
                  children: [
                    for (final f in ThumbFormat.values)
                      ChoiceChip(
                        key: ValueKey('thumb-format-${f.name}'),
                        label: Text(f.name.toUpperCase()),
                        selected: _format == f,
                        onSelected: _running
                            ? null
                            : (_) => setState(() => _format = f),
                      ),
                  ],
                ),
              ),
              if (_format == ThumbFormat.jpg)
                InspectorRow(
                  label: l.thQuality,
                  child: Row(
                    children: [
                      Expanded(
                        child: Slider(
                          value: _quality,
                          min: 60,
                          max: 100,
                          divisions: 40,
                          onChanged: _running
                              ? null
                              : (v) => setState(() => _quality = v),
                        ),
                      ),
                      Text('${_quality.round()}'),
                    ],
                  ),
                ),
              InspectorRow(
                label: l.thLimit,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: NumberField(
                    key: const ValueKey('thumb-limit'),
                    value: _limitMb,
                    text: _limitMb.toStringAsFixed(1),
                    suffix: 'MB',
                    step: .5,
                    min: .2,
                    max: 50,
                    width: 90,
                    enabled: !_running,
                    onCommit: (v) {
                      setState(() => _limitMb = v);
                      ref.read(prefsStoreProvider).value?.set(_limitKey, v);
                    },
                  ),
                ),
              ),
              InspectorRow(
                label: l.thFolder,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _dir,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.text.bodyS,
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('thumb-folder'),
                      onPressed: _running
                          ? null
                          : () async {
                              final d = await ref
                                  .read(systemShellProvider)
                                  .pickFolder(initial: _dir);
                              if (d == null || !mounted) return;
                              setState(() => _dir = d);
                              ref
                                  .read(prefsStoreProvider)
                                  .value
                                  ?.set(_folderKey, d);
                            },
                      child: Text(l.thFolderPick),
                    ),
                  ],
                ),
              ),
              if (_running) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
      actions: [
        if (_lastFile case final f?)
          TextButton(
            onPressed: () => ref.read(systemShellProvider).revealInFolder(f),
            child: Text(l.thReveal),
          ),
        TextButton(
          key: const ValueKey('thumb-export-close'),
          onPressed: _running ? null : () => Navigator.pop(context),
          child: Text(l.thClose),
        ),
        FilledButton(
          key: const ValueKey('thumb-export-run'),
          onPressed: _running || n == 0 ? null : _run,
          child: Text(l.thExportDo(n)),
        ),
      ],
    );
  }
}
