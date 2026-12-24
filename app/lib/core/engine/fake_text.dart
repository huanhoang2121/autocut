// Text layer of FakeEngine: a font list and a rough line layout so the UI
// (title panel, font picker, missing-font notice) works without the native
// engine. Widths are estimates; the native engine is the source of truth.

import 'engine_api.dart';

/// `(family, weights, relative glyph width)` of the fonts shipped with the
/// app (engine/assets/fonts).
const _bundled = <(String, List<int>, double)>[
  ('Anton', [400], 0.72),
  ('Baloo 2', [400, 500, 600, 700, 800], 1.06),
  ('Be Vietnam Pro', [400, 700, 800], 1.1),
  ('Dancing Script', [400, 500, 600, 700], 0.8),
  ('Francois One', [400], 0.85),
  ('Lexend', [100, 200, 300, 400, 500, 600, 700, 800, 900], 1.15),
  ('Lobster', [400], 0.85),
  ('Lora', [400, 500, 600, 700], 1.02),
  ('Merriweather', [300, 400, 500, 600, 700, 800, 900], 1.12),
  ('Montserrat', [100, 200, 300, 400, 500, 600, 700, 800, 900], 1.18),
  ('Nunito', [200, 300, 400, 500, 600, 700, 800, 900], 1.04),
  ('Oswald', [200, 300, 400, 500, 600, 700], 0.8),
  ('Patrick Hand', [400], 0.85),
  ('Paytone One', [400], 1.15),
  ('Playfair Display', [400, 500, 600, 700, 800, 900], 1.0),
  ('Roboto', [100, 200, 300, 400, 500, 600, 700, 800, 900], 1.03),
  ('Texturina', [100, 200, 300, 400, 500, 600, 700, 800, 900], 1.0),
];

FontFamilyInfo _family(
  String name,
  List<int> weights, {
  FontSource source = FontSource.bundled,
  bool vietnamese = true,
}) => FontFamilyInfo(
  family: name,
  source: source,
  faces: [
    for (final w in weights)
      // No file behind the fake faces: previews use the UI font.
      FontFaceInfo(path: '', weight: w, supportsVietnamese: vietnamese),
  ],
);

final List<FontFamilyInfo> fakeBundledFonts = [
  for (final (name, weights, _) in _bundled) _family(name, weights),
];

/// Default fonts "installed on the machine" of the fake engine.
final List<FontFamilyInfo> fakeSystemFonts = [
  fakeSystemFont('Fake Sans', weights: const [400, 700]),
  fakeSystemFont('Fake Display', vietnamese: false),
  fakeSystemFont('Roboto', weights: const [400, 700]),
];

FontFamilyInfo fakeSystemFont(
  String name, {
  List<int> weights = const [400],
  bool vietnamese = true,
}) => _family(name, weights, source: FontSource.system, vietnamese: vietnamese);

const _presetFont = FontRef(family: 'Texturina', weight: 700);

EngineException _bad(String code) =>
    EngineException(AcError.invalidArgument, code);

/// Validates and normalises a `text` object like the engine does.
JsonMap fakeCheckedText(JsonMap t) {
  final preset = t['preset'] ?? TextPresets.highlightTitle;
  if (preset != TextPresets.highlightTitle && preset != TextPresets.karaoke) {
    throw _bad('unknown_preset');
  }
  final words = t['words'];
  final hasWords = words is List && words.isNotEmpty;
  final content = hasWords
      ? words.map((w) => (w as Map)['text']).join(' ')
      : t['content'];
  if (content is! String) throw _bad('bad_text');
  if (content.trim().isEmpty) throw _bad('empty_text');
  if (content.runes.length > 1000) throw _bad('text_too_long');
  return {
    'preset': preset,
    if (hasWords) 'words': words else 'content': content,
    'font': ?t['font'],
  };
}

/// Merges the text fields of a `text.add` / `text.update` command.
JsonMap fakeTextFields(JsonMap cmd, JsonMap base) {
  final out = {...base};
  for (final k in const ['preset', 'content', 'words', 'font']) {
    if (!cmd.containsKey(k)) continue;
    if (cmd[k] == null) {
      out.remove(k);
    } else {
      out[k] = cmd[k];
    }
  }
  if (cmd['content'] != null) out.remove('words');
  if (cmd['words'] != null) out.remove('content');
  return out;
}

/// `textLayout` JSON for a checked `text` object.
JsonMap fakeTextLayout(JsonMap text, List<FontFamilyInfo> available) {
  final font = text['font'];
  final wanted = font is Map ? FontRef.fromJson(font) : _presetFont;
  final fallback = !available.any((f) => f.matches(wanted));
  final used = fallback ? _presetFont : wanted;
  final factor = _bundled
      .where((f) => f.$1 == used.family)
      .fold(1.0, (_, f) => f.$3);
  double width(String s) => s.runes.length * 35.4 * factor;

  const maxWidth = 931.2;
  final words = text['words'];
  final content = words is List
      ? words.map((w) => (w as Map)['text']).join(' ')
      : text['content']! as String;
  final title = text['preset'] == TextPresets.highlightTitle;
  var lines = [
    for (final l in content.split('\n'))
      if (l.trim().isNotEmpty) l.trim(),
  ];
  var tooMany = false;
  if (title && lines.length == 1 && width(lines.first) > maxWidth) {
    // Balanced split at a word boundary, first line the longer one.
    final w = lines.first.split(RegExp(r'\s+'));
    var best = 1;
    var bestMax = double.infinity;
    for (var i = 1; i < w.length; i++) {
      final a = width(w.take(i).join(' '));
      final b = width(w.skip(i).join(' '));
      final m = a > b ? a : b;
      if (m <= bestMax) {
        best = i;
        bestMax = m;
      }
    }
    if (w.length > 1) {
      lines = [w.take(best).join(' '), w.skip(best).join(' ')];
    }
  } else if (title && lines.length > 2) {
    lines = [lines.first, lines.skip(1).join(' ')];
    tooMany = true;
  }
  final widths = [for (final l in lines) width(l)];
  final wide = tooMany || widths.any((w) => w > (title ? maxWidth : 972));
  return {
    'lines': lines,
    'lineWidthsPx': widths,
    'maxWidthPx': title ? maxWidth : 972.0,
    'flags': [
      if (wide) title ? TextFlags.titleTooLong : TextFlags.captionTooWide,
    ],
    'font': used.toJson(),
    'fontFallback': fallback,
  };
}
