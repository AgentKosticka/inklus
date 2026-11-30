// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/models/image_item.dart';
import 'package:inklus/models/page.dart';
import 'package:inklus/services/image_service.dart';
import 'package:inklus/ui/canvas/world_painter.dart';
import 'package:inklus/ui/theme/dark_page.dart';

ImageItem _item({double rotation = 0, bool locked = false, ui.Rect? crop}) => ImageItem(
      id: 'i',
      localPath: 'p',
      x: 100,
      y: 50,
      width: 200,
      height: 80,
      rotation: rotation,
      locked: locked,
      crop: crop,
    );

void _near(ui.Offset a, ui.Offset b) => expect((a - b).distance, lessThan(1e-6), reason: '$a vs $b');

Future<ui.Image> _solid(List<int> rgb) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    const ui.Rect.fromLTWH(0, 0, 4, 4),
    ui.Paint()..color = ui.Color.fromARGB(255, rgb[0], rgb[1], rgb[2]),
  );
  return recorder.endRecording().toImage(4, 4);
}

void main() {
  group('rotated frame', () {
    test('upright handles sit on the rectangle', () {
      final i = _item();
      _near(i.resizeHandle, i.rect.bottomRight);
      _near(i.topCenter, i.rect.topCenter);
      _near(i.rotateHandle(30), i.rect.topCenter - const ui.Offset(0, 30));
      expect(i.bounds, i.rect);
    });

    test('a quarter turn carries the frame and handles with the picture', () {
      final i = _item(rotation: pi / 2);
      // The drawn bottom right corner is now at the bottom left of the centre.
      _near(i.resizeHandle, const ui.Offset(100 - 40, 50 + 100));
      // The rotate handle leaves through the drawn top edge, which now faces right.
      _near(i.rotateHandle(30), const ui.Offset(100 + 40 + 30, 50));
      final b = i.bounds;
      expect(b.width, closeTo(80, 1e-6));
      expect(b.height, closeTo(200, 1e-6));
      // A point inside the upright rectangle but outside the turned picture is not a hit.
      expect(i.contains(const ui.Offset(190, 50)), isFalse);
      expect(i.contains(const ui.Offset(100, 140)), isTrue);
    });

    test('toLocal and toWorld undo each other', () {
      final i = _item(rotation: 0.7);
      const p = ui.Offset(31, -12);
      _near(i.toLocal(i.toWorld(p)), p);
      for (final c in i.corners) {
        expect(i.contains(c), isTrue);
      }
    });
  });

  group('lock and crop', () {
    test('are kept through JSON and left out when unset', () {
      final plain = _item().toJson();
      expect(plain.containsKey('locked'), isFalse);
      expect(plain.containsKey('crop'), isFalse);
      final back = ImageItem.fromJson(
        _item(locked: true, crop: const ui.Rect.fromLTRB(0.1, 0.2, 0.9, 0.8)).toJson(),
      );
      expect(back.locked, isTrue);
      expect(back.crop, const ui.Rect.fromLTRB(0.1, 0.2, 0.9, 0.8));
    });

    test('a broken crop shows the whole picture', () {
      for (final bad in [
        [0.5, 0.5, 0.5, 0.5],
        [0.9, 0.1, 0.1, 0.9],
        [0, 0, 1],
        'x',
        [0, 0, 'a', 1],
      ]) {
        final json = _item().toJson()..['crop'] = bad;
        expect(ImageItem.fromJson(json).crop, isNull, reason: '$bad');
      }
      final wide = _item().toJson()..['crop'] = [-3, 0, 9, 1];
      expect(ImageItem.fromJson(wide).crop, isNull);
    });

    test('copyWith keeps, replaces and clears the crop', () {
      final i = _item(crop: const ui.Rect.fromLTRB(0, 0, 0.5, 1));
      expect(i.copyWith(x: 1).crop, i.crop);
      expect(i.copyWith(clearCrop: true).crop, isNull);
      expect(i.copyWith(locked: true).locked, isTrue);
      expect(i.sourceRect(const ui.Size(400, 100)), const ui.Rect.fromLTRB(0, 0, 200, 100));
    });
  });

  group('pictures on a dark page', () {
    test('turning the pixels round twice gives the picture back', () {
      final rng = Random(4);
      final px = Uint8List.fromList([for (var i = 0; i < 4000; i++) i % 4 == 3 ? 255 : rng.nextInt(256)]);
      final once = darkInkPixels(Uint8List.fromList(px));
      expect(once, isNot(px));
      // One pixel agrees with the single colour arithmetic.
      expect(
        darkInk(ui.Color.fromARGB(255, px[0], px[1], px[2])),
        ui.Color.fromARGB(255, once[0], once[1], once[2]),
      );
      expect(darkInkPixels(once), px);
    });

    test('clear pixels stay clear', () {
      final px = Uint8List.fromList([0, 0, 0, 0, 60, 30, 10, 128]);
      final out = darkInkPixels(Uint8List.fromList(px));
      expect(out.sublist(0, 4), [0, 0, 0, 0]);
      expect(out[7], 128);
      for (var k = 4; k < 7; k++) {
        expect(out[k], lessThanOrEqualTo(128));
      }
    });

    testWidgets('the dark copy of a picture is the picture with every pixel turned round', (tester) async {
      await tester.runAsync(() async {
        final copy = await ImageService.darkCopy(await _solid([224, 172, 140]))
            .timeout(const Duration(seconds: 10));
        final data = (await copy.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        final want = darkInk(const ui.Color.fromARGB(255, 224, 172, 140));
        expect(data.getUint8(0), (want.r * 255).round());
        expect(data.getUint8(1), (want.g * 255).round());
        expect(data.getUint8(2), (want.b * 255).round());
        expect(copy.width, 4);
      });
    });

    testWidgets('a photo painted for the dark page comes out in its own colours', (tester) async {
      await tester.runAsync(() async {
        // Skin, sky, grass, shadow, highlight: ordinary photo colours.
        const colours = [
          [224, 172, 140],
          [120, 170, 220],
          [70, 130, 60],
          [35, 30, 28],
          [240, 238, 230],
        ];
        for (final c in colours) {
          final photo = await _solid(c);
          final page = Page.blank()
            ..images.add(ImageItem(id: 'i', localPath: 'photo', x: 0, y: 0, width: 40, height: 40));
          final recorder = ui.PictureRecorder();
          final canvas = ui.Canvas(recorder);
          // The page's own filter, as the screen applies it where the shader is not available.
          canvas.saveLayer(null, ui.Paint()..colorFilter = kDarkPageFilter);
          canvas.translate(20, 20);
          paintWorld(
            canvas,
            visibleWorldRect: const ui.Rect.fromLTRB(-20, -20, 20, 20),
            page: page,
            sheetSize: page.template.sheetSize,
            imageCache: {'photo': photo},
            omitTemplate: true,
            darkPage: true,
          );
          canvas.restore();
          final shown = await recorder.endRecording().toImage(40, 40);
          final data = (await shown.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          final at = (20 * 40 + 20) * 4;
          for (var k = 0; k < 3; k++) {
            expect(data.getUint8(at + k), closeTo(c[k], 4), reason: '$c channel $k');
          }
        }
      });
    });
  });
}
