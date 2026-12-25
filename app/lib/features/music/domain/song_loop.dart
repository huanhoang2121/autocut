// Where a looping song is at a place of its clip (F-018 10). The source time
// of such a clip runs on past the end of the song; the engine mixes the end
// into the start for [loopFadeFl].

import '../../../core/engine/engine_api.dart';

const int loopFadeFl = Flicks.perSecond ~/ 10;

/// Songs shorter than this cannot loop.
const int minLoopFl = Flicks.perSecond;

/// Time between two starts of a song of [songFl].
int loopPeriodFl(int songFl) => songFl - loopFadeFl;

/// Places between [inFl] and [outFl] where the song starts over.
Iterable<int> loopMarks(int songFl, int inFl, int outFl) sync* {
  if (songFl < minLoopFl) return;
  final p = loopPeriodFl(songFl);
  for (var v = (inFl ~/ p + 1) * p; v < outFl; v += p) {
    yield v;
  }
}
