// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/models/image_item.dart';
import 'package:inklus/models/page.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/ui/canvas/dark_canvas.dart';
import 'package:inklus/ui/canvas/world_painter.dart';
import 'package:inklus/ui/theme/dark_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

/// The editor paints a dark page directly in the colours it shows. It has to look like the page
/// filter that thumbnails still use, and leave photos alone.
void main() {
  Future<List<int>> pixel(ui.Picture picture, int w, int h, int x, int y) async {
    final image = await picture.toImage(w, h);
    final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    final at = (y * w + x) * 4;
    return [for (var k = 0; k < 4; k++) data.getUint8(at + k)];
  }

  Future<ui.Image> solid(Color c) {
    final r = ui.PictureRecorder();
    ui.Canvas(r).drawRect(const Rect.fromLTWH(0, 0, 4, 4), Paint()..color = c);
    return r.endRecording().toImage(4, 4);
  }

  testWidgets('a painted colour goes down as the dark page shows it', (tester) async {
    await tester.runAsync(() async {
      for (final c in const [Color(0xFF000000), Color(0xFFFEFDF9), Color(0xFFB3261E), Color(0xFF1E88E5)]) {
        final r = ui.PictureRecorder();
        DarkCanvas(ui.Canvas(r)).drawRect(const Rect.fromLTWH(0, 0, 8, 8), Paint()..color = c);
        final got = await pixel(r.endRecording(), 8, 8, 4, 4);
        final want = darkPageShows(c);
        expect(got[0], closeTo((want.r * 255).round(), 1), reason: '$c');
        expect(got[1], closeTo((want.g * 255).round(), 1), reason: '$c');
        expect(got[2], closeTo((want.b * 255).round(), 1), reason: '$c');
      }
    });
  });

  testWidgets('the paint handed in is not changed', (tester) async {
    final paint = Paint()
      ..color = const Color(0xFF102030)
      ..strokeWidth = 3;
    final r = ui.PictureRecorder();
    DarkCanvas(ui.Canvas(r)).drawLine(Offset.zero, const Offset(5, 5), paint);
    r.endRecording();
    expect(paint.color.toARGB32(), 0xFF102030);
    expect(paint.strokeWidth, 3);
  });

  testWidgets('a page painted dark matches the page filter, and its photo keeps its colours', (tester) async {
    await tester.runAsync(() async {
      const skin = Color(0xFFE0AC8C);
      final page = Page.blank()
        ..strokes.add(Stroke(
          id: 's',
          tool: ToolType.pen,
          colorValue: 0xFF1E88E5,
          size: 12,
          points: [for (var i = 0; i <= 20; i++) StrokePoint(-40.0 + i * 4, 20, 0.5)],
        ))
        ..images.add(ImageItem(id: 'i', localPath: 'photo', x: 0, y: -20, width: 30, height: 30));
      final cache = {'photo': await solid(skin)};
      ui.Picture render({required bool direct}) {
        final r = ui.PictureRecorder();
        final raw = ui.Canvas(r);
        if (!direct) raw.saveLayer(null, Paint()..colorFilter = kDarkPageFilter);
        final c = direct ? DarkCanvas(raw) : raw;
        c.translate(50, 50);
        paintWorld(
          c,
          visibleWorldRect: const Rect.fromLTRB(-50, -50, 50, 50),
          page: page,
          sheetSize: page.template.sheetSize,
          imageCache: cache,
          darkPage: !direct,
        );
        if (!direct) raw.restore();
        return r.endRecording();
      }

      // Paper, then the middle of the ink stroke.
      for (final at in const [(5, 5), (50, 70)]) {
        final filtered = await pixel(render(direct: false), 100, 100, at.$1, at.$2);
        final direct = await pixel(render(direct: true), 100, 100, at.$1, at.$2);
        for (var k = 0; k < 3; k++) {
          expect(direct[k], closeTo(filtered[k], 3), reason: 'at $at channel $k');
        }
      }
      final photo = await pixel(render(direct: true), 100, 100, 50, 30);
      expect(photo[0], closeTo(0xE0, 2));
      expect(photo[1], closeTo(0xAC, 2));
      expect(photo[2], closeTo(0x8C, 2));
    });
  });

  test('text is laid out in the colours the dark page shows', () {
    final r = ui.PictureRecorder();
    final dark = DarkCanvas(ui.Canvas(r));
    const span = TextSpan(
      text: 'a',
      style: TextStyle(color: Color(0xFF000000), backgroundColor: Color(0xFFFFF176)),
      children: [TextSpan(text: 'b', style: TextStyle(color: Color(0xFFB3261E)))],
    );
    final turned = spanOn(dark, span) as TextSpan;
    expect(turned.style!.color, darkPageShows(const Color(0xFF000000)));
    expect(turned.style!.backgroundColor, darkPageShows(const Color(0xFFFFF176)));
    expect((turned.children!.single as TextSpan).style!.color, darkPageShows(const Color(0xFFB3261E)));
    expect(turned.toPlainText(), 'ab');
    expect(identical(spanOn(ui.Canvas(ui.PictureRecorder()), span), span), isTrue);
    expect(inkOn(dark, const Color(0xFFFFFFFF)), darkPageShows(const Color(0xFFFFFFFF)));
    r.endRecording();
  });
}
