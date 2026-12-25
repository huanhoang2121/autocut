// Names of packages and of imported projects (F-073 1, 11).

import 'dart:convert';

import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:intl/intl.dart';

const packageExtension = '.acpkg';

/// Longest project name (F-001 5).
const _maxProjectName = 100;

/// File systems stop at 255 bytes; the engine may add `_HONG`, ` (12)` and
/// `.acpkg.part`.
const _maxStemBytes = 225;

/// Not allowed in a file name on one of the four systems.
final _invalid = RegExp(r'[<>:"/\\|?*\x00-\x1F\x7F]');

/// Names Windows keeps for devices, also with something after a dot.
final _reserved = RegExp(
  r'^(con|prn|aux|nul|com[0-9]|lpt[0-9])(\.|$)',
  caseSensitive: false,
);

/// Characters that cannot be used become `_`, one for one: safe while typing.
String replaceInvalidChars(String s) => s.replaceAll(_invalid, '_');

/// [typed] as a file name without extension, '' when nothing is left.
String cleanPackageStem(String typed) {
  var s = replaceInvalidChars(typed).trim();
  if (s.toLowerCase().endsWith(packageExtension)) {
    s = s.substring(0, s.length - packageExtension.length);
  }
  s = _cut(s, _maxStemBytes).replaceAll(RegExp(r'[. ]+$'), '');
  return _reserved.hasMatch(s) ? '_$s' : s;
}

/// `<project>_yyyyMMdd-HHmm`.
String defaultPackageStem(String projectName, DateTime now) {
  final stamp = '_${DateFormat('yyyyMMdd-HHmm').format(now)}';
  final name = _cut(cleanPackageStem(projectName), _maxStemBytes - 14);
  return '$name$stamp';
}

/// `<name> (nhập dd-MM-yyyy HH:mm)`, [suffix] being the part in brackets;
/// the name is cut so that all of it fits.
String importedName(String name, String suffix) {
  final end = ' ($suffix)';
  final keep = _maxProjectName - end.characters.length;
  return '${name.characters.take(keep).toString().trimRight()}$end';
}

/// Whole characters that fit into [bytes].
String _cut(String s, int bytes) {
  var left = bytes;
  return s.characters.takeWhile((c) {
    left -= utf8.encode(c).length;
    return left >= 0;
  }).toString();
}
