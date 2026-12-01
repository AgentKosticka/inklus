// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/canvas_controller.dart';
import 'package:inklus/models/note.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/models/template.dart';
import 'package:inklus/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory tmp;
  const screen = Size(1000, 700);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('inklus_view_');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  CanvasController open(Note note) => CanvasController(StorageService(baseDir: tmp), initial: note)
    ..setHapticEnabled(false)
    ..setShapeDetection(false)
    ..viewportSize = screen;

  test('a note opens where it was left: the same page, zoom and place', () async {
    final note = Note.newBlank();
    final first = open(note)..ensureViewInitialized(screen);
    await Future<void>.delayed(Duration.zero);
    first.addPage();
    first.ensureViewInitialized(screen);
    first.setView(2.5, const Offset(-340, -120));
    first.dispose();

    final again = open(note)..ensureViewInitialized(screen);
    expect(again.pageIndex, 1);
    expect(again.scale, 2.5);
    expect(again.translate, const Offset(-340, -120));
    again.dispose();

    // Another note knows nothing of it.
    final other = open(Note.newBlank())..ensureViewInitialized(screen);
    expect(other.scale, isNot(2.5));
    other.dispose();
  });

  test('a long page is A4 wide, keeps the view on its paper and grows as its end is reached', () {
    final c = open(Note.newBlank());
    c.setTemplate(const PageTemplate(type: TemplateType.ruled, infiniteFill: true, scroll: true));
    expect(c.page.template.isFinite, isFalse);
    final strip = c.page.template.strip!;
    expect(strip.width, PageTemplate.sheetWidth);
    expect(strip.height, PageTemplate.sheetHeight);
    c.fitView(screen);
    // Its top is at the top of the screen, its whole width in view.
    expect(c.worldToViewport(strip.topLeft, screen).dy, closeTo(24, 1));
    expect(c.worldToViewport(strip.topLeft, screen).dx, greaterThanOrEqualTo(0));
    expect(c.worldToViewport(strip.topRight, screen).dx, lessThanOrEqualTo(screen.width));

    // Nothing can be started beside the paper.
    c.setTool(ToolType.pen);
    c.beginStroke(strip.topLeft - const Offset(60, 0), 0.5, tool: ToolType.pen);
    c.endStroke();
    expect(c.page.strokes, isEmpty);

    // Scrolling down an empty page: it grows a little, then stops; it does not run away.
    for (var k = 0; k < 400; k++) {
      c.panBy(const Offset(0, -200));
    }
    expect(c.page.template.scrollLength, PageTemplate.sheetHeight * 2);
    final bottom = c.viewportToWorld(const Offset(0, 700), screen).dy;
    expect(bottom, lessThanOrEqualTo(c.page.template.strip!.bottom + 60 / c.scale));

    // Something written near the end: the next sheet comes as the end is reached, and what
    // was written stays where it was.
    final at = Offset(0, c.page.template.strip!.bottom - 100);
    c.beginStroke(at, 0.5, tool: ToolType.pen);
    c.addStrokePoint(at + const Offset(40, 10), 0.5);
    c.endStroke();
    expect(c.page.strokes, hasLength(1));
    final y = c.page.strokes.single.points.first.y;
    for (var k = 0; k < 40; k++) {
      c.panBy(const Offset(0, -200));
    }
    expect(c.page.template.scrollLength, greaterThan(PageTemplate.sheetHeight * 2));
    expect(c.page.strokes.single.points.first.y, y);
    expect(c.page.template.strip!.top, strip.top);

    final saved = PageTemplate.fromJson(c.page.template.toJson());
    expect(saved.scroll, isTrue);
    expect(saved.scrollLength, c.page.template.scrollLength);
    // A sheet is never a long page, whatever a file says, and a length is kept in bounds.
    expect(PageTemplate.fromJson({'type': 'sheet', 'scroll': true}).scroll, isFalse);
    expect(PageTemplate.fromJson({'type': 'blank', 'scroll': true, 'scrollLen': 1e30}).scrollLength,
        PageTemplate.sheetHeight * 400);
    c.dispose();
  });
}
