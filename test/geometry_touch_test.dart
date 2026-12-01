// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/l10n/app_localizations.dart';
import 'package:inklus/logic/canvas_controller.dart';
import 'package:inklus/models/construction.dart';
import 'package:inklus/services/image_service.dart';
import 'package:inklus/services/storage_service.dart';
import 'package:inklus/ui/canvas/drawing_canvas.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

/// Fingers and the ruler where they meet a construction.
void main() {
  late Directory tmp;
  late CanvasController c;
  const a = Offset(120, 160), b = Offset(240, 200);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('inklus_geo_touch_');
    c = CanvasController(StorageService(baseDir: tmp))
      ..setHapticEnabled(false)
      ..setShapeDetection(false);
  });

  tearDown(() {
    c.dispose();
    tmp.deleteSync(recursive: true);
  });

  /// A canvas with the segment [a]–[b] on it and the pen in hand again.
  Future<void> pumpWithSegment(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: DrawingCanvas(controller: c, imageService: ImageService())),
    ));
    await tester.pump();
    c.setGeoTool(GeoTool.segment);
    await tester.pump();
    final pen = await tester.startGesture(a, kind: PointerDeviceKind.stylus);
    await pen.moveTo(b);
    await pen.up();
    await tester.pump();
    expect(c.page.geometry, hasLength(3));
    expect(c.geoTool, isNull);
    // Lets the "pen was just here" window of palm rejection run out.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 450)));
  }

  List<Offset> points() => [
        for (final f in resolveGeometry(c.page.geometry))
          if (f != null && f.point) f.p,
      ];

  testWidgets('two fingers zoom the page when one of them lands on a point', (tester) async {
    await pumpWithSegment(tester);
    c.setFingerDrawing(false);
    await tester.pump();
    final before = points();
    final scale = c.scale;
    final strokes = c.page.strokes.length;

    final onPoint = await tester.startGesture(a, kind: PointerDeviceKind.touch, pointer: 11);
    await tester.pump();
    final beside = await tester.startGesture(const Offset(400, 400), kind: PointerDeviceKind.touch, pointer: 12);
    await tester.pump();
    for (var i = 1; i <= 10; i++) {
      await beside.moveTo(Offset(400 + i * 20, 400 + i * 20));
      await tester.pump();
    }
    expect(c.scale, greaterThan(scale * 1.3));
    await beside.up();
    await onPoint.up();
    await tester.pump();
    expect(points(), before, reason: 'the point under the finger was not dragged');
    expect(c.page.strokes, hasLength(strokes));

    // The other way round: the first finger beside, the second on the point.
    final zoomed = c.scale;
    final at = c.worldToViewport(before.first, const Size(800, 600));
    final first = await tester.startGesture(at + const Offset(250, 200), kind: PointerDeviceKind.touch, pointer: 13);
    await tester.pump();
    final second = await tester.startGesture(at, kind: PointerDeviceKind.touch, pointer: 14);
    await tester.pump();
    for (var i = 1; i <= 10; i++) {
      await first.moveTo(at + Offset(250 - i * 12, 200 - i * 10));
      await tester.pump();
    }
    expect(c.scale, lessThan(zoomed * 0.8));
    await first.up();
    await second.up();
    await tester.pump();
    expect(points(), before);
    await tester.runAsync(c.flush);
  });

  testWidgets('a point under the ruler cannot be grabbed through it', (tester) async {
    await pumpWithSegment(tester);
    final before = points();
    final onPoint = c.worldToViewport(before.first, const Size(800, 600));

    // Without the ruler a finger drags the point, once it is selected.
    c.selectGeometryAt(before.first);
    await tester.pump();
    var pen = await tester.startGesture(onPoint, kind: PointerDeviceKind.touch);
    for (var i = 1; i <= 6; i++) {
      await pen.moveTo(onPoint + Offset(0, i * 10.0));
    }
    await pen.up();
    await tester.pump();
    expect(points(), isNot(before));
    c.undo();
    await tester.pump();
    expect(points(), before);

    c.toggleRuler();
    c.setRulerTransform(before.first, 0);
    await tester.pump();
    expect(c.hitsRuler(before.first), isTrue);
    pen = await tester.startGesture(onPoint, kind: PointerDeviceKind.touch);
    for (var i = 1; i <= 6; i++) {
      await pen.moveTo(onPoint + Offset(0, i * 10.0));
    }
    await pen.up();
    await tester.pump();
    expect(points(), before, reason: 'the press belongs to the ruler lying on top');
    await tester.runAsync(c.flush);
  });
}
