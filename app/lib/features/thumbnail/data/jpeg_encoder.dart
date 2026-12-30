// Baseline JPEG (4:4:4, JFIF, standard Huffman tables) of an opaque RGBA
// picture. The FFmpeg of the app has no JPEG encoder and Flutter only writes
// PNG. 4:4:4 because thumbnails are mostly coloured letters.

import 'dart:math' as math;
import 'dart:typed_data';

const _zigzag = [
  0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, //
  12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28,
  35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51,
  58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63,
];

const _lumaQ = [
  16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55, //
  14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62,
  18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92,
  49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99,
];
const _chromaQ = [
  17, 18, 24, 47, 99, 99, 99, 99, 18, 21, 26, 66, 99, 99, 99, 99, //
  24, 26, 56, 99, 99, 99, 99, 99, 47, 66, 99, 99, 99, 99, 99, 99,
  99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99,
  99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99,
];

const _dcLumaBits = [0, 1, 5, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0];
const _dcChromaBits = [0, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0];
const _dcValues = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];
const _acLumaBits = [0, 2, 1, 3, 3, 2, 4, 3, 5, 5, 4, 4, 0, 0, 1, 0x7D];
const _acLumaValues = [
  0x01, 0x02, 0x03, 0x00, 0x04, 0x11, 0x05, 0x12, 0x21, 0x31, 0x41, 0x06, //
  0x13, 0x51, 0x61, 0x07, 0x22, 0x71, 0x14, 0x32, 0x81, 0x91, 0xA1, 0x08,
  0x23, 0x42, 0xB1, 0xC1, 0x15, 0x52, 0xD1, 0xF0, 0x24, 0x33, 0x62, 0x72,
  0x82, 0x09, 0x0A, 0x16, 0x17, 0x18, 0x19, 0x1A, 0x25, 0x26, 0x27, 0x28,
  0x29, 0x2A, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39, 0x3A, 0x43, 0x44, 0x45,
  0x46, 0x47, 0x48, 0x49, 0x4A, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58, 0x59,
  0x5A, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6A, 0x73, 0x74, 0x75,
  0x76, 0x77, 0x78, 0x79, 0x7A, 0x83, 0x84, 0x85, 0x86, 0x87, 0x88, 0x89,
  0x8A, 0x92, 0x93, 0x94, 0x95, 0x96, 0x97, 0x98, 0x99, 0x9A, 0xA2, 0xA3,
  0xA4, 0xA5, 0xA6, 0xA7, 0xA8, 0xA9, 0xAA, 0xB2, 0xB3, 0xB4, 0xB5, 0xB6,
  0xB7, 0xB8, 0xB9, 0xBA, 0xC2, 0xC3, 0xC4, 0xC5, 0xC6, 0xC7, 0xC8, 0xC9,
  0xCA, 0xD2, 0xD3, 0xD4, 0xD5, 0xD6, 0xD7, 0xD8, 0xD9, 0xDA, 0xE1, 0xE2,
  0xE3, 0xE4, 0xE5, 0xE6, 0xE7, 0xE8, 0xE9, 0xEA, 0xF1, 0xF2, 0xF3, 0xF4,
  0xF5, 0xF6, 0xF7, 0xF8, 0xF9, 0xFA,
];
const _acChromaBits = [0, 2, 1, 2, 4, 4, 3, 4, 7, 5, 4, 4, 0, 1, 2, 0x77];
const _acChromaValues = [
  0x00, 0x01, 0x02, 0x03, 0x11, 0x04, 0x05, 0x21, 0x31, 0x06, 0x12, 0x41, //
  0x51, 0x07, 0x61, 0x71, 0x13, 0x22, 0x32, 0x81, 0x08, 0x14, 0x42, 0x91,
  0xA1, 0xB1, 0xC1, 0x09, 0x23, 0x33, 0x52, 0xF0, 0x15, 0x62, 0x72, 0xD1,
  0x0A, 0x16, 0x24, 0x34, 0xE1, 0x25, 0xF1, 0x17, 0x18, 0x19, 0x1A, 0x26,
  0x27, 0x28, 0x29, 0x2A, 0x35, 0x36, 0x37, 0x38, 0x39, 0x3A, 0x43, 0x44,
  0x45, 0x46, 0x47, 0x48, 0x49, 0x4A, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58,
  0x59, 0x5A, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6A, 0x73, 0x74,
  0x75, 0x76, 0x77, 0x78, 0x79, 0x7A, 0x82, 0x83, 0x84, 0x85, 0x86, 0x87,
  0x88, 0x89, 0x8A, 0x92, 0x93, 0x94, 0x95, 0x96, 0x97, 0x98, 0x99, 0x9A,
  0xA2, 0xA3, 0xA4, 0xA5, 0xA6, 0xA7, 0xA8, 0xA9, 0xAA, 0xB2, 0xB3, 0xB4,
  0xB5, 0xB6, 0xB7, 0xB8, 0xB9, 0xBA, 0xC2, 0xC3, 0xC4, 0xC5, 0xC6, 0xC7,
  0xC8, 0xC9, 0xCA, 0xD2, 0xD3, 0xD4, 0xD5, 0xD6, 0xD7, 0xD8, 0xD9, 0xDA,
  0xE2, 0xE3, 0xE4, 0xE5, 0xE6, 0xE7, 0xE8, 0xE9, 0xEA, 0xF2, 0xF3, 0xF4,
  0xF5, 0xF6, 0xF7, 0xF8, 0xF9, 0xFA,
];

/// Code and length per symbol.
class _Huffman {
  _Huffman(List<int> bits, List<int> values) {
    var next = 0, k = 0;
    for (var len = 1; len <= 16; len++) {
      for (var i = 0; i < bits[len - 1]; i++) {
        code[values[k]] = next++;
        length[values[k++]] = len;
      }
      next <<= 1;
    }
  }

  final code = Uint16List(256);
  final length = Uint8List(256);
}

/// Cosines of the forward transform with its scale factors.
final Float64List _cos = () {
  final out = Float64List(64);
  for (var u = 0; u < 8; u++) {
    for (var x = 0; x < 8; x++) {
      out[u * 8 + x] =
          (u == 0 ? math.sqrt1_2 : 1) *
          math.cos((2 * x + 1) * u * math.pi / 16) /
          2;
    }
  }
  return out;
}();

class JpegEncoder {
  JpegEncoder(this.rgba, this.width, this.height);

  final Uint8List rgba;
  final int width, height;

  var _out = Uint8List(1 << 18);
  int _n = 0;
  int _acc = 0, _bits = 0;

  void _byte(int v) {
    if (_n == _out.length) {
      _out = Uint8List(_out.length * 2)..setRange(0, _n, _out);
    }
    _out[_n++] = v;
  }

  void _word(int v) {
    _byte(v >> 8 & 255);
    _byte(v & 255);
  }

  void _put(int code, int length) {
    _acc = (_acc << length) | code;
    _bits += length;
    while (_bits >= 8) {
      final b = _acc >> (_bits - 8) & 255;
      _byte(b);
      if (b == 255) _byte(0);
      _bits -= 8;
    }
    _acc &= (1 << _bits) - 1;
  }

  Uint8List encode(int quality) {
    _n = 0;
    _acc = _bits = 0;
    final q = math.min(100, math.max(1, quality));
    final factor = q < 50 ? 5000 ~/ q : 200 - q * 2;
    List<int> table(List<int> base) => [
      for (final v in base)
        math.min(255, math.max(1, (v * factor + 50) ~/ 100)),
    ];
    final tables = [table(_lumaQ), table(_chromaQ)];

    _word(0xFFD8);
    _word(0xFFE0);
    _word(16);
    'JFIF\x00'.codeUnits.forEach(_byte);
    _word(0x0101);
    _byte(0);
    _word(1);
    _word(1);
    _word(0);
    for (var t = 0; t < 2; t++) {
      _word(0xFFDB);
      _word(67);
      _byte(t);
      for (final z in _zigzag) {
        _byte(tables[t][z]);
      }
    }
    _word(0xFFC0);
    _word(17);
    _byte(8);
    _word(height);
    _word(width);
    _byte(3);
    for (var c = 0; c < 3; c++) {
      _byte(c + 1);
      _byte(0x11);
      _byte(c == 0 ? 0 : 1);
    }
    for (final (id, bits, values) in [
      (0x00, _dcLumaBits, _dcValues),
      (0x10, _acLumaBits, _acLumaValues),
      (0x01, _dcChromaBits, _dcValues),
      (0x11, _acChromaBits, _acChromaValues),
    ]) {
      _word(0xFFC4);
      _word(19 + values.length);
      _byte(id);
      bits.forEach(_byte);
      values.forEach(_byte);
    }
    _word(0xFFDA);
    _word(12);
    _byte(3);
    for (var c = 0; c < 3; c++) {
      _byte(c + 1);
      _byte(c == 0 ? 0x00 : 0x11);
    }
    _byte(0);
    _byte(63);
    _byte(0);

    final dc = [
      _Huffman(_dcLumaBits, _dcValues),
      _Huffman(_dcChromaBits, _dcValues),
    ];
    final ac = [
      _Huffman(_acLumaBits, _acLumaValues),
      _Huffman(_acChromaBits, _acChromaValues),
    ];
    final scale = [
      for (final t in tables) Float64List.fromList([for (final v in t) 1 / v]),
    ];
    final planes = [Float64List(64), Float64List(64), Float64List(64)];
    final last = [0, 0, 0];
    for (var by = 0; by < height; by += 8) {
      for (var bx = 0; bx < width; bx += 8) {
        for (var y = 0; y < 8; y++) {
          final sy = math.min(by + y, height - 1);
          for (var x = 0; x < 8; x++) {
            final i = (sy * width + math.min(bx + x, width - 1).toInt()) * 4;
            final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
            final k = y * 8 + x;
            planes[0][k] = .299 * r + .587 * g + .114 * b - 128;
            planes[1][k] = -.168736 * r - .331264 * g + .5 * b;
            planes[2][k] = .5 * r - .418688 * g - .081312 * b;
          }
        }
        for (var c = 0; c < 3; c++) {
          final t = c == 0 ? 0 : 1;
          last[c] = _block(planes[c], scale[t], dc[t], ac[t], last[c]);
        }
      }
    }
    if (_bits > 0) _put((1 << (8 - _bits)) - 1, 8 - _bits);
    _word(0xFFD9);
    return Uint8List.sublistView(_out, 0, _n);
  }

  final _tmp = Float64List(64);
  final _coef = Int32List(64);

  int _block(
    Float64List s,
    Float64List scale,
    _Huffman dc,
    _Huffman ac,
    int before,
  ) {
    for (var y = 0; y < 8; y++) {
      for (var u = 0; u < 8; u++) {
        var v = 0.0;
        for (var x = 0; x < 8; x++) {
          v += s[y * 8 + x] * _cos[u * 8 + x];
        }
        _tmp[y * 8 + u] = v;
      }
    }
    var end = 0;
    for (var k = 0; k < 64; k++) {
      final z = _zigzag[k], u = z & 7, w = z >> 3;
      var v = 0.0;
      for (var y = 0; y < 8; y++) {
        v += _tmp[y * 8 + u] * _cos[w * 8 + y];
      }
      final q = (v * scale[z]).round();
      _coef[k] = q;
      if (q != 0) end = k;
    }
    final d = _coef[0] - before;
    final size = d.abs().bitLength;
    _put(dc.code[size], dc.length[size]);
    if (size > 0) _put(d < 0 ? d + (1 << size) - 1 : d, size);
    var zeros = 0;
    for (var k = 1; k <= end; k++) {
      final v = _coef[k];
      if (v == 0) {
        zeros++;
        continue;
      }
      while (zeros > 15) {
        _put(ac.code[0xF0], ac.length[0xF0]);
        zeros -= 16;
      }
      final n = v.abs().bitLength;
      final sym = zeros << 4 | n;
      _put(ac.code[sym], ac.length[sym]);
      _put(v < 0 ? v + (1 << n) - 1 : v, n);
      zeros = 0;
    }
    if (end < 63) _put(ac.code[0], ac.length[0]);
    return _coef[0];
  }
}

/// Lowest quality the app goes down to by itself (F-066 10).
const minAutoQuality = 70;

/// [quality], or the best one from [minAutoQuality] that fits [maxBytes]; the
/// smallest file when none does.
({Uint8List bytes, int quality}) encodeJpegWithin(
  Uint8List rgba,
  int width,
  int height, {
  required int quality,
  required int maxBytes,
}) {
  final enc = JpegEncoder(rgba, width, height);
  final first = Uint8List.fromList(enc.encode(quality));
  if (first.length <= maxBytes || quality <= minAutoQuality) {
    return (bytes: first, quality: quality);
  }
  var lo = minAutoQuality, hi = quality - 1;
  var best = (bytes: first, quality: quality);
  while (lo <= hi) {
    final q = (lo + hi + 1) ~/ 2;
    final b = enc.encode(q);
    if (b.length <= maxBytes) {
      best = (bytes: Uint8List.fromList(b), quality: q);
      lo = q + 1;
    } else {
      if (best.bytes.length > maxBytes) {
        best = (bytes: Uint8List.fromList(b), quality: q);
      }
      hi = q - 1;
    }
  }
  return best;
}
