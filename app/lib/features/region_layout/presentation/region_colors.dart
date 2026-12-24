import 'dart:ui';

import '../domain/region_layout.dart';

/// Tells layer [index] of [list] (drawing order) apart on both pictures and in
/// the list (F-064 item 2). By age, so a new layer or another order keeps the
/// colours of the others.
Color regionColor(List<Color> palette, List<RegionLayer> list, int index) =>
    palette[list.where((r) => r.id.compareTo(list[index].id) < 0).length %
        palette.length];

Color parseHexColor(String s) =>
    Color(0xFF000000 | (int.tryParse(s.replaceFirst('#', ''), radix: 16) ?? 0));
