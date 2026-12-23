// The channel speaks seconds, the engine flicks (1 s = 705 600 000). Every
// JSON field ending in `Fl` has a twin ending in `Sec`.

import 'protocol.dart';

const flicksPerSecond = 705600000;

int secondsToFlicks(num s) => (s * flicksPerSecond).round();

/// Microsecond precision: finer than any frame grid, short to read.
double flicksToSeconds(int fl) =>
    (fl / flicksPerSecond * 1e6).roundToDouble() / 1e6;

final _fl = RegExp(r'.Fl$');

/// Turns `…Sec` numbers into `…Fl`, at any depth. `…Fl` stays as given.
Object? toEngineTime(Object? v) => switch (v) {
  final Map<Object?, Object?> m => <String, Object?>{
    for (final e in m.entries)
      if (e.key case final String k
          when k.length > 3 && k.endsWith('Sec') && e.value is num)
        '${k.substring(0, k.length - 3)}Fl': secondsToFlicks(e.value! as num)
      else
        '${e.key}': toEngineTime(e.value),
  },
  final List<Object?> l => [for (final e in l) toEngineTime(e)],
  _ => v,
};

/// Turns `…Fl` integers into `…Sec`; [keepFl] adds the exact value too.
Object? fromEngineTime(Object? v, {bool keepFl = false}) => switch (v) {
  final Map<Object?, Object?> m => <String, Object?>{
    for (final e in m.entries)
      if (e.key case final String k when _fl.hasMatch(k) && e.value is int) ...{
        '${k.substring(0, k.length - 2)}Sec': flicksToSeconds(e.value! as int),
        if (keepFl) k: e.value,
      } else
        '${e.key}': fromEngineTime(e.value, keepFl: keepFl),
  },
  final List<Object?> l => [
    for (final e in l) fromEngineTime(e, keepFl: keepFl),
  ],
  _ => v,
};

Json jsonToEngine(Json v) => toEngineTime(v)! as Json;
Json jsonFromEngine(Map<Object?, Object?> v, {bool keepFl = false}) =>
    fromEngineTime(v, keepFl: keepFl)! as Json;
