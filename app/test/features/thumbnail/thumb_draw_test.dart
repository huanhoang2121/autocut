// Model, templates, drawing with the real fonts, and the JPEG writer (F-066).

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:autocut/core/engine/engine_api.dart' show FontRef, JsonMap;
import 'package:autocut/features/editor/domain/subclip.dart';
import 'package:autocut/features/thumbnail/application/thumb_assets.dart';
import 'package:autocut/features/thumbnail/application/thumb_controller.dart';
import 'package:autocut/features/thumbnail/data/jpeg_encoder.dart';
import 'package:autocut/features/thumbnail/domain/thumb_model.dart';
import 'package:autocut/features/thumbnail/domain/thumb_templates.dart';
import 'package:autocut/features/thumbnail/presentation/thumb_painter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class RealFonts implements ThumbAssets {
  final images = <String, ui.Image>{};
  final _fonts = <String, ThumbFont>{};

  Future<void> load() async {
    const dir = '../engine/assets/fonts';
    for (final (family, file) in [
      ('Francois One', 'francoisone/FrancoisOne-Regular.ttf'),
      ('Roboto', 'roboto/Roboto[wdth,wght].ttf'),
      ('Be Vietnam Pro', 'bevietnampro/BeVietnamPro-ExtraBold.ttf'),
    ]) {
      final bytes = File('$dir/$file').readAsBytesSync();
      final l = FontLoader('t:$family')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await l.load();
      _fonts[family] = ThumbFont(
        't:$family',
        capHeight: capHeightOf(bytes)!,
        variations: family == 'Roboto'
            ? const [ui.FontVariation('wght', 700)]
            : null,
      );
    }
  }

  @override
  ThumbFont font(FontRef f) => _fonts[f.family] ?? ThumbFont.fallback;
  @override
  ui.Image? image(String file) => images[file];
}

ThumbTemplate tpl(String id) => builtInTemplates.firstWhere((t) => t.id == id);

ThumbLayer textLayer(JsonMap more) => ThumbLayer({
  'id': 't',
  'type': 'text',
  'font': const {'family': 'Francois One', 'weight': 400},
  'size': 100,
  'fill': '#FFFFFF',
  ...more,
});

JsonMap picture(
  int w,
  int h, {
  bool alpha = false,
  String file = 'img_a.png',
}) => {
  'file': file, 'pw': w, 'ph': h, 'alpha': alpha, //
  'source': {'kind': alpha ? 'file' : 'raw', 'locator': 'v', 'timeFl': 0},
};

/// Box of the pixels [test] picks, in the exported picture.
Future<Rect> inkOf(
  ThumbVariant v,
  ThumbAssets a,
  bool Function(int r, int g, int b) test, [
  Rect? within,
]) async {
  final img = renderThumb(v, a);
  final px = (await img.toByteData())!.buffer.asUint8List();
  var l = 1 << 20, t = 1 << 20, r = -1, b = -1;
  final area = within ?? Offset.zero & v.size;
  for (var y = area.top.round(); y < area.bottom.round(); y++) {
    for (var x = area.left.round(); x < area.right.round(); x++) {
      final i = (y * img.width + x) * 4;
      if (!test(px[i], px[i + 1], px[i + 2])) continue;
      l = math.min(l, x);
      r = math.max(r, x + 1);
      t = math.min(t, y);
      b = math.max(b, y + 1);
    }
  }
  img.dispose();
  return Rect.fromLTRB(l.toDouble(), t.toDouble(), r.toDouble(), b.toDouble());
}

bool white(int r, int g, int b) => r > 235 && g > 235 && b > 235;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fonts = RealFonts();
  setUpAll(fonts.load);

  group('model', () {
    test('odd values never break a layer', () {
      final l = ThumbLayer(const {
        'type': 'text', 'x': 'a', 'scale': 99, 'rot': -999, 'crop': [2], //
        'fill': 12, 'font': 'x', 'outline': {'width': -3}, 'opacity': 7,
      });
      expect((l.x, l.scale, l.rotation, l.opacity), (.5, 5, -180, 1));
      expect(l.crop, const Rect.fromLTRB(0, 0, 1, 1));
      expect(l.fill.color, const Color(0xFFFFFFFF));
      expect(l.outline, isNull);
    });

    test('colours', () {
      expect(parseThumbColor('#F93209'), const Color(0xFFF93209));
      expect(parseThumbColor('00000080'), const Color(0x80000000));
      expect(parseThumbColor('red'), isNull);
      expect(thumbHex(const Color(0x80AABBCC)), '#AABBCC80');
      expect(thumbHex(const Color(0xFFAABBCC)), '#AABBCC');
    });

    test('colours stay with their words', () {
      JsonMap move(String a, String b, JsonMap f) => movedWordFills(a, b, f);
      const f = {'2': 'red', '3': 'blue'};
      // A word more in front.
      expect(move('sức mạnh tri thức', 'cả sức mạnh tri thức', f), {
        '3': 'red', '4': 'blue', //
      });
      // One word rewritten.
      expect(move('sức mạnh tri thức', 'sức mạnh trí thức', f), f);
      // Taken away.
      expect(move('sức mạnh tri thức', 'sức mạnh thức', f), {'2': 'blue'});
      expect(move('sức mạnh tri thức', '', f), isEmpty);
    });

    test('the last words of the daily layout are orange', () {
      Set<int> tail(String s) => ThumbLayer({
        'type': 'text', 'text': s, 'tailFill': '#F93209', //
      }).wordFills.keys.toSet();
      expect(tail('SỨC MẠNH CỦA TRI THỨC'), {3, 4});
      expect(tail('CẢM GIÁC MẠNH'), {2});
      expect(tail('MẠNH'), isEmpty);
    });

    test('titles are divided in the middle', () {
      expect(balancedLines('nhìn đời màu xám'), 'nhìn đời\nmàu xám');
      expect(balancedLines('hai từ'), 'hai từ');
      expect(balancedLines('a\nb c d'), 'a\nb c d');
    });

    test('another size keeps places and covering pictures', () {
      final v = variantFrom(tpl(templateOutdoor), name: 'x');
      final photo = v.layers.first;
      final r = v
          .replace(fillImage(photo, picture(1920, 1080)))
          .resized(1080, 1920);
      expect(r.size, const Size(1080, 1920));
      final p = placeOf(r, r.layers.first, fonts);
      expect(p.size.height, greaterThanOrEqualTo(1919.9));
      expect(p.size.width / p.size.height, closeTo(16 / 9, .001));
      expect(r.layers[3].x, v.layers[3].x);
      // The dark fades still reach from top to bottom.
      expect(placeOf(r, r.layers[1], fonts).size.height, greaterThan(1919));
      final back = r.resized(1280, 720);
      expect(
        placeOf(back, back.layers[1], fonts).size.height,
        closeTo(722, .1),
      );
    });
  });

  group('templates', () {
    test('a photo fills its place without stretching, a person is not cut', () {
      final slot = ThumbLayer(const {
        'type': 'image', 'slot': 'cutout', 'w': 600, 'h': 720, //
        'featherL': .3,
      });
      final a = fillImage(slot, picture(1920, 1080));
      final kept = a.crop.width * 1920 / (a.crop.height * 1080);
      expect(kept, closeTo(600 / 720, .001));
      expect(a.crop.center.dx, closeTo(.5, 1e-9));
      final b = fillImage(slot, picture(500, 1000, alpha: true));
      expect(b.crop, const Rect.fromLTRB(0, 0, 1, 1));
      expect((b.w, b.h, b.featherL), (360, 720, 0));
    });

    test('changing the frame keeps place, size and crop', () {
      final l = ThumbLayer({
        'type': 'image', 'x': .3, 'scale': 1.4, 'w': 640, 'h': 360, //
        'crop': const [.25, .25, .75, .75], ...picture(1920, 1080),
      });
      final s = swapImage(l, picture(1920, 1080, file: 'img_b.png'));
      expect(s.file, 'img_b.png');
      expect((s.x, s.scale, s.w, s.h), (.3, 1.4, 640, 360));
      expect(s.crop, l.crop);
      // Upright picture: the same width, not squashed.
      final u = swapImage(l, picture(1080, 1920));
      expect(u.w / u.h, closeTo(1080 / 1920, 1e-6));
    });

    test('what is there moves into another layout', () {
      var v = variantFrom(tpl(templateOutdoor), name: 'Thử');
      v = v.replace(fillImage(v.layers[0], picture(1920, 1080)));
      v = v.replace(fillTitle(v.layers[3], 'nhiệm vụ tân thủ'));
      v = v.withLayers([
        ...v.layers,
        ThumbLayer(const {'id': 'logo', 'type': 'image', 'file': 'img_l.png'}),
      ]);
      final a = applyTemplate(v, tpl(templateNight));
      expect(a.id, v.id);
      expect(a.name, 'Thử');
      expect(a.layers.first.file, 'img_a.png');
      expect(
        a.layers.where((l) => l.slot == 'title').single.text,
        'nhiệm vụ\ntân thủ',
      );
      expect(
        a.layers.where((l) => l.slot == 'label').single.shownText,
        'TÂM SỰ ĐÊM KHUYA',
      );
      expect(a.layer('logo'), isNotNull);
      // Old fades and the old label are gone.
      expect(a.layers, hasLength(5));

      final b = applyTemplate(a, tpl(templateLive));
      expect(
        b.layers.where((l) => l.slot == 'title').single.text,
        'nhiệm vụ tân thủ',
      );
      expect(b.layers.first.file, 'img_a.png');
      expect(b.emptySlots, 0, reason: 'the person is optional there');
    });

    test('a cut-out person goes to the place of the person', () {
      var v = variantFrom(tpl(templateLive), name: 'x');
      v = v.replace(fillImage(v.layers[1], picture(800, 1000, alpha: true)));
      final a = applyTemplate(v, tpl(templateNight));
      expect(a.layers.first.alpha, isTrue);
      final c = applyTemplate(a, tpl(templateOutdoor));
      expect(c.emptySlots, 2, reason: 'needs a photo and words');
      expect(c.layers.last.hidden, isTrue, reason: 'kept, not lost');
    });

    test('a saved layout has places instead of frames and words', () {
      var v = variantFrom(tpl(templateOutdoor), name: 'x');
      v = v.replace(fillImage(v.layers[0], picture(1920, 1080)));
      v = v.replace(fillTitle(v.layers[3], 'một hai'));
      final t = ThumbVariant(templateVariant(v, keepText: {v.layers[4].id}));
      expect(t.files, isEmpty);
      expect(t.layers[3].text, '');
      expect(t.layers[4].text, 'Đi cùng Pew');
      expect(t.json.toString(), isNot(contains('locator')));
      expect(t.layers.map((l) => l.id).toSet(), {''});
    });

    test('file names', () {
      const parts = [
        Subclip(
          id: 's1',
          startFl: 0,
          endFl: 9,
          code: 'HL01',
          number: 1,
          part: true,
        ),
        Subclip(
          id: 's2',
          startFl: 9,
          endFl: 18,
          code: 'HL02',
          number: 2,
          part: true,
        ),
      ];
      String name(
        ThumbVariant v, {
        bool taken = false,
        String? date = '12252026',
      }) => thumbFileName(
        v,
        projectName: 'Dự án',
        subclips: parts,
        liveDate: date,
        taken: (_) => taken,
      );
      final part = variantFrom(
        tpl(templateNight),
        name: 'Phần 02',
      ).set({'subclipId': 's2'});
      expect(name(part), '12252026Talkshow_02_Thumb');
      final live = variantFrom(tpl(templateLive), name: 'cả buổi');
      expect(name(live), '12252026_Thumb');
      expect(name(live, taken: true), '12252026_Live_Thumb');
      expect(name(live, date: null), 'Dự án_thumb_cả buổi');
    });
  });

  group('drawing', () {
    test('capital heights come from the font files', () {
      expect(
        fonts
            .font(const FontRef(family: 'Francois One', weight: 400))
            .capHeight,
        closeTo(.75, .001),
      );
      expect(capHeightOf(Uint8List(3)), isNull);
    });

    ThumbVariant night(String title) {
      final v = variantFrom(tpl(templateNight), name: 'x');
      return v.replace(fillTitle(v.layers[2], title));
    }

    test('"Tâm sự đêm khuya" is where the samples have it', () async {
      final v = night('NHÌN ĐỜI MÀU XÁM');
      final layout = ThumbTextLayout(
        v.layers[2],
        fonts.font(v.layers[2].font),
        1,
      );
      final mid = v.layers[2].y * 720;
      expect(layout.baselines.map((b) => b + mid), [
        closeTo(335, 1), closeTo(488, 1), //
      ]);
      expect(layout.sizes[0] * .75, closeTo(100, .5));
      expect(layout.sizes.toSet(), hasLength(1));
      expect(layout.box.width, inInclusiveRange(440, 530));
      // Pixels: left edge at 82, last baseline at 488.
      final ink = await inkOf(
        v,
        fonts,
        white,
        const Rect.fromLTRB(0, 360, 640, 560),
      );
      expect(ink.left, closeTo(84, 8));
      expect(ink.bottom, closeTo(489, 3));
      final label = await inkOf(
        v,
        fonts,
        white,
        const Rect.fromLTRB(0, 612, 640, 700),
      );
      expect(label.left, closeTo(73, 3));
      expect(label.bottom, closeTo(646, 2));
    });

    test(
      '"Đi cùng Pew": both lines equally wide, long titles smaller',
      () async {
        ThumbTextLayout lay(String s) {
          final v = variantFrom(tpl(templateOutdoor), name: 'x');
          final l = fillTitle(v.layers[3], s);
          return ThumbTextLayout(l, fonts.font(l.font), 1);
        }

        final short = lay('NHIỆM VỤ\nTÂN THỦ');
        expect(short.widths[0], closeTo(short.widths[1], 1));
        expect(short.box.width, inInclusiveRange(400, 610));
        expect(short.sizes[0] * .75, inInclusiveRange(90, 115));
        final long = lay('NHIỆM VỤ TÂN THỦ\nKHAI CẦN VIP 100');
        expect(long.box.width, closeTo(610, 1));
        expect(long.sizes[0] * .75, inInclusiveRange(55, 80));
        for (final l in [short, long]) {
          final mid = 352.0;
          expect(l.box.top + mid, greaterThan(195));
          expect(l.box.bottom + mid, lessThan(510));
        }
      },
    );

    test(
      '"Live hằng ngày": black, then orange down to yellow, hanging',
      () async {
        final v = variantFrom(tpl(templateLive), name: 'x');
        final l = fillTitle(v.layers[2], 'sức mạnh của tri thức');
        final lay = ThumbTextLayout(l, fonts.font(l.font), 1);
        expect(lay.box.width, inInclusiveRange(820, 1071));
        final w = v.withLayers([l]);
        bool orange(int r, int g, int b) =>
            r > 230 && g > 30 && g < 190 && b < 60;
        final hot = await inkOf(w, fonts, orange);
        expect(hot.left, greaterThan(640));
        final out = await inkOf(w, fonts, white);
        expect(out.top, greaterThan(400));
        expect(out.bottom, lessThan(665));
        // Lower in the middle than at the left end.
        final left = await inkOf(
          w,
          fonts,
          white,
          const Rect.fromLTRB(0, 400, 200, 720),
        );
        final middle = await inkOf(
          w,
          fonts,
          white,
          const Rect.fromLTRB(560, 400, 720, 720),
        );
        expect(middle.bottom, greaterThan(left.bottom + 8));
      },
    );

    test('same width within two pixels, wrapped lines inside the box', () {
      final f = fonts.font(const FontRef(family: 'Francois One', weight: 400));
      final same = ThumbTextLayout(
        textLayer({'text': 'ĐAM MÊ\nTỐN KÉM QUÁ', 'sameWidth': true}),
        f,
        1,
      );
      expect((same.widths[0] - same.widths[1]).abs(), lessThan(2));
      final wrap = ThumbTextLayout(
        textLayer({
          'text': 'một câu dài phải xuống dòng',
          'boxMode': 'wrap',
          'boxW': 400, //
        }),
        f,
        1,
      );
      expect(wrap.widths.length, greaterThan(1));
      expect(wrap.widths.every((w) => w <= 400), isTrue);
    });

    test('accents are whole with a thick outline and tight lines', () async {
      final l = textLayer({
        'text': 'Ễ Ộ Ử\nỄ Ộ Ử', 'lineHeight': .7, 'x': .5, 'y': .5, //
        'outline': {'width': 30, 'color': '#FF0000'}, 'opacity': .999,
      });
      final v = ThumbVariant({
        'size': [1280, 720], 'layers': [l.json], //
        'background': {'fill': '#000000'},
      });
      final lay = ThumbTextLayout(l, fonts.font(l.font), 1);
      final real = await inkOf(v, fonts, (r, g, b) => r > 60);
      final said = lay.ink.shift(const Offset(640, 360)).inflate(4);
      expect(said.contains(real.topLeft), isTrue, reason: '$said $real');
      expect(said.top, lessThan(real.top));
      expect(said.bottom, greaterThan(real.bottom));
    });

    test('empty places are drawn in the editor and never exported', () async {
      final v = variantFrom(tpl(templateOutdoor), name: 'x').set({
        'background': {'fill': '#FF00FF'},
      });
      final only = v.withLayers([v.layers[0], v.layers[3]]);
      final img = renderThumb(only, fonts);
      final px = (await img.toByteData())!.buffer.asUint8List();
      for (var i = 0; i < px.length; i += 4 * 997) {
        expect((px[i], px[i + 1], px[i + 2]), (255, 0, 255));
      }
    });

    test('turned layers: places go there and back', () {
      const p = ThumbPlace(Offset(100, 50), Size(80, 20), 90);
      expect(
        (p.toCanvas(const Offset(40, 0)) - const Offset(100, 90)).distance,
        lessThan(1e-9),
      );
      expect(
        (p.toLocal(const Offset(100, 90)) - const Offset(40, 0)).distance,
        lessThan(1e-9),
      );
      expect(p.contains(const Offset(100, 85)), isTrue);
      expect(p.contains(const Offset(135, 50)), isFalse);
      expect(p.bounds.width, closeTo(20, 1e-9));
    });
  });

  group('snapping', () {
    test('edges, middle and other layers', () {
      final s = snapThumb(
        const Rect.fromLTWH(3, 304, 100, 100),
        const [],
        const Size(1280, 720),
        6,
      );
      expect(s.shift, const Offset(-3, 6));
      expect((s.x, s.y), (0, 360));
      final o = snapThumb(
        const Rect.fromLTWH(200, 200, 50, 50),
        const [Rect.fromLTWH(252, 500, 40, 40)],
        const Size(1280, 720),
        6,
      );
      expect(o.shift, const Offset(2, 0));
      expect(o.y, isNull);
    });

    test('angles hold at right angles', () {
      expect(snapAngle(2.4), 0);
      expect(snapAngle(-88), -90);
      expect(snapAngle(4.4), 4);
      expect(snapAngle(2.4, hold: false), 2);
      expect(snapAngle(190), -170);
    });
  });

  group('jpeg', () {
    (Uint8List, int, int) scene(int w, int h) {
      final px = Uint8List(w * h * 4);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = (y * w + x) * 4;
          px[i] = x * 255 ~/ w;
          px[i + 1] = y * 255 ~/ h;
          px[i + 2] = (x ~/ 16 + y ~/ 16).isEven ? 200 : 40;
          px[i + 3] = 255;
        }
      }
      return (px, w, h);
    }

    test('other programs read it, colours hold', () async {
      // Sides that are not a multiple of eight.
      final (px, w, h) = scene(203, 101);
      final jpg = JpegEncoder(px, w, h).encode(92);
      final img = await decodePicture(jpg);
      expect((img.width, img.height), (w, h));
      final got = (await img.toByteData())!.buffer.asUint8List();
      var sum = 0;
      for (var i = 0; i < px.length; i++) {
        sum += (px[i] - got[i]).abs();
      }
      expect(sum / px.length, lessThan(3));
    });

    test('goes down to fit, never below 70', () {
      final rnd = math.Random(4);
      final (px, w, h) = scene(320, 180);
      for (var i = 0; i < px.length; i++) {
        if (i % 4 != 3) px[i] = (px[i] + rnd.nextInt(60)) & 255;
      }
      ({Uint8List bytes, int quality}) enc(int max) =>
          encodeJpegWithin(px, w, h, quality: 95, maxBytes: max);
      final free = enc(1 << 30);
      expect(free.quality, 95);
      final fit = enc(free.bytes.length * 7 ~/ 10);
      expect(fit.bytes.length, lessThanOrEqualTo(free.bytes.length * 7 ~/ 10));
      expect(fit.quality, inInclusiveRange(70, 94));
      final tight = enc(100);
      expect(tight.quality, 70);
      expect(tight.bytes.length, greaterThan(100));
    });

    test('a page takes well under two seconds', () {
      final (px, w, h) = scene(1280, 720);
      final sw = Stopwatch()..start();
      JpegEncoder(px, w, h).encode(90);
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });
  });
}
