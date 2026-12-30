// Left side: the variants of the set and the layouts to make them from.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/ac_theme.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../projects/application/projects_controller.dart';
import '../application/thumb_assets.dart';
import '../application/thumb_controller.dart';
import '../domain/thumb_model.dart';
import '../domain/thumb_templates.dart';
import 'thumb_dialogs.dart';
import 'thumb_painter.dart';

/// A small picture of [variant], [width] wide.
class ThumbView extends StatelessWidget {
  const ThumbView(
    this.variant,
    this.assets, {
    super.key,
    required this.width,
    this.maxHeight,
    this.places = false,
  });

  final ThumbVariant variant;
  final ThumbAssetCache assets;
  final double width;
  final double? maxHeight;

  /// Shows empty places (layouts, unfinished variants).
  final bool places;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    var size = variant.size * (width / variant.size.width);
    if (maxHeight case final h? when size.height > h) {
      size = size * (h / size.height);
    }
    return RepaintBoundary(
      child: CustomPaint(
        size: size,
        painter: ThumbPainter(
          variant,
          assets,
          labels: places ? (photo: '', title: l.thEmptyWords) : null,
          repaint: assets,
        ),
      ),
    );
  }
}

String templateName(AppLocalizations l, ThumbTemplate t) =>
    t.builtIn && t.creator.isEmpty ? l.thTemplateBlank(t.name) : t.name;

/// "Phương án N" with the first number not in use.
String freeVariantName(AppLocalizations l, ThumbDoc doc) {
  for (var n = 1; ; n++) {
    final name = l.thVariantName('$n');
    if (doc.variants.every((v) => v.name != name)) return name;
  }
}

class ThumbVariantsPanel extends ConsumerWidget {
  const ThumbVariantsPanel({super.key, required this.projectId});

  final String projectId;

  Future<void> _rename(
    BuildContext context,
    ThumbController c,
    ThumbVariant v,
  ) async {
    final l = AppLocalizations.of(context);
    final name = await askThumbName(context, title: l.thRename, name: v.name);
    if (name != null) c.renameVariant(v.id, name);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(thumbProvider(projectId));
    final c = ref.read(thumbProvider(projectId).notifier);
    final full = s.doc.variants.length >= maxVariants;
    final bad = s.badWords.isNotEmpty;
    return ListView(
      padding: const EdgeInsets.all(AcSpace.s4),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${l.thVariants} ${s.doc.variants.length}/$maxVariants',
                style: t.text.titleS,
              ),
            ),
            AcIconButton(
              key: const ValueKey('thumb-add'),
              icon: Icons.add,
              tooltip: full ? l.thVariantsFull : l.thAddVariant,
              onPressed: full
                  ? null
                  : () => c.addFrom(
                      builtInTemplates.firstWhere((t) => t.id == 'blank_16_9'),
                      name: freeVariantName(l, s.doc),
                    ),
            ),
          ],
        ),
        const SizedBox(height: AcSpace.s2),
        for (final v in s.doc.variants)
          Padding(
            key: ValueKey('thumb-variant-${v.id}'),
            padding: const EdgeInsets.only(bottom: AcSpace.s3),
            child: Material(
              color: v.id == s.currentId
                  ? t.colors.accentSoft
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(AcRadius.md),
              child: InkWell(
                onTap: () => c.show(v.id),
                child: Padding(
                  padding: const EdgeInsets.all(AcSpace.s2),
                  child: Row(
                    spacing: AcSpace.s3,
                    children: [
                      ThumbView(
                        v,
                        c.assets,
                        width: 112,
                        maxHeight: 84,
                        places: true,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              v.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.text.bodyS,
                            ),
                            if (bad && v.id == s.currentId)
                              Icon(
                                Icons.flag_outlined,
                                size: 14,
                                color: t.colors.warning,
                              ),
                            Row(
                              children: [
                                AcIconButton(
                                  key: ValueKey('thumb-star-${v.id}'),
                                  icon: s.doc.chosenId == v.id
                                      ? Icons.star
                                      : Icons.star_border,
                                  tooltip: l.thChoose,
                                  selected: s.doc.chosenId == v.id,
                                  onPressed: () {
                                    c.endEdit();
                                    c.choose(v.id);
                                  },
                                ),
                                PopupMenuButton<void>(
                                  key: ValueKey('thumb-menu-${v.id}'),
                                  iconSize: t.iconSize,
                                  tooltip: '',
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      onTap: () => _rename(context, c, v),
                                      child: Text(l.thRename),
                                    ),
                                    PopupMenuItem(
                                      enabled: !full,
                                      onTap: () => c.duplicateVariant(
                                        v.id,
                                        l.thCopyName(v.name),
                                      ),
                                      child: Text(l.thDuplicate),
                                    ),
                                    PopupMenuItem(
                                      onTap: () {
                                        c.endEdit();
                                        c.deleteVariant(v.id);
                                      },
                                      child: Text(l.thDelete),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const Divider(),
        ThumbTemplates(projectId: projectId),
        const SizedBox(height: AcSpace.s4),
        Opacity(opacity: .5, child: Text('✦ ${l.thAuto}', style: t.text.bodyS)),
      ],
    );
  }
}

class ThumbTemplates extends ConsumerStatefulWidget {
  const ThumbTemplates({super.key, required this.projectId, this.width = 108});

  final String projectId;
  final double width;

  @override
  ConsumerState<ThumbTemplates> createState() => _ThumbTemplatesState();
}

class _ThumbTemplatesState extends ConsumerState<ThumbTemplates> {
  String? _creator;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.ac;
    final s = ref.watch(thumbProvider(widget.projectId));
    final c = ref.read(thumbProvider(widget.projectId).notifier);
    final creators = {
      ...ref.watch(creatorsProvider),
      for (final x in s.templates)
        if (x.creator.isNotEmpty) x.creator,
    };
    final shown = [
      for (final x in s.templates)
        if (_creator == null || x.creator == _creator) x,
    ];
    final frame = [
      for (final v in [?s.current, ...s.doc.variants])
        for (final x in v.layers)
          if (x.isImage && x.file != null && !x.alpha) x,
    ].firstOrNull;

    /// Layout pictures show a frame of the project once there is one.
    ThumbVariant picture(ThumbTemplate x) {
      final v = ThumbVariant(x.variant);
      if (frame == null) return v;
      return v.withLayers([
        for (final e in v.layers)
          e.slot == 'photo' && e.isImage ? fillImage(e, pictureOf(frame)) : e,
      ]);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.thTemplates, style: t.text.titleS),
        const SizedBox(height: AcSpace.s2),
        Wrap(
          spacing: AcSpace.s2,
          runSpacing: AcSpace.s2,
          children: [
            for (final (id, name) in [
              (null, l.thAll),
              for (final x in creators) (x, x),
            ])
              ChoiceChip(
                label: Text(name),
                selected: _creator == id,
                onSelected: (_) => setState(() => _creator = id),
              ),
          ],
        ),
        const SizedBox(height: AcSpace.s3),
        if (shown.isEmpty)
          Text(
            l.thNoTemplates(_creator ?? ''),
            style: t.text.bodyS.copyWith(color: t.colors.text2),
          ),
        Wrap(
          spacing: AcSpace.s3,
          runSpacing: AcSpace.s3,
          children: [
            for (final x in shown)
              PopupMenuButton<void>(
                key: ValueKey('thumb-template-${x.id}'),
                tooltip: templateName(l, x),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    key: ValueKey('thumb-new-${x.id}'),
                    enabled: s.doc.variants.length < maxVariants,
                    onTap: () => c.addFrom(x, name: freeVariantName(l, s.doc)),
                    child: Text(l.thTemplateNew),
                  ),
                  PopupMenuItem(
                    key: ValueKey('thumb-apply-${x.id}'),
                    enabled: s.current != null,
                    onTap: () => c.apply(x),
                    child: Text(l.thTemplateApply),
                  ),
                  if (x.creator.isNotEmpty)
                    PopupMenuItem(
                      onTap: () => _duplicate(c, x),
                      child: Text(l.thDuplicate),
                    ),
                  if (!x.builtIn) ...[
                    PopupMenuItem(
                      onTap: () => _rename(c, x),
                      child: Text(l.thRename),
                    ),
                    PopupMenuItem(
                      onTap: () => _delete(c, x),
                      child: Text(l.thDelete),
                    ),
                  ],
                ],
                child: SizedBox(
                  width: widget.width,
                  child: Column(
                    children: [
                      ThumbView(
                        picture(x),
                        c.assets,
                        width: widget.width,
                        maxHeight: widget.width * .75,
                        places: true,
                      ),
                      const SizedBox(height: AcSpace.s1),
                      Text(
                        templateName(l, x),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.text.caption,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AcSpace.s3),
        if (s.current != null)
          OutlinedButton(
            key: const ValueKey('thumb-save-template'),
            onPressed: () => showSaveTemplate(context, widget.projectId),
            child: Text(l.thTemplateSave),
          ),
      ],
    );
  }

  Future<void> _duplicate(ThumbController c, ThumbTemplate x) async {
    final l = AppLocalizations.of(context);
    final name = await askThumbName(
      context,
      title: l.thDuplicate,
      name: l.thCopyName(x.name),
      taken: (n) => c.nameTaken(n, x.creator),
    );
    if (name != null) await c.duplicateTemplate(x, name, x.creator);
  }

  Future<void> _rename(ThumbController c, ThumbTemplate x) async {
    final l = AppLocalizations.of(context);
    final name = await askThumbName(
      context,
      title: l.thRename,
      name: x.name,
      taken: (n) => c.nameTaken(n, x.creator, except: x.id),
    );
    if (name != null) await c.renameTemplate(x, name);
  }

  Future<void> _delete(ThumbController c, ThumbTemplate x) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l.thTemplateDeleteAsk(x.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.thDelete),
          ),
        ],
      ),
    );
    if (ok == true) await c.deleteTemplate(x);
  }
}
