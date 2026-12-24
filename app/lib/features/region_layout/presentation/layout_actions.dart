// Opening the layout mode and its keys (F-064, README 6).

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/application/inspector_ui.dart';
import '../../editor/domain/clip_transform.dart';
import '../../editor/domain/timeline_model.dart';
import '../application/region_layout_controller.dart';

/// Opens the layout mode for [clip], or for the picture that is selected /
/// under the playhead.
Future<void> openLayout(
  BuildContext context,
  WidgetRef ref,
  String projectId, [
  TimelineClip? clip,
]) async {
  final s = ref.read(editorControllerProvider(projectId)).value;
  if (s == null) return;
  final l = AppLocalizations.of(context);
  TimelineClip? c = clip;
  if (c == null) {
    for (final id in s.selection) {
      final x = s.timeline.clipById(id);
      if (x != null && x.hasVideo) {
        c = x;
        break;
      }
    }
  }
  if (c == null) {
    for (final t in s.timeline.tracks) {
      if (t.kind == TrackKind.main) c = t.clipAt(s.playheadFl);
    }
  }
  if (c == null || !c.hasVideo) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.layoutNeedClip)));
    return;
  }
  final ctrl = ref.read(layoutEditProvider(projectId).notifier);
  final cropped = c.regions.isEmpty && c.transform.isTransformed;
  if (cropped) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.layoutReplaceTitle),
        content: Text(l.layoutReplaceBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('layout-replace-ok'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.layoutReplaceOk),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
  }
  ref.read(inspectorUiProvider(projectId).notifier)
    ..endCrop()
    ..closeSheet();
  ctrl.open(c);
  if (cropped && c.transform.isCropped) {
    await ctrl.add(
      ctrl.make(c.transform.crop ?? CropRect.full, l.layoutRegionN(1)),
    );
  }
}

/// Keys of the layout mode; they come before those of the editor, so Delete
/// removes a region and not the clip.
KeyEventResult onLayoutKey(LayoutEditController c, KeyEvent e) {
  if (e is KeyUpEvent) return KeyEventResult.ignored;
  final k = e.logicalKey;
  final keys = HardwareKeyboard.instance;
  final mod = keys.isControlPressed || keys.isMetaPressed;
  final r = c.selected;
  if (mod) {
    if (r == null || e is! KeyDownEvent) return KeyEventResult.ignored;
    if (k == LogicalKeyboardKey.bracketRight) {
      c.reorder(r.id, 1);
    } else if (k == LogicalKeyboardKey.bracketLeft) {
      c.reorder(r.id, -1);
    } else if (k == LogicalKeyboardKey.keyD) {
      c.duplicate(r.id);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }
  final arrow = switch (k) {
    LogicalKeyboardKey.arrowLeft => const Offset(-1, 0),
    LogicalKeyboardKey.arrowRight => const Offset(1, 0),
    LogicalKeyboardKey.arrowUp => const Offset(0, -1),
    LogicalKeyboardKey.arrowDown => const Offset(0, 1),
    _ => null,
  };
  if (arrow != null) {
    if (r == null) return KeyEventResult.ignored; // steps frames
    final n = keys.isShiftPressed ? 10 : 1;
    c.change(
      r.id,
      (x) => x.copyWith(
        box: x.box.shift(
          Offset(arrow.dx * n / c.canvas.width, arrow.dy * n / c.canvas.height),
        ),
      ),
    );
    return KeyEventResult.handled;
  }
  if (e is! KeyDownEvent) return KeyEventResult.ignored;
  if (k == LogicalKeyboardKey.escape && c.drawing) {
    c.setDrawing(false);
  } else if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.enter) {
    c.close();
  } else if (k == LogicalKeyboardKey.keyR) {
    c.setDrawing(true);
  } else if (k == LogicalKeyboardKey.delete ||
      k == LogicalKeyboardKey.backspace) {
    if (r != null) c.remove(r.id);
  } else if (k == LogicalKeyboardKey.keyH) {
    if (r != null) c.change(r.id, (x) => x.copyWith(hidden: !x.hidden));
  } else if (k == LogicalKeyboardKey.tab) {
    final list = c.regions;
    if (list.isEmpty) return KeyEventResult.handled;
    final i = list.indexWhere((x) => x.id == r?.id);
    c.select(list[(i <= 0 ? list.length : i) - 1].id);
  } else {
    return KeyEventResult.ignored;
  }
  return KeyEventResult.handled;
}
