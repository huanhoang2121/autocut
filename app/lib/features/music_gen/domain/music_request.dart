// What the user asks for (F-081): a description in their own words, a kind of
// vlog music and one of the fixed lengths. Always without singing.

import 'package:flutter/foundation.dart';

import '../../../core/text/vn_fold.dart';

/// Kinds of music for vlogs. [caption] is English: the models were trained
/// on English descriptions.
enum MusicMood {
  travel(
    'bright and upbeat travel vlog music, strummed acoustic guitar, hand '
    'claps, light drums, warm bass, happy and sunny',
    112,
  ),
  chill(
    'chill lo-fi beat, mellow electric piano, soft vinyl texture, relaxed '
    'drums, round bass, cozy daily life',
    82,
  ),
  food(
    'playful light jazz, pizzicato strings, ukulele, brushed drums, cheerful '
    'and tasty, food vlog',
    104,
  ),
  cinematic(
    'cinematic and emotional, warm piano, wide strings, slow build, airy '
    'pads, sunset scenery',
    78,
  ),
  review(
    'modern funky groove, tight drums, slap bass, muted guitar, clean '
    'synths, confident product review',
    108,
  ),
  calm(
    'soft solo piano with gentle acoustic guitar, tender and peaceful, '
    'family memories',
    72,
  );

  const MusicMood(this.caption, this.bpm);

  final String caption;
  final int bpm;
}

/// The lengths to choose from, in seconds.
const musicLengths = [30, 60, 120, 180];

const maxDescription = 300;

/// Words people use about music, for models that read English best.
const _words = {
  'vui': 'happy',
  'vui tuoi': 'cheerful',
  'soi dong': 'energetic',
  'nang dong': 'energetic',
  'nhe nhang': 'gentle',
  'em diu': 'soft and soothing',
  'thu gian': 'relaxing',
  'buon': 'sad',
  'tam trang': 'melancholic',
  'lang man': 'romantic',
  'am ap': 'warm',
  'cam dong': 'touching',
  'hoai niem': 'nostalgic',
  'hung trang': 'epic',
  'hoanh trang': 'epic',
  'bi an': 'mysterious',
  'hai huoc': 'funny',
  'nhanh': 'fast tempo',
  'cham': 'slow tempo',
  'dan guitar': 'guitar',
  'ghi ta': 'guitar',
  'duong cam': 'piano',
  'trong': 'drums',
  'sao truc': 'bamboo flute',
  'dan tranh': 'Vietnamese zither',
  'dan bau': 'Vietnamese monochord',
  'violin': 'violin',
  'vi cam': 'violin',
  'ken': 'brass',
  'huyt sao': 'whistling',
  'vo tay': 'hand claps',
  'dien tu': 'electronic',
  'dan gian': 'Vietnamese folk',
  'du lich': 'travel',
  'bien': 'beach, ocean',
  'nui': 'mountains',
  'mua he': 'summer',
  'mua xuan': 'spring',
  'tet': 'Lunar New Year, festive',
  'giang sinh': 'Christmas',
  'mua dem': 'rainy night',
  'buoi sang': 'morning',
  'hoang hon': 'sunset',
  'ban dem': 'night',
  'dua xe': 'driving, fast',
  'lai xe': 'road trip',
  'do an': 'food',
  'nau an': 'cooking',
  'ca phe': 'coffee shop',
  'gia dinh': 'family',
  'em be': 'baby, playful',
  'thu cung': 'pets, playful',
};

/// English words for what [text] says, in its order; longer phrases first,
/// so that "vui tươi" is not also "vui".
List<String> englishHints(String text) {
  var rest = ' ${foldVietnamese(text).replaceAll(RegExp('[^a-z0-9]+'), ' ')} ';
  final keys = _words.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  final found = <(int, String)>[];
  for (final k in keys) {
    final at = rest.indexOf(' $k ');
    if (at < 0) continue;
    found.add((at, _words[k]!));
    // Same length, so the places of the others stay right.
    rest = rest.replaceAll(' $k ', ' ${'#' * k.length} ');
  }
  found.sort((a, b) => a.$1.compareTo(b.$1));
  return {for (final f in found) f.$2}.toList();
}

@immutable
class MusicRequest {
  const MusicRequest({
    this.text = '',
    this.mood = MusicMood.travel,
    this.seconds = 60,
  });

  factory MusicRequest.fromJson(Object? v) {
    if (v is! Map) return const MusicRequest();
    return MusicRequest(
      text: v['text'] is String ? v['text'] as String : '',
      mood: v['mood'] == ''
          ? null
          : MusicMood.values.asNameMap()[v['mood']] ?? MusicMood.travel,
      seconds: musicLengths.contains(v['seconds']) ? v['seconds'] as int : 60,
    );
  }

  final String text;

  /// Null = only what [text] says.
  final MusicMood? mood;
  final int seconds;

  bool get valid => mood != null || text.trim().isNotEmpty;

  /// What the model is given.
  String get caption {
    final own = text.trim();
    return [
      'Instrumental background music for a vlog, no vocals',
      ?mood?.caption,
      ...englishHints(own),
      if (own.isNotEmpty) own,
    ].join(', ');
  }

  MusicRequest copyWith({
    String? text,
    MusicMood? Function()? mood,
    int? seconds,
  }) => MusicRequest(
    text: text ?? this.text,
    mood: mood == null ? this.mood : mood(),
    seconds: seconds ?? this.seconds,
  );

  Map<String, Object?> toJson() => {
    'text': text,
    'mood': mood?.name ?? '',
    'seconds': seconds,
  };

  @override
  bool operator ==(Object other) =>
      other is MusicRequest &&
      other.text == text &&
      other.mood == mood &&
      other.seconds == seconds;

  @override
  int get hashCode => Object.hash(text, mood, seconds);
}
