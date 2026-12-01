// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/l10n/app_localizations.dart';
import 'package:inklus/logic/canvas_controller.dart';
import 'package:inklus/models/note.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/models/template.dart';
import 'package:inklus/services/storage_service.dart';
import 'package:inklus/ui/widgets/page_style_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('pattern and extent', () {
    test('templates from before extents keep the extent they had', () {
      PageExtent of(Map<String, dynamic> json) => PageTemplate.fromJson(json).extent;
      expect(of({'type': 'blank'}), PageExtent.infinite);
      expect(of({'type': 'blank', 'infiniteFill': false}), PageExtent.infinite);
      expect(of({'type': 'ruled'}), PageExtent.infinite);
      expect(of({'type': 'ruled', 'infiniteFill': false}), PageExtent.sheet);
      expect(of({'type': 'grid', 'infiniteFill': true, 'scroll': true}), PageExtent.tall);
      expect(of({'type': 'sheet', 'infiniteFill': true}), PageExtent.sheet);
      expect(of({'type': 'custom', 'infiniteFill': true}), PageExtent.infinite);
      expect(of({'type': 'custom', 'infiniteFill': false}), PageExtent.sheet);
      expect(of({'type': 'cornell', 'extent': 'wide'}), PageExtent.sheet);
      expect(of({'type': 'dots', 'extent': 'nonsense', 'infiniteFill': false}), PageExtent.sheet);
    });

    test('every pattern that fills an area can have every extent, and says so in its file', () {
      for (final type in PageStylePicker.patterns) {
        for (final extent in PageExtent.values) {
          final t = PageTemplate(type: type).withExtent(extent);
          expect(t.extent, extent, reason: '$type $extent');
          final back = PageTemplate.fromJson(t.toJson());
          expect(back.type, type);
          expect(back.extent, extent, reason: '$type $extent');
          expect(back.isFinite, extent == PageExtent.sheet);
          expect(back.strip != null, extent == PageExtent.tall || extent == PageExtent.wide);
        }
      }
      // What an older version reads: a long page it knows, a wide one as an infinite page.
      final wide = const PageTemplate(type: TemplateType.hex).withExtent(PageExtent.wide).toJson();
      expect(wide['infiniteFill'], isTrue);
      expect(wide.containsKey('scroll'), isFalse);
      final tall = const PageTemplate(type: TemplateType.hex).withExtent(PageExtent.tall).toJson();
      expect(tall['scroll'], isTrue);
      final sheet = const PageTemplate().withExtent(PageExtent.sheet).toJson();
      expect(sheet['infiniteFill'], isFalse);
    });

    test('a layout is one sheet; the pattern chosen after it keeps what it can', () {
      final wideGrid = const PageTemplate(type: TemplateType.grid, spacing: 40).withExtent(PageExtent.wide);
      final cornell = wideGrid.withType(TemplateType.cornell);
      expect(cornell.extent, PageExtent.sheet);
      expect(cornell.withExtent(PageExtent.infinite).extent, PageExtent.sheet);
      final dots = wideGrid.withType(TemplateType.dots);
      expect(dots.extent, PageExtent.wide);
      expect(dots.spacing, 40);
    });
  });

  group('a wide page', () {
    late Directory tmp;
    const screen = Size(1000, 700);
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      tmp = Directory.systemTemp.createTempSync('inklus_style_');
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    test('is A4 high, keeps the view on its paper and grows to the right', () {
      final c = CanvasController(StorageService(baseDir: tmp), initial: Note.newBlank())
        ..setHapticEnabled(false)
        ..setShapeDetection(false)
        ..viewportSize = screen;
      c.setTemplate(const PageTemplate(type: TemplateType.hex).withExtent(PageExtent.wide));
      final strip = c.page.template.strip!;
      expect(strip.size, const Size(PageTemplate.sheetWidth, PageTemplate.sheetHeight));
      c.fitView(screen);
      // Its whole height is in view, its left edge at the left.
      expect(c.worldToViewport(strip.topLeft, screen).dx, closeTo(24, 1));
      expect(c.worldToViewport(strip.topLeft, screen).dy, greaterThanOrEqualTo(0));
      expect(c.worldToViewport(strip.bottomLeft, screen).dy, lessThanOrEqualTo(screen.height));

      // Nothing can be started above the paper.
      c.setTool(ToolType.pen);
      c.beginStroke(strip.topLeft - const Offset(0, 60), 0.5, tool: ToolType.pen);
      c.endStroke();
      expect(c.page.strokes, isEmpty);

      // An empty page grows a little and stops.
      for (var k = 0; k < 400; k++) {
        c.panBy(const Offset(-200, 0));
      }
      expect(c.page.template.scrollLength, PageTemplate.sheetWidth * 2);
      expect(c.page.template.strip!.height, PageTemplate.sheetHeight);

      // Written near its end, it goes on.
      final at = Offset(c.page.template.strip!.right - 100, 0);
      c.beginStroke(at, 0.5, tool: ToolType.pen);
      c.addStrokePoint(at + const Offset(40, 10), 0.5);
      c.endStroke();
      expect(c.page.strokes, hasLength(1));
      for (var k = 0; k < 40; k++) {
        c.panBy(const Offset(-200, 0));
      }
      expect(c.page.template.scrollLength, greaterThan(PageTemplate.sheetWidth * 2));
      expect(c.page.template.strip!.topLeft, strip.topLeft);

      // Turned into a long page, the paper reaches what is written; nothing is cut off.
      c.setTemplate(c.page.template.withExtent(PageExtent.tall));
      expect(c.page.template.strip!.width, PageTemplate.sheetWidth);
      final low = Offset(0, strip.top + PageTemplate.sheetHeight * 2.2);
      c.setTemplate(c.page.template.withExtent(PageExtent.infinite));
      c.beginStroke(low, 0.5, tool: ToolType.pen);
      c.addStrokePoint(low + const Offset(40, 10), 0.5);
      c.endStroke();
      c.setTemplate(c.page.template.withExtent(PageExtent.tall));
      expect(c.page.template.strip!.contains(low), isTrue);
      c.dispose();
    });
  });

  testWidgets('the picker shows every choice as a picture and gives pattern and size apart', (tester) async {
    var value = const PageTemplate();
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (context, setState) => PageStylePicker(
              value: value,
              onChanged: (t) => setState(() => value = t),
            ),
          ),
        ),
      ),
    ));
    Finder tile(String key) => find.byKey(ValueKey(key));
    for (final type in [...PageStylePicker.patterns, ...PageStylePicker.layouts]) {
      expect(tile('pattern-${type.name}'), findsOneWidget);
    }
    expect(find.text('Hexagons'), findsOneWidget);
    expect(value.extent, PageExtent.infinite);

    await tester.tap(tile('pattern-hex'));
    await tester.pump();
    expect(value.type, TemplateType.hex);
    expect(value.extent, PageExtent.infinite);

    await tester.tap(tile('extent-wide'));
    await tester.pump();
    expect((value.type, value.extent), (TemplateType.hex, PageExtent.wide));

    // A layout is a single sheet, and the other sizes cannot be chosen for it.
    await tester.tap(tile('pattern-weekly'));
    await tester.pump();
    expect((value.type, value.extent), (TemplateType.weekly, PageExtent.sheet));
    await tester.tap(tile('extent-infinite'), warnIfMissed: false);
    await tester.pump();
    expect(value.extent, PageExtent.sheet);

    // Back on a pattern, the size asked for before returns.
    await tester.tap(tile('pattern-grid'));
    await tester.pump();
    expect((value.type, value.extent), (TemplateType.grid, PageExtent.wide));
    await tester.tap(tile('extent-sheet'));
    await tester.pump();
    expect(value.isFinite, isTrue);
    expect(tester.takeException(), isNull);
  });
}
