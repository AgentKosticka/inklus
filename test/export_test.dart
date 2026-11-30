// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart' hide Page;
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/models/page.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/models/template.dart';
import 'package:inklus/services/export_service.dart';

/// Retirement: export should include content at negative coordinates (the sheet focused on the
/// world's origin).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<int> opaquePixels(Page page) async {
    final png = await ExportService.renderPagePng(
      page,
      sheetSize: const Size(600, 800),
      imageCache: const {},
      options: const ExportOptions(transparentBackground: true),
    );
    final codec = await ui.instantiateImageCodec(png);
    final img = (await codec.getNextFrame()).image;
    final data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    var count = 0;
    for (var i = 3; i < data.lengthInBytes; i += 4) {
      if (data.getUint8(i) > 0) count++;
    }
    return count;
  }

  /// Pixels that are not white paper with template included.
  Future<int> inkPixels(Page page) async {
    final png = await ExportService.renderPagePng(
      page,
      sheetSize: const Size(600, 800),
      imageCache: const {},
      options: const ExportOptions(),
    );
    final img = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
    final data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    var count = 0;
    for (var i = 0; i < data.lengthInBytes; i += 4) {
      if (data.getUint8(i) < 240 || data.getUint8(i + 1) < 240 || data.getUint8(i + 2) < 240) {
        count++;
      }
    }
    return count;
  }

  Stroke line(double y) => Stroke(
        id: 'l$y',
        points: [StrokePoint(-250, y, 0.5), StrokePoint(-150, y, 0.5)],
        tool: ToolType.pen,
        colorValue: 0xFF000000,
        size: 6,
      );

  testWidgets('finite leaf: an upper left strap is exported', (tester) async {
    final page = Page.blank(template: const PageTemplate(type: TemplateType.sheet))
      ..strokes.add(line(-300));
    final n = await tester.runAsync(() => opaquePixels(page));
    expect(n, greaterThan(100));
  });

  testWidgets('Infinite canvas: negative content exported', (tester) async {
    final page = Page.blank(template: const PageTemplate(type: TemplateType.blank))
      ..strokes.add(line(-300));
    final n = await tester.runAsync(() => opaquePixels(page));
    expect(n, greaterThan(100));
  });

  testWidgets('sheets with structure: they are finite and exported with their scrape', (tester) async {
    for (final type in [...kStructuredTemplates, TemplateType.millimeter]) {
      final page = Page.blank(
          template: PageTemplate(type: type, infiniteFill: type == TemplateType.millimeter));
      expect(page.template.isFinite, type != TemplateType.millimeter,
          reason: '$type: estructuradas finitas, milimetrado infinito por defecto');
      final n = await tester.runAsync(() => inkPixels(page));
      expect(n, greaterThan(500), reason: '$type debe pintar su estructura');
    }
  });
}
