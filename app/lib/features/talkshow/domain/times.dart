// Source times as text: `0:44:05`, `0:44:05.240`. Pure code.

import '../../../core/engine/engine_api.dart';

String _two(int v) => v.toString().padLeft(2, '0');

/// `h:mm:ss`, always with the hour.
String hmsText(int fl) {
  final s = fl ~/ Flicks.perSecond;
  return '${s ~/ 3600}:${_two(s ~/ 60 % 60)}:${_two(s % 60)}';
}

/// `h:mm:ss.mmm`.
String hmsMsText(int fl) {
  final ms = (fl * 1000 / Flicks.perSecond).round();
  return '${hmsText(ms ~/ 1000 * Flicks.perSecond)}'
      '.${(ms % 1000).toString().padLeft(3, '0')}';
}

/// Length of a clip: `1:39`, `1:02:10`. Rounded to the second.
String lengthText(int fl) {
  final s = (fl / Flicks.perSecond).round();
  return s >= 3600
      ? '${s ~/ 3600}:${_two(s ~/ 60 % 60)}:${_two(s % 60)}'
      : '${s ~/ 60}:${_two(s % 60)}';
}

/// `44:05`, `0:44:05.24`, `2645.5`; null when it is no time.
int? parseHms(String text) {
  final parts = text.trim().replaceAll(',', '.').split(':');
  if (parts.length > 3) return null;
  final sec = double.tryParse(parts.last);
  if (sec == null || sec < 0 || (parts.length > 1 && sec >= 60)) return null;
  var total = 0;
  for (final p in parts.take(parts.length - 1)) {
    if (!RegExp(r'^\d{1,3}$').hasMatch(p)) return null;
    total = total * 60 + int.parse(p);
  }
  if (parts.length > 1) total *= 60;
  return total * Flicks.perSecond + Flicks.fromSeconds(sec);
}
