// File names of exported child clips (F-074 items 7 and 13): template,
// title clean-up, versions. Pure code.

import 'package:flutter/widgets.dart' show StringCharacters;

const defaultNameTemplate = '{ngày live}_{HL}_{title}';

/// Parts of a long talkshow (F-063 14).
const partNameTemplate = '{ngày live}Talkshow_{HL}';
const nameVariables = ['ngày live', 'HL', 'title', 'tên dự án'];

/// Longest title in a file name, in graphemes (A13).
const maxTitleInName = 80;

enum NameTemplateError {
  /// `{…}` is not one of [nameVariables].
  unknownVariable,

  /// `{` or `}` without its pair.
  unclosed,

  /// Neither `{HL}` nor `{title}`: every clip would get the same name.
  noClipName,
}

/// What is wrong with [template] and the text at fault, or null. A blank
/// template means [defaultNameTemplate].
(NameTemplateError, String)? checkNameTemplate(String template) {
  if (template.trim().isEmpty) return null;
  final vars = <String>[];
  var i = 0;
  while (i < template.length) {
    final open = template.indexOf('{', i);
    final close = template.indexOf('}', i);
    if (open < 0 && close < 0) break;
    if (close < 0) return (NameTemplateError.unclosed, '{');
    if (open < 0 || close < open) return (NameTemplateError.unclosed, '}');
    final next = template.indexOf('{', open + 1);
    if (next >= 0 && next < close) return (NameTemplateError.unclosed, '{');
    final name = template.substring(open + 1, close);
    if (!nameVariables.contains(name)) {
      return (NameTemplateError.unknownVariable, '{$name}');
    }
    vars.add(name);
    i = close + 1;
  }
  if (!vars.contains('HL') && !vars.contains('title')) {
    return (NameTemplateError.noClipName, '');
  }
  return null;
}

final _invalid = RegExp(r'[\\/:*?"<>|\x00-\x1F\x7F]');
final _edge = RegExp(
  r'^[\\/:*?"<>|\x00-\x1F\x7F\s]+|[\\/:*?"<>|\x00-\x1F\x7F\s.]+$',
);
final _reserved = RegExp(
  r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$',
  caseSensitive: false,
);

/// Title as it may appear in a file name.
String cleanTitleForName(String title, {int max = maxTitleInName}) {
  var s = title.replaceAll(RegExp(r'\s+'), ' ').replaceAll(_edge, '');
  s = s.replaceAll(_invalid, '_');
  final chars = s.characters;
  if (chars.length > max) {
    final head = chars.take(max).toString();
    final next = chars.elementAt(max);
    final space = head.lastIndexOf(' ');
    s = next == ' ' || space <= 0 ? head : head.substring(0, space);
    s = s.replaceAll(_edge, '');
  }
  return s;
}

/// File name without extension.
String subclipFileName({
  required String? template,
  required String liveDate,
  required String code,
  required String title,
  required String projectName,
  int maxTitle = maxTitleInName,
}) {
  final t = template == null || template.trim().isEmpty
      ? defaultNameTemplate
      : template.trim();
  final values = {
    'ngày live': liveDate,
    'HL': code,
    'title': cleanTitleForName(title, max: maxTitle),
    'tên dự án': cleanTitleForName(projectName),
  };
  const separators = '_- ';
  final out = StringBuffer();
  var dropNext = false;
  for (final m in RegExp(r'\{([^{}]*)\}|[^{}]+').allMatches(t)) {
    final name = m.group(1);
    if (name == null) {
      var text = m.group(0)!.replaceAll(_invalid, '_');
      if (dropNext && separators.contains(text[0])) text = text.substring(1);
      dropNext = false;
      out.write(text);
      continue;
    }
    final v = values[name] ?? '';
    if (v.isNotEmpty) {
      out.write(v);
      dropNext = false;
      continue;
    }
    // An empty variable takes one separator with it: the one before, or the
    // one after when it comes first.
    final soFar = out.toString();
    if (soFar.isEmpty) {
      dropNext = true;
    } else if (separators.contains(soFar[soFar.length - 1])) {
      out
        ..clear()
        ..write(soFar.substring(0, soFar.length - 1));
    }
  }
  var s = out.toString().replaceAll(RegExp(r'^\s+|[\s.]+$'), '');
  if (s.isEmpty) s = code;
  return _reserved.hasMatch(s) ? '${s}_' : s;
}

/// `MMDDYYYY` in Vietnam time (F-062 6).
String liveDateOf(DateTime t) {
  final vn = t.toUtc().add(const Duration(hours: 7));
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(vn.month)}${two(vn.day)}${vn.year}';
}
