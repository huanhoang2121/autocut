import 'dart:ui';

import '../domain/region_layout.dart';

/// Tells layer [index] of [list] (drawing order) apart on both pictures and in
/// the list (F-064 item 2). Counted from the top, so adding a layer below keeps
/// the others.
Color regionColor(List<Color> palette, List<RegionLayer> list, int index) =>
    palette[(list.length - 1 - index) % palette.length];

Color parseHexColor(String s) =>
    Color(0xFF000000 | (int.tryParse(s.replaceFirst('#', ''), radix: 16) ?? 0));
