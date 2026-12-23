// Text layer and font types of the engine contract (engine-api.md 6.7).

/// Template of a text clip (`text.preset`).
abstract final class TextPresets {
  /// Highlight title: white text, yellow brush strip, max. 2 lines.
  static const highlightTitle = 'hl_yellow_v1';

  /// Karaoke subtitle (`words` instead of `content`).
  static const karaoke = 'hl_sub_karaoke_v1';
}

/// `textLayout.flags`.
abstract final class TextFlags {
  static const titleTooLong = 'title_too_long';
  static const captionTooWide = 'caption_too_wide';
}

/// `source` of a font.
enum FontSource {
  /// Shipped with the app.
  bundled,

  /// Installed on this machine (only referenced, never copied).
  system;

  static FontSource parse(Object? s) => s == 'system' ? system : bundled;
}

/// Font reference stored in a text clip.
class FontRef {
  const FontRef({
    required this.family,
    required this.weight,
    this.italic = false,
    this.source = FontSource.bundled,
    this.path,
    this.faceIndex = 0,
    this.postscriptName,
  });

  factory FontRef.fromJson(Map<Object?, Object?> j) => FontRef(
    family: j['family'] as String? ?? '',
    weight: (j['weight'] as num?)?.toInt() ?? 400,
    italic: j['italic'] as bool? ?? false,
    source: FontSource.parse(j['source']),
    path: j['path'] as String?,
    faceIndex: (j['faceIndex'] as num?)?.toInt() ?? 0,
    postscriptName: j['postscriptName'] as String?,
  );

  final String family;
  final int weight;
  final bool italic;
  final FontSource source;

  /// System fonts only: where the engine finds the face.
  final String? path;
  final int faceIndex;
  final String? postscriptName;

  bool get isSystem => source == FontSource.system;

  Map<String, Object?> toJson() => {
    'family': family,
    'weight': weight,
    'italic': italic,
    'source': source.name,
    if (isSystem) ...{
      'path': ?path,
      'faceIndex': faceIndex,
      'postscriptName': ?postscriptName,
    },
  };

  /// Same family from the same source (weight ignored).
  bool sameFamily(FontRef other) =>
      source == other.source &&
      family.toLowerCase() == other.family.toLowerCase();

  @override
  bool operator ==(Object other) =>
      other is FontRef &&
      sameFamily(other) &&
      other.weight == weight &&
      other.italic == italic &&
      other.path == path &&
      other.faceIndex == faceIndex;

  @override
  int get hashCode => Object.hash(family.toLowerCase(), weight, italic, source);

  @override
  String toString() => 'FontRef($family $weight ${source.name})';
}

/// One face of [FontFamilyInfo.faces].
class FontFaceInfo {
  const FontFaceInfo({
    required this.path,
    required this.weight,
    this.faceIndex = 0,
    this.style = '',
    this.postscriptName = '',
    this.italic = false,
    this.supportsVietnamese = true,
    this.weightRange,
  });

  factory FontFaceInfo.fromJson(Map<Object?, Object?> j) {
    final range = j['weightRange'];
    return FontFaceInfo(
      path: j['path'] as String? ?? '',
      weight: (j['weight'] as num?)?.toInt() ?? 400,
      faceIndex: (j['faceIndex'] as num?)?.toInt() ?? 0,
      style: j['style'] as String? ?? '',
      postscriptName: j['postscriptName'] as String? ?? '',
      italic: j['italic'] as bool? ?? false,
      supportsVietnamese: j['supportsVietnamese'] as bool? ?? true,
      weightRange: range is List && range.length == 2
          ? ((range[0] as num).toInt(), (range[1] as num).toInt())
          : null,
    );
  }

  final String path;
  final int weight;
  final int faceIndex;
  final String style;
  final String postscriptName;
  final bool italic;
  final bool supportsVietnamese;

  /// `wght` axis range of a variable font.
  final (int, int)? weightRange;

  /// 0 when this face draws [w] exactly.
  int distanceTo(int w) {
    final r = weightRange;
    if (r == null) return (weight - w).abs();
    if (w < r.$1) return r.$1 - w;
    return w > r.$2 ? w - r.$2 : 0;
  }
}

/// One entry of `ac_font_list_start`.
class FontFamilyInfo {
  FontFamilyInfo({
    required this.family,
    required this.source,
    required this.faces,
  });

  factory FontFamilyInfo.fromJson(Map<Object?, Object?> j) => FontFamilyInfo(
    family: j['family'] as String? ?? '',
    source: FontSource.parse(j['source']),
    faces: [
      for (final f in (j['faces'] as List? ?? const []))
        FontFaceInfo.fromJson(f as Map),
    ],
  );

  /// Parses a task result `{"families":[..]}`; families without a usable
  /// face are dropped.
  static List<FontFamilyInfo> listFromJson(Map<String, Object?>? json) => [
    for (final f in (json?['families'] as List? ?? const []))
      if (FontFamilyInfo.fromJson(f as Map) case final info
          when info.family.isNotEmpty && info.faces.isNotEmpty)
        info,
  ];

  final String family;
  final FontSource source;
  final List<FontFaceInfo> faces;

  /// Upright faces; the italic ones only when the family has nothing else.
  /// The app has no italic switch, so these are the faces it can draw with.
  late final List<FontFaceInfo> usableFaces = () {
    final upright = [
      for (final f in faces)
        if (!f.italic) f,
    ];
    return upright.isEmpty ? faces : upright;
  }();

  /// Weights the font really has (no synthetic bold, F-015 2a.5).
  late final List<int> weights = () {
    final out = <int>{};
    for (final f in usableFaces) {
      final r = f.weightRange;
      if (r == null) {
        out.add(f.weight);
        continue;
      }
      final before = out.length;
      for (var w = 100; w <= 900; w += 100) {
        if (w >= r.$1 && w <= r.$2) out.add(w);
      }
      if (out.length == before) out.add(f.weight);
    }
    return out.toList()..sort();
  }();

  late final bool supportsVietnamese = usableFaces.every(
    (f) => f.supportsVietnamese,
  );

  /// Closest available weight, the bolder one on a tie (F-015 2a.5).
  int nearestWeight(int wanted) {
    var best = weights.first;
    for (final w in weights) {
      if ((w - wanted).abs() <= (best - wanted).abs()) best = w;
    }
    return best;
  }

  static final _widthStyle = RegExp(
    'narrow|condensed|compressed|expanded|extended',
    caseSensitive: false,
  );

  /// Face for [weight]. Some families mix widths (Windows lists Arial Narrow
  /// under Arial): among equal weights the normal width wins.
  FontFaceInfo faceFor(int weight) {
    int rank(FontFaceInfo f) =>
        f.distanceTo(weight) * 2 + (_widthStyle.hasMatch(f.style) ? 1 : 0);
    var best = usableFaces.first;
    for (final f in usableFaces) {
      if (rank(f) < rank(best)) best = f;
    }
    return best;
  }

  /// Reference to store for the weight closest to [wanted].
  FontRef refFor(int wanted) {
    final weight = nearestWeight(wanted);
    final face = faceFor(weight);
    return source == FontSource.bundled
        ? FontRef(family: family, weight: weight, italic: face.italic)
        : FontRef(
            family: family,
            weight: weight,
            italic: face.italic,
            source: source,
            path: face.path,
            faceIndex: face.faceIndex,
            postscriptName: face.postscriptName,
          );
  }

  bool matches(FontRef r) =>
      source == r.source && family.toLowerCase() == r.family.toLowerCase();
}

/// `textLayout`: how the engine lays out a text clip (canvas 1080 units).
class TextLayoutInfo {
  const TextLayoutInfo({
    required this.lines,
    required this.font,
    this.flags = const {},
    this.fontFallback = false,
  });

  factory TextLayoutInfo.fromJson(Map<Object?, Object?> j) => TextLayoutInfo(
    lines: (j['lines'] as List? ?? const []).cast<String>(),
    flags: {...(j['flags'] as List? ?? const []).cast<String>()},
    font: FontRef.fromJson(j['font'] as Map? ?? const {}),
    fontFallback: j['fontFallback'] as bool? ?? false,
  );

  final List<String> lines;
  final Set<String> flags;

  /// Font actually drawn: the substitute when [fontFallback].
  final FontRef font;

  /// The wanted font is not on this machine.
  final bool fontFallback;

  bool get titleTooLong => flags.contains(TextFlags.titleTooLong);
}

/// One `font_missing` warning of `ac_project_open` (same fields as
/// `AC_EVENT_FONT_MISSING`).
class MissingFont {
  const MissingFont({
    required this.font,
    required this.fallback,
    required this.clipIds,
  });

  factory MissingFont.fromJson(Map<Object?, Object?> j) => MissingFont(
    font: FontRef.fromJson(j['font'] as Map? ?? const {}),
    fallback: FontRef.fromJson(j['fallback'] as Map? ?? const {}),
    clipIds: (j['clipIds'] as List? ?? const []).cast<String>(),
  );

  static List<MissingFont> fromWarnings(List<Object?> warnings) => [
    for (final w in warnings)
      if (w is Map && w['code'] == 'font_missing') MissingFont.fromJson(w),
  ];

  /// Font the project asks for.
  final FontRef font;

  /// Font drawn instead.
  final FontRef fallback;
  final List<String> clipIds;
}
