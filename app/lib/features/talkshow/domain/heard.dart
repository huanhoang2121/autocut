// What the recognised words say about an edge or a title. Pure code.

import '../../../core/engine/engine_api.dart';

/// Room left before the next question when an edge is moved off it.
const beforeNextFl = Flicks.perSecond ~/ 10;

/// The word [fl] cuts through, if any.
HeardWord? wordAt(List<HeardWord> words, int fl) =>
    words.where((w) => fl > w.startFl && fl < w.endFl).firstOrNull;

/// An edge that would cut a word goes to the side that keeps it whole and
/// inside the clip.
int snapToWord(List<HeardWord> words, int fl, {required bool start}) {
  final w = wordAt(words, fl);
  return w == null ? fl : (start ? w.startFl : w.endFl);
}

/// First word that begins in the clip / last one that ends in it, and the
/// words right outside.
typedef EdgeWords = ({HeardWord? inside, HeardWord? outside, HeardWord? cut});

EdgeWords edgeWords(List<HeardWord> words, int fl, {required bool start}) {
  HeardWord? before, after;
  for (final w in words) {
    if (w.endFl <= fl) before = w;
    if (w.startFl >= fl) {
      after = w;
      break;
    }
  }
  return (
    inside: start ? after : before,
    outside: start ? before : after,
    cut: wordAt(words, fl),
  );
}

/// Where the end goes to stay clear of [next], but not into the word before.
int endBefore(List<HeardWord> words, HeardWord next) {
  final prev = words.where((w) => w.endFl <= next.startFl).lastOrNull;
  final wanted = next.startFl - beforeNextFl;
  return prev != null && wanted < prev.endFl
      ? (prev.endFl + next.startFl) ~/ 2
      : wanted;
}

final _sentenceEnd = RegExp(r'[.?!…]$');
const _pauseFl = Flicks.perSecond * 8 ~/ 10;

List<List<HeardWord>> _sentences(List<HeardWord> words) {
  final out = <List<HeardWord>>[];
  HeardWord? last;
  for (final w in words) {
    if (last == null ||
        _sentenceEnd.hasMatch(last.text) ||
        w.startFl - last.endFl >= _pauseFl) {
      out.add([]);
    }
    out.last.add(w);
    last = w;
  }
  return out;
}

String _plain(String s) =>
    ' ${s.toLowerCase().replaceAll(RegExp(r'[,.?!…]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim()} ';

/// Whole words, any case, with their accents.
bool _has(String text, String marker) => marker.trim() == '?'
    ? text.contains('?')
    : _plain(text).contains(_plain(marker));

/// Title for a clip made by hand (F-063 2): the first sentence that sounds
/// like a question, without the greeting before it. Null = none.
String? questionIn(
  List<HeardWord> words,
  TalkshowRules rules, [
  List<TalkshowName> names = const [],
]) {
  final markers = [
    ...rules.words('questionStrong'),
    ...rules.words('questionWeak'),
  ];
  for (final s in _sentences(words)) {
    var text = s.map((w) => w.text).join(' ');
    if (!markers.any((m) => _has(text, m))) continue;
    for (var again = true; again;) {
      again = false;
      for (final lead in rules.words('leadIn')) {
        final m = RegExp(
          '^${RegExp.escape(lead)}[\\s,.!]+',
          caseSensitive: false,
          unicode: true,
        ).firstMatch(text);
        if (m != null) {
          text = text.substring(m.end);
          again = true;
        }
      }
    }
    for (final n in names) {
      for (final h in n.heard) {
        text = text.replaceAll(
          RegExp(
            '(?<!\\S)${RegExp.escape(h)}(?=[\\s,.?!…]|\$)',
            caseSensitive: false,
          ),
          n.right,
        );
      }
    }
    text = text.replaceFirst(RegExp(r'\s+ạ(?=[\s.?!…]*$)'), '').trim();
    // Only a greeting: not a question.
    if (_plain(text).trim().split(' ').length < 2) continue;
    return text[0].toUpperCase() + text.substring(1);
  }
  return null;
}
