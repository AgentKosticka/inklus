// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/constants.dart';
import 'package:inklus/logic/canvas_controller.dart';
import 'package:inklus/logic/ruler.dart';
import 'package:inklus/logic/stroke_engine.dart';
import 'package:inklus/models/flashcard.dart';
import 'package:inklus/models/note.dart';
import 'package:inklus/models/page.dart';
import 'package:inklus/models/construction.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/services/image_service.dart';
import 'package:inklus/services/storage_service.dart';
import 'package:inklus/ui/canvas/drawing_canvas.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Realty (pointer events) onto the canvas: pencil, palm and finger.
void main() {
  late Directory tmp;
  late CanvasController c;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('inklus_input_');
    c = CanvasController(StorageService(baseDir: tmp))
      ..setHapticEnabled(false)
      ..setShapeDetection(false);
  });

  tearDown(() {
    c.dispose();
    tmp.deleteSync(recursive: true);
  });

  Future<void> pumpCanvas(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DrawingCanvas(controller: c, imageService: ImageService()),
      ),
    ));
    await tester.pump();
  }

  /// Lets the "pen was just here" window of palm rejection run out.
  Future<void> penAway(WidgetTester tester) =>
      tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 450)));

  /// Cancel the autosaved pending (timer) saving for real.
  Future<void> finish(WidgetTester tester) =>
      tester.runAsync(c.flush);

  /// Presses [at] and stays there until it counts as a hold.
  Future<void> hold(WidgetTester tester, Offset at, PointerDeviceKind kind) async {
    final g = await tester.startGesture(at, kind: kind);
    await tester.pump(const Duration(milliseconds: 700));
    await g.up();
    await tester.pumpAndSettle();
  }

  Future<void> drag(WidgetTester tester, Offset from, PointerDeviceKind kind,
      {int pointer = 1}) async {
    final g = await tester.startGesture(from, kind: kind, pointer: pointer);
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(from + Offset(i * 8.0, 0));
    }
    await g.up();
    await tester.pump();
  }

  testWidgets('drag previews a segment until release, then delete an endpoint and undo', (tester) async {
    await pumpCanvas(tester);
    c.setGeoKeepTool(true);
    c.setGeoTool(GeoTool.segment);
    await tester.pump();
    await tester.tap(find.byTooltip('Geometry style'));
    await tester.pumpAndSettle();
    // The style opens as a small popover under the colour dot and applies as it is touched.
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(find.text('Dashed'));
    await tester.pump();
    await tester.tap(find.byTooltip('#B3261E'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(4, 300));
    await tester.pumpAndSettle();
    expect(find.text('Dashed'), findsNothing);
    final pen = await tester.startGesture(const Offset(120,160),kind: PointerDeviceKind.stylus);
    await pen.moveTo(const Offset(180,180));
    await pen.moveTo(const Offset(240,200));
    await tester.pump();
    expect(c.page.geometry, isEmpty);
    await pen.up();
    await tester.pump();
    expect(c.page.geometry.last.kind, GeoKind.segment);
    final saved = Construction.fromJson(c.page.geometry.last.toJson());
    expect(saved.style.pattern,GeoPattern.dashed);
    expect(saved.style.color,0xFFB3261E);
    expect(c.page.geometry, hasLength(3));
    expect(c.geoTool, GeoTool.segment, reason: 'a pinned tool stays');
    c.setGeoTool(GeoTool.edit);
    await tester.pump();
    // With the cursor a tap selects; holding opens the menu.
    final tapPoint = await tester.startGesture(const Offset(120,160),kind: PointerDeviceKind.stylus);
    await tapPoint.up();
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsNothing);
    expect(c.hasSelectedGeometry, isTrue);
    await hold(tester, const Offset(120,160), PointerDeviceKind.stylus);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(c.page.geometry, hasLength(1));
    expect(c.page.geometry.single.label, 'B');
    c.undo();
    expect(c.page.geometry, hasLength(3));
    c.setTool(ToolType.pen);
    await tester.pump();
    expect(c.geoTool, isNull);
    await drag(tester,const Offset(150,300),PointerDeviceKind.stylus);
    expect(c.page.strokes, hasLength(1));
    await finish(tester);
  });

  testWidgets('a construction tool hands the page back to the pen after one object', (tester) async {
    await pumpCanvas(tester);
    c.setGeoTool(GeoTool.segment);
    await tester.pump();
    final pen = await tester.startGesture(const Offset(120,160),kind: PointerDeviceKind.stylus);
    await pen.moveTo(const Offset(240,200));
    await pen.up();
    await tester.pump();
    expect(c.page.geometry, hasLength(3));
    expect(c.geoTool, isNull);
    await drag(tester,const Offset(150,300),PointerDeviceKind.stylus);
    expect(c.page.strokes, hasLength(1), reason: 'writing continues without closing anything');
    expect(c.page.geometry, hasLength(3));
    // The geometry bar stays for the next object: one tap arms a tool, the cross puts it away.
    expect(c.geoBarOpen, isTrue);
    await tester.tap(find.byTooltip('Circle'));
    await tester.pump();
    expect(c.geoTool, GeoTool.circle);
    expect(find.byTooltip('Polygon sides: 4'), findsNothing);
    await tester.tap(find.byTooltip('Regular polygon'));
    await tester.pump();
    await tester.tap(find.byTooltip('Polygon sides: 4'));
    await tester.pump();
    expect(c.geoSides, 4);
    await tester.tap(find.byTooltip('Return to handwriting'));
    await tester.pump();
    expect(c.geoTool, isNull);
    expect(c.geoBarOpen, isFalse);
    expect(find.byTooltip('Circle'), findsNothing);
    await finish(tester);
  });

  testWidgets('while writing, a finger moves a point, the pen writes over it, a tap selects and a hold opens the menu', (tester) async {
    await pumpCanvas(tester);
    // A pen is in use: fingers move things, they do not write.
    c.onStylusDetected();
    c.setGeometry(const [
      Construction(GeoKind.point, position: Offset(0, 0), label: 'A'),
      Construction(GeoKind.point, position: Offset(120, 0), label: 'B'),
      Construction(GeoKind.segment, a: 0, b: 1),
    ]);
    await tester.pump();
    final a = c.worldToViewport(Offset.zero, c.viewportSize);
    final b = c.worldToViewport(const Offset(120, 0), c.viewportSize);

    // A finger that lands on an object which is not selected is on its way across the page:
    // the page scrolls, the object stays.
    final untouched = c.page.geometry;
    final view = c.translate;
    await drag(tester, a, PointerDeviceKind.touch);
    expect(identical(c.page.geometry, untouched), isTrue);
    expect(c.translate.dx, closeTo(view.dx + 80, 1));
    c.setView(c.scale, view);
    await tester.pump();
    // A tap selects it, and then one finger drags it.
    await tester.tapAt(a);
    await tester.pump();
    expect(c.selectedGeometryIndices, {0});
    final before = c.page.geometry[0].position;
    final finger = await tester.startGesture(a, kind: PointerDeviceKind.touch);
    await finger.moveTo(a + const Offset(0, 30));
    await finger.moveTo(a + const Offset(0, 60));
    await finger.up();
    await tester.pump();
    expect(c.page.geometry[0].position.dy, greaterThan(before.dy + 20));
    expect(c.page.strokes, isEmpty, reason: 'a finger must not leave ink on a point');
    c.undo();
    expect(c.page.geometry[0].position, before, reason: 'one undo step per drag');
    await tester.pump();
    // Starting on the body, once that is selected, translates both ends together.
    await tester.tapAt((a + b) / 2);
    await tester.pump();
    await drag(tester, (a + b) / 2, PointerDeviceKind.touch);
    final moved = c.page.geometry[0].position;
    expect(moved.dx, greaterThan(0));
    expect(c.page.geometry[1].position - moved, const Offset(120, 0));
    c.undo();
    await tester.pump();

    // The pen writes, wherever its stroke starts: on a point, on a line, beside them.
    final geometry = c.page.geometry;
    await drag(tester, a, PointerDeviceKind.stylus);
    await drag(tester, (a + b) / 2, PointerDeviceKind.stylus);
    await drag(tester, (a + b) / 2 + const Offset(0, 60), PointerDeviceKind.stylus);
    expect(c.page.strokes, hasLength(3));
    expect(identical(c.page.geometry, geometry), isTrue, reason: 'the pen moved nothing');

    // A tap of the pen on an object selects it and leaves no dot.
    final tapA = await tester.startGesture(a, kind: PointerDeviceKind.stylus);
    await tapA.up();
    await tester.pumpAndSettle();
    expect(c.page.strokes, hasLength(3));
    expect(c.selectedGeometryIndices, {0});
    expect(find.text('Delete'), findsNothing);
    c.clearLassoSelection();
    // Beside every object it is a dot of ink, as it always was.
    final dot = await tester.startGesture(a + const Offset(0, 90), kind: PointerDeviceKind.stylus);
    await dot.up();
    await tester.pumpAndSettle();
    expect(c.hasSelectedGeometry, isFalse);

    await penAway(tester);
    final tapB = await tester.startGesture(b, kind: PointerDeviceKind.touch);
    await tapB.up();
    await tester.pumpAndSettle();
    expect(c.selectedGeometryIndices, {1}, reason: 'a tap of a finger selects');
    expect(find.text('Delete'), findsNothing);
    await hold(tester, b, PointerDeviceKind.touch);
    expect(find.text('Delete'), findsOneWidget);
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Q');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(c.page.geometry[1].label, 'Q');

    // Holding the pen still on an object opens the same menu, and leaves no ink.
    final strokes = c.page.strokes.length;
    await hold(tester, a, PointerDeviceKind.stylus);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(c.page.geometry, hasLength(1), reason: 'the segment goes with its endpoint');
    expect(c.page.strokes, hasLength(strokes));
    await finish(tester);
  });

  testWidgets('a circle rim opens its menu and translates the centre and radius point', (tester) async {
    await pumpCanvas(tester);
    // A pen is in use: fingers move things, they do not write.
    c.onStylusDetected();
    c.setGeometry(const [
      Construction(GeoKind.point),
      Construction(GeoKind.point, position: Offset(80, 0)),
      Construction(GeoKind.circle, a: 0, b: 1),
    ]);
    await tester.pump();
    final rim = c.worldToViewport(const Offset(0, 80), c.viewportSize);
    await tester.longPressAt(rim);
    await tester.pumpAndSettle();
    expect(find.text('Show radius'), findsOneWidget);
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    await tester.tapAt(rim);
    await tester.pump();
    await drag(tester, rim, PointerDeviceKind.touch);
    final centre = c.page.geometry[0].position;
    expect(centre.dx, greaterThan(0));
    expect(c.page.geometry[1].position - centre, const Offset(80, 0));
    expect(c.page.strokes, isEmpty);
    c.undo();
    expect(c.page.geometry[0].position, Offset.zero);
    await finish(tester);
  });

  testWidgets('a palm, a finger beside the pen and a pinch leave points where they are', (tester) async {
    await pumpCanvas(tester);
    // A pen is in use: fingers move things, they do not write.
    c.onStylusDetected();
    c.setGeometry(const [Construction(GeoKind.point, label: 'A')]);
    await tester.pump();
    final a = c.worldToViewport(Offset.zero, c.viewportSize);

    // A wide contact is a palm, wherever it lands.
    await tester.sendEventToBinding(PointerDownEvent(pointer: 40, position: a, radiusMajor: 60));
    await tester.sendEventToBinding(PointerMoveEvent(
        pointer: 40, position: a + const Offset(0, 80), delta: const Offset(0, 80), radiusMajor: 60));
    await tester.sendEventToBinding(PointerUpEvent(pointer: 40, position: a + const Offset(0, 80)));
    await tester.pumpAndSettle();
    expect(c.page.geometry.single.position, Offset.zero);
    expect(find.text('Delete'), findsNothing);

    // The pen is writing elsewhere: the hand that brushes the point is not editing it.
    final pen = await tester.startGesture(a + const Offset(200, 200), kind: PointerDeviceKind.stylus, pointer: 5);
    final hand = await tester.startGesture(a, kind: PointerDeviceKind.touch, pointer: 6);
    await hand.moveTo(a + const Offset(0, 80));
    await hand.up();
    await pen.up();
    await tester.pumpAndSettle();
    expect(c.page.geometry.single.position, Offset.zero);
    expect(find.text('Delete'), findsNothing);
    await penAway(tester);

    // A second finger added while one drags an object scales and turns it: the page stays.
    final view = (c.scale, c.translate);
    c.selectGeometryAt(Offset.zero);
    final first = await tester.startGesture(a, kind: PointerDeviceKind.touch, pointer: 10);
    await first.moveTo(a + const Offset(0, 20));
    await first.moveTo(a + const Offset(0, 40));
    await tester.pump();
    final dragged = c.page.geometry.single.position;
    expect(dragged, isNot(Offset.zero), reason: 'one finger drags the point');
    final second = await tester.startGesture(a + const Offset(150, 40), kind: PointerDeviceKind.touch, pointer: 11);
    for (var k = 1; k <= 20; k++) {
      await second.moveTo(a + Offset(150.0 + 5 * k, 40));
    }
    await first.up();
    await second.up();
    await tester.pumpAndSettle();
    expect((c.scale, c.translate), view, reason: 'the page did not move');
    // (Until the spread is clearly a resize the point goes with the fingers' middle; after
    // that it stays under the finger that holds it.)
    expect((c.page.geometry.single.position - dragged).distance, lessThan(15),
        reason: 'the point stays with the finger that holds it');
    expect(find.text('Delete'), findsNothing);
    c.undo();
    expect(c.page.geometry.single.position, dragged, reason: 'the two fingers were one step');
    c.undo();
    expect(c.page.geometry.single.position, Offset.zero, reason: 'and the drag before them another');
    await finish(tester);
  });

  testWidgets('an object is restyled from a popover beside it, live and as one undo step', (tester) async {
    await pumpCanvas(tester);
    c.setGeometry(const [
      Construction(GeoKind.point, position: Offset(0, 0), label: 'A'),
      Construction(GeoKind.point, position: Offset(160, 0), label: 'B'),
      Construction(GeoKind.segment, a: 0, b: 1),
    ]);
    c.setGeoTool(GeoTool.edit);
    await tester.pump();
    await tester.longPressAt(c.worldToViewport(const Offset(80, 0), c.viewportSize));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Geometry style'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(find.text('Dotted'));
    await tester.pump();
    expect(c.page.geometry[2].style.pattern, GeoPattern.dotted, reason: 'shown on the page at once');
    await tester.tap(find.byTooltip('#B3261E'));
    await tester.pump();
    expect(c.page.geometry[2].style.color, 0xFFB3261E);
    expect(c.page.geometry[0].style.color, const GeoStyle().color, reason: 'only the touched object');
    await tester.tapAt(const Offset(4, 300));
    await tester.pumpAndSettle();
    expect(c.page.geometry[2].style.pattern, GeoPattern.dotted);
    c.undo();
    expect(c.page.geometry[2].style.pattern, GeoPattern.solid);
    expect(c.page.geometry[2].style.color, const GeoStyle().color);
    await finish(tester);
  });

  testWidgets('lines can be named and a circle takes a radius in ruler centimetres', (tester) async {
    await pumpCanvas(tester);
    c.setGeometry(const [
      Construction(GeoKind.point, position: Offset(0, 0), label: 'A'),
      Construction(GeoKind.point, position: Offset(160, 0), label: 'B'),
      Construction(GeoKind.segment, a: 0, b: 1),
    ]);
    c.setGeoTool(GeoTool.edit);
    await tester.pump();
    await tester.longPressAt(c.worldToViewport(const Offset(80, 0), c.viewportSize));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'p');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(c.page.geometry[2].label, 'p');

    // Its length is shown and hidden from the same menu.
    expect(GeoTool.values.map((t) => t.name), isNot(contains('measure')));
    await tester.longPressAt(c.worldToViewport(const Offset(80, 0), c.viewportSize));
    await tester.pumpAndSettle();
    expect(find.text('Show radius'), findsNothing);
    await tester.tap(find.text('Show length'));
    await tester.pumpAndSettle();
    expect(c.page.geometry[2].measure, isTrue);
    await tester.longPressAt(c.worldToViewport(const Offset(80, 0), c.viewportSize));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide length'));
    await tester.pumpAndSettle();
    expect(c.page.geometry[2].measure, isFalse);
    // A point has nothing to measure.
    await tester.longPressAt(c.worldToViewport(Offset.zero, c.viewportSize));
    await tester.pumpAndSettle();
    expect(find.text('Show length'), findsNothing);
    await tester.tapAt(const Offset(4, 300));
    await tester.pumpAndSettle();

    c.setGeoTool(GeoTool.circle);
    await tester.pump();
    await tester.tapAt(c.worldToViewport(Offset.zero, c.viewportSize));
    await tester.pump();
    expect(c.page.geometry, hasLength(3), reason: 'the centre reuses point A');
    await tester.tap(find.text('Radius'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '2,5');
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    final circle = c.page.geometry.last;
    expect(circle.kind, GeoKind.circle);
    expect(circle.a, 0);
    expect(circle.radius, closeTo(2.5 * kWorldUnitsPerCm, 1e-9));
    final reloaded = Construction.fromJson(circle.toJson());
    expect(reloaded.radius, circle.radius);
    expect(resolveGeometry(c.page.geometry).last!.v.distance, closeTo(circle.radius, 1e-9));
    expect(c.geoTool, isNull);
    // The circle survives losing nothing but dies with its centre.
    expect(deleteConstructions(c.page.geometry, {1}).last.kind, GeoKind.circle);
    expect(deleteConstructions(c.page.geometry, {0}).any((n) => n.kind == GeoKind.circle), isFalse);
    await finish(tester);
  });

  testWidgets('advanced tools build in steps, ask for numbers and can be pinned to the bar', (tester) async {
    await pumpCanvas(tester);
    c.setGeometry(const [
      Construction(GeoKind.point, position: Offset(0, 0), label: 'A'),
      Construction(GeoKind.point, position: Offset(120, 0), label: 'B'),
    ]);
    c.setGeoKeepTool(true);
    Offset at(Offset world) => c.worldToViewport(world, c.viewportSize);

    // Not in the bar until picked from "More tools"; pinning keeps it there.
    c.setGeoTool(GeoTool.segment);
    await tester.pump();
    expect(find.byTooltip('Midpoint'), findsNothing);
    expect(find.byTooltip('More tools'), findsNothing, reason: 'the bar has no menu of its own');
    c.setGeoTool(GeoTool.midpoint);
    await tester.pump();
    expect(find.byTooltip('Midpoint'), findsOneWidget, reason: 'the tool in use shows in the bar');
    expect(find.text('Tap or place a point (1/2)'), findsOneWidget);
    await tester.tapAt(at(Offset.zero));
    await tester.pump();
    expect(find.text('Tap or place a point (2/2)'), findsOneWidget);
    await tester.tapAt(at(const Offset(120, 0)));
    await tester.pump();
    expect(c.page.geometry.last.kind, GeoKind.midpoint);
    expect(resolveGeometry(c.page.geometry).last!.p, const Offset(60, 0));
    expect(c.isGeoPinned(GeoTool.midpoint), isFalse);
    c.toggleGeoPinned(GeoTool.midpoint);
    c.setGeoTool(GeoTool.segment);
    await tester.pump();
    expect(find.byTooltip('Midpoint'), findsOneWidget);
    c.toggleGeoPinned(GeoTool.line);
    await tester.pump();
    expect(find.byTooltip('Line'), findsNothing);

    // A segment of a typed length, measured in the ruler's centimetres.
    c.setGeoTool(GeoTool.segmentLength);
    await tester.pump();
    await tester.tapAt(at(Offset.zero));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '4');
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(c.page.geometry.last.kind, GeoKind.segment);
    expect(c.page.geometry.last.measure, isTrue);
    expect(resolveGeometry(c.page.geometry).last!.v.distance, closeTo(4 * kWorldUnitsPerCm, 1e-9));

    // An angle of a typed size: a turned point and the measured angle.
    c.setGeoTool(GeoTool.angleSize);
    await tester.pump();
    await tester.tapAt(at(const Offset(120, 0)));
    await tester.pump();
    await tester.tapAt(at(Offset.zero));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '60');
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(c.page.geometry.last.kind, GeoKind.angle);
    expect(angleDegrees(resolveGeometry(c.page.geometry).last!), closeTo(60, 1e-9));

    // A polygon closes on its first point and is made of plain segments.
    final before = c.page.geometry.length;
    c.setGeoTool(GeoTool.polygonPoints);
    await tester.pump();
    for (final p in const [Offset(200, 100), Offset(300, 100), Offset(250, 180), Offset(200, 100)]) {
      await tester.tapAt(at(p));
      await tester.pump();
    }
    final added = c.page.geometry.sublist(before);
    expect(added.where((n) => n.kind == GeoKind.point), hasLength(3));
    expect(added.where((n) => n.kind == GeoKind.segment), hasLength(3));
    await finish(tester);
  });

  testWidgets('a regular polygon is points and segments that stay regular and move as one', (tester) async {
    await pumpCanvas(tester);
    c.setGeoSides(5);
    c.setGeoTool(GeoTool.polygon);
    await tester.pump();
    await tester.tapAt(const Offset(300, 300));
    await tester.pump();
    await tester.tapAt(const Offset(380, 300));
    await tester.pump();
    final nodes = c.page.geometry;
    expect(nodes.where((n) => n.kind == GeoKind.polygon), isEmpty);
    expect(nodes.where((n) => n.isPoint).map((n) => n.label), ['A', 'B', 'C', 'D', 'E']);
    expect(nodes.where((n) => n.kind == GeoKind.segment), hasLength(5));
    expect(nodes.every((n) => n.locks.length == 1 && n.locks.single == nodes.first.locks.single), isTrue);

    List<double> sides(List<Construction> all) {
      final f = resolveGeometry(all);
      return [for (var i = 0; i < all.length; i++) if (all[i].kind == GeoKind.segment) f[i]!.v.distance];
    }

    void regular(List<Construction> all) {
      final lengths = sides(all);
      for (final l in lengths) {
        expect(l, closeTo(lengths.first, 1e-6));
      }
      final f = resolveGeometry(all);
      final corners = [for (var i = 0; i < all.length; i++) if (all[i].isPoint) f[i]!.p];
      final centre = corners.reduce((a, b) => a + b) / 5;
      for (final p in corners) {
        expect((p - centre).distance, closeTo((corners.first - centre).distance, 1e-6));
      }
    }

    regular(nodes);
    // Stretch the defining side: still regular.
    regular([...nodes]..[1] = nodes[1].edit(position: nodes[1].position + const Offset(60, 45)));

    // A finger on any side moves the whole figure, unchanged in shape.
    final before = sides(nodes).first;
    final f = resolveGeometry(nodes);
    final side = nodes.lastIndexWhere((n) => n.kind == GeoKind.segment);
    final grip = c.worldToViewport(f[side]!.p + f[side]!.v / 2, c.viewportSize);
    c.setTool(ToolType.pen);
    // A pen is in use: fingers move things, they do not write.
    c.onStylusDetected();
    await tester.pump();
    await tester.tapAt(grip);
    await tester.pump();
    await drag(tester, grip, PointerDeviceKind.touch);
    expect(c.page.geometry[0].position.dx, greaterThan(nodes[0].position.dx + 20));
    expect(sides(c.page.geometry).first, closeTo(before, 1e-6));
    regular(c.page.geometry);

    // Its side lengths are shown and hidden together.
    await tester.longPressAt(grip + const Offset(80, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show side lengths'));
    await tester.pumpAndSettle();
    expect(c.page.geometry.where((n) => n.kind == GeoKind.segment).every((n) => n.measure), isTrue);
    await finish(tester);
  });

  testWidgets('two fingers pan and zoom between pen taps without losing the line anchor', (tester) async {
    await pumpCanvas(tester);
    c.setGeoTool(GeoTool.line);
    await tester.pump();
    final pen = await tester.startGesture(const Offset(100,120),kind:PointerDeviceKind.stylus);
    await pen.up();
    await tester.pump();
    expect(c.fingerDrawingEnabled,isFalse);
    final point = c.page.geometry.single.position;
    final zoom = c.scale, origin = c.translate;
    await penAway(tester);
    final a = await tester.startGesture(const Offset(150,180),pointer:10);
    final b = await tester.startGesture(const Offset(250,180),pointer:11);
    await a.moveTo(const Offset(140,200));
    await b.moveTo(const Offset(320,200));
    await a.up();
    await b.up();
    await tester.pump();
    expect(c.scale, greaterThan(zoom));
    expect(c.translate, isNot(origin));
    expect(c.page.geometry.single.position,point);
    final next = await tester.startGesture(const Offset(300,300),kind:PointerDeviceKind.stylus);
    await next.up();
    await tester.pump();
    expect(c.page.geometry.last.kind,GeoKind.line);
    expect(c.page.geometry.last.a,0);
    await finish(tester);
  });

  testWidgets('a finger that may not draw scrolls the page under a construction tool', (tester) async {
    await pumpCanvas(tester);
    c.setFingerDrawing(false);
    c.setGeoTool(GeoTool.point);
    await tester.pump();
    final origin = c.translate;
    await drag(tester, const Offset(200, 200), PointerDeviceKind.touch);
    expect(c.translate, isNot(origin));
    expect(c.page.geometry, isEmpty);
    expect(c.geoTool, GeoTool.point);
    await finish(tester);
  });

  testWidgets('geometry points snap to the same ruler edge as ink', (tester) async {
    await pumpCanvas(tester);
    c.toggleRuler();
    c.setGeoTool(GeoTool.point);
    await tester.pump();
    final ruler = c.rulerGeometry;
    final edge = ruler.fromLocal(Offset(0, -ruler.halfWidth));
    final near = edge + ruler.normal * (6 / c.scale);
    await tester.tapAt(c.worldToViewport(near, c.viewportSize));
    await tester.pump();
    expect((c.page.geometry.single.position - edge).distance, lessThan(1e-7));
    await finish(tester);
  });

  testWidgets('a constructed circle follows a dragged point and shares the page with ink', (tester) async {
    await pumpCanvas(tester);
    c.setGeoTool(GeoTool.circle);
    await tester.pump();
    await tester.tapAt(const Offset(190,180));
    await tester.pump();
    await tester.tapAt(const Offset(250,180));
    await tester.pump();
    expect(c.page.geometry.length,3);
    final original = c.page.geometry[1].position;
    c.setGeoTool(GeoTool.edit);
    await tester.pump();
    await tester.dragFrom(const Offset(250,180),const Offset(60,30));
    await tester.pump();
    expect(c.page.geometry[1].position, isNot(original));
    c.undo();
    expect(c.page.geometry[1].position,original);
    await tester.tap(find.byTooltip('Return to handwriting'));
    await tester.pump();
    await drag(tester,const Offset(180,300),PointerDeviceKind.stylus);
    expect(c.page.strokes,hasLength(1));
    await finish(tester);
  });

  testWidgets('The pencil draws and activates the single pencil mode', (tester) async {
    await pumpCanvas(tester);
    await drag(tester, const Offset(100, 100), PointerDeviceKind.stylus);
    expect(c.page.strokes.length, 1);
    expect(c.fingerDrawingEnabled, isFalse,
        reason: 'tras detectar un lápiz el dedo ya no dibuja');
    await finish(tester);
  });

  testWidgets('The supported palm while writing does not leapt', (tester) async {
    await pumpCanvas(tester);
    c.setFingerDrawing(true); // Enable finger drawing.
    final pen = await tester.startGesture(const Offset(100, 100),
        kind: PointerDeviceKind.stylus, pointer: 1);
    // Palma: He plays and moves while his pencil writes.
    await drag(tester, const Offset(300, 300), PointerDeviceKind.touch, pointer: 2);
    for (var i = 1; i <= 5; i++) {
      await pen.moveTo(Offset(100 + i * 10.0, 100));
    }
    await pen.up();
    await tester.pump();
    expect(c.page.strokes.length, 1, reason: 'solo el trazo del lápiz');
    expect(c.page.strokes.single.points.first.x, lessThan(200));
    await finish(tester);
  });

  testWidgets('after moving a selection with the pencil, the finger keeps working',
      (tester) async {
    await pumpCanvas(tester);
    await drag(tester, const Offset(100, 100), PointerDeviceKind.stylus);
    c.setTool(ToolType.select);
    // Select and move the strap with the pencil.
    await drag(tester, const Offset(120, 100), PointerDeviceKind.stylus, pointer: 3);
    // The period of grace of the pencil passes. The period of grace uses the actual watch: to
    // really wait.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    c.setTool(ToolType.pen);
    c.setFingerDrawing(true);
    await drag(tester, const Offset(100, 300), PointerDeviceKind.touch, pointer: 4);
    expect(c.page.strokes.length, 2,
        reason: 'antes el estado "lápiz apoyado" se quedaba atascado');
    await finish(tester);
  });

  testWidgets('in pencil only mode, a finger moves the page', (tester) async {
    await pumpCanvas(tester);
    c.setFingerDrawing(false);
    final before = c.translate;
    await drag(tester, const Offset(200, 200), PointerDeviceKind.touch, pointer: 5);
    expect(c.page.strokes, isEmpty);
    expect(c.translate, isNot(before));
  });

  Future<void> hoverPen(WidgetTester tester) async {
    final pen = await tester.createGesture(kind: PointerDeviceKind.stylus, pointer: 9);
    await pen.addPointer(location: const Offset(50, 50));
    await pen.moveTo(const Offset(60, 60)); // sin apoyar = hover
    await tester.pump();
  }

  testWidgets('only pencil: with the pencil floating, the finger keeps moving (# 11)',
      (tester) async {
    await pumpCanvas(tester);
    c.setFingerDrawing(false);
    await hoverPen(tester);
    final before = c.translate;
    await drag(tester, const Offset(200, 200), PointerDeviceKind.touch, pointer: 5);
    expect(c.translate, isNot(before));
  });

  testWidgets('strict mode: with the pencil floating, the finger does not move', (tester) async {
    await pumpCanvas(tester);
    c.setFingerDrawing(false);
    c.setStrictPalmRejection(true);
    await hoverPen(tester);
    final before = c.translate;
    await drag(tester, const Offset(200, 200), PointerDeviceKind.touch, pointer: 5);
    expect(c.translate, before);
  });

  testWidgets('finger drawing: The floating pencil keeps blocking the palm', (tester) async {
    await pumpCanvas(tester);
    c.setFingerDrawing(true);
    await hoverPen(tester);
    await drag(tester, const Offset(200, 200), PointerDeviceKind.touch, pointer: 5);
    expect(c.page.strokes, isEmpty);
    await finish(tester);
  });

  testWidgets('rule: a finger scrape and a pencil stick to its edge',
      (tester) async {
    await pumpCanvas(tester);
    c.toggleRuler();
    await tester.pump();
    final center0 = c.rulerCenter;
    // Rig the rule with a finger (touching his body).
    final screen0 = c.worldToViewport(center0, Size.zero);
    await drag(tester, screen0, PointerDeviceKind.touch, pointer: 7);
    expect(c.rulerCenter.dx, greaterThan(center0.dx + 40));
    expect(c.page.strokes, isEmpty, reason: 'mover la regla no dibuja');

    // Bean with pencil starting right above the upper edge.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 450)));
    final g = c.rulerGeometry;
    final edgeStart = c.worldToViewport(
        g.fromLocal(Offset(-50, -g.halfWidth - 6 / c.scale)), Size.zero);
    final pen = await tester.startGesture(edgeStart,
        kind: PointerDeviceKind.stylus, pointer: 8);
    for (var i = 1; i <= 8; i++) {
      await pen.moveTo(edgeStart + Offset(i * 12.0, (i.isEven ? 9 : -7)));
    }
    await pen.up();
    await tester.pump();
    final stroke = c.page.strokes.single;
    final ys = stroke.points.map((p) => g.toLocal(p.offset).dy);
    for (final y in ys) {
      expect(y, closeTo(-g.halfWidth, 1e-6), reason: 'todo el trazo sobre el borde');
    }
    await finish(tester);
  });

  testWidgets('Keep the pencil still at the end straight figure',
      (tester) async {
    await pumpCanvas(tester);
    c.setShapeMode(ShapeMode.hold);
    final pen = await tester.startGesture(const Offset(100, 300),
        kind: PointerDeviceKind.stylus, pointer: 20);
    // A somewhat shivering line.
    for (var i = 1; i <= 30; i++) {
      await pen.moveTo(Offset(100 + i * 10.0, 300 + (i.isEven ? 1 : -1)));
    }
    // I'll be right back before I let go.
    await tester.pump(const Duration(milliseconds: 1000));
    await pen.up();
    await tester.pump();
    expect(c.page.strokes.single.shapeType, 'line');
    await finish(tester);
  });

  testWidgets('A pause in short writing doesn\'t turn it into a figure',
      (tester) async {
    await pumpCanvas(tester);
    c.setShapeMode(ShapeMode.hold);
    final pen = await tester.startGesture(const Offset(100, 300),
        kind: PointerDeviceKind.stylus, pointer: 23);
    // Track ~ 20 px (a letter) with many points.
    for (var i = 1; i <= 20; i++) {
      await pen.moveTo(Offset(100 + i * 1.0, 300));
    }
    await tester.pump(const Duration(milliseconds: 1000));
    await pen.up();
    await tester.pump();
    expect(c.page.strokes.single.shapeType, isNull);
    await finish(tester);
  });

  testWidgets('without maintenance, the figure does NOT become figure',
      (tester) async {
    await pumpCanvas(tester);
    c.setShapeMode(ShapeMode.hold);
    await drag(tester, const Offset(100, 300), PointerDeviceKind.stylus, pointer: 21);
    expect(c.page.strokes.single.shapeType, isNull);
    await finish(tester);
  });

  testWidgets('The laser pointer does not leave traces and its stele fades',
      (tester) async {
    await pumpCanvas(tester);
    c.toggleLaser();
    await drag(tester, const Offset(100, 100), PointerDeviceKind.stylus, pointer: 22);
    expect(c.page.strokes, isEmpty);
    expect(c.laserTrail, isNotEmpty);
    // The stele uses the actual watch (DateTime): really wait.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    await tester.pump(const Duration(milliseconds: 50));
    expect(c.laserTrail, isEmpty);
    c.toggleLaser();
    await finish(tester);
  });

  testWidgets('Instantaneous bread: pines while gesture and goes back to neatness',
      (tester) async {
    await pumpCanvas(tester);
    // Content so that the instant has something to paint (by code: a finger right after the pencil
    // would be ruled out as a palm).
    c.beginStroke(const Offset(10, 10), 0.5, tool: ToolType.pen);
    c.addStrokePoint(const Offset(80, 40), 0.5);
    c.endStroke();
    c.setFingerDrawing(false); // un dedo desplaza
    await tester.pump();
    final before = c.translate;
    final painter = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is CanvasPainter);
    CanvasPainter current() =>
        tester.widget<CustomPaint>(painter.first).painter! as CanvasPainter;

    final finger = await tester.startGesture(const Offset(400, 400),
        kind: PointerDeviceKind.touch, pointer: 5);
    for (var i = 1; i <= 6; i++) {
      await finger.moveTo(Offset(400 - i * 20.0, 400 - i * 10.0));
      await tester.pump();
    }
    expect(current().viewGesture, isTrue);
    expect(current().snapshot!.image, isNotNull,
        reason: 'durante el gesto se dibuja la instantánea');
    expect(tester.takeException(), isNull);

    await finger.up();
    await tester.pump();
    expect(c.translate, isNot(before));
    expect(current().viewGesture, isFalse);
    expect(current().snapshot!.image, isNull,
        reason: 'al soltar se libera y se repinta en vivo');
    await finish(tester);
  });

  group('CanvasPainter.uncoveredStrips', () {
    const view = Rect.fromLTWH(0, 0, 100, 100);

    test('full cover → nothing to paint live', () {
      expect(CanvasPainter.uncoveredStrips(view, view.inflate(10)), isEmpty);
    });

    test('moved → fringes that add up to the area with an unfilled area', () {
      final strips = CanvasPainter.uncoveredStrips(
          view, const Rect.fromLTWH(20, -10, 100, 100));
      final area = strips.fold<double>(0, (a, r) => a + r.width * r.height);
      expect(area, 100 * 100 - 80 * 90);
      for (final r in strips) {
        expect(r.overlaps(const Rect.fromLTWH(20, 0, 80, 90)), isFalse);
      }
    });

    test('without intersecting → all view', () {
      expect(CanvasPainter.uncoveredStrips(
          view, const Rect.fromLTWH(500, 500, 10, 10)), [view]);
    });
  });

  group('escritorio', () {
    testWidgets('The wheel moves and Ctrl + wheel zoom under the cursor', (tester) async {
      await pumpCanvas(tester);
      final t0 = c.translate;
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(mouse.hover(const Offset(300, 300)));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 100)));
      await tester.pump();
      expect(c.translate.dy, lessThan(t0.dy), reason: 'rueda abajo = el contenido sube');

      final s0 = c.scale;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -150)));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(c.scale, greaterThan(s0));
      await finish(tester);
    });

    testWidgets('right click of the mouse removes', (tester) async {
      await pumpCanvas(tester);
      c.setEraserMode(EraserMode.stroke);
      await drag(tester, const Offset(100, 100), PointerDeviceKind.stylus);
      expect(c.page.strokes.length, 1);
      final g = await tester.startGesture(const Offset(100, 100),
          kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton, pointer: 5);
      for (var i = 1; i <= 10; i++) {
        await g.moveTo(Offset(100 + i * 8.0, 100));
      }
      await g.up();
      await tester.pump();
      expect(c.page.strokes, isEmpty);
      await finish(tester);
    });

    testWidgets('Central button dragged undrawn shift', (tester) async {
      await pumpCanvas(tester);
      final t0 = c.translate;
      final g = await tester.startGesture(const Offset(200, 200),
          kind: PointerDeviceKind.mouse, buttons: kMiddleMouseButton);
      await g.moveBy(const Offset(40, 30));
      await g.up();
      await tester.pump();
      expect(c.page.strokes, isEmpty);
      expect(c.translate - t0, const Offset(40, 30));
      await finish(tester);
    });

    testWidgets('Ctrl+A selecciona todo y Ctrl+X lo corta (deshacible)', (tester) async {
      await pumpCanvas(tester);
      await drag(tester, const Offset(100, 100), PointerDeviceKind.stylus);
      await drag(tester, const Offset(100, 200), PointerDeviceKind.stylus, pointer: 2);
      expect(c.page.strokes.length, 2);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      expect(c.selectionCount, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(c.page.strokes.length, 2, reason: 'cortar y deshacer restaura');
      await finish(tester);
    });
  });

  testWidgets('a hovering pencil arms palm rejection without drawing a cursor', (tester) async {
    await pumpCanvas(tester);
    final pen = await tester.createGesture(kind: PointerDeviceKind.stylus, pointer: 9);
    await pen.addPointer(location: const Offset(50, 50));
    await pen.moveTo(const Offset(80, 80));
    await tester.pump();
    // The hovering pencil keeps a resting palm from drawing.
    await drag(tester, const Offset(200, 200), PointerDeviceKind.touch, pointer: 3);
    expect(c.page.strokes, isEmpty);
    await pen.down(const Offset(80, 80));
    await pen.up();
    await finish(tester);
  });

  test('pressure curve: linear does not change; soft up and low and low and saved by tool', () {
    expect(c.curvePressure(0.5), 0.5);
    c.setPressureCurve(1);
    expect(c.curvePressure(0.25), closeTo(0.5, 1e-9));
    c.setPressureCurve(-1);
    expect(c.curvePressure(0.5), closeTo(0.25, 1e-9));
    c.setTool(ToolType.pencil);
    expect(c.pressureCurve, 0);
    c.setTool(ToolType.pen);
    expect(c.pressureCurve, -1);
    c.resetStrokeSettings();
    expect(c.pressureCurve, 0);
  });

  testWidgets('tape: straight drawn, one finger touch and another cover', (tester) async {
    await pumpCanvas(tester);
    c.setFingerDrawing(true);
    c.setTool(ToolType.tape);
    await drag(tester, const Offset(100, 100), PointerDeviceKind.touch);
    expect(c.page.strokes.single.tool, ToolType.tape);
    expect(c.page.strokes.single.points.length, greaterThan(2), reason: 'recta remuestreada');
    c.setFingerDrawing(false);
    c.setTool(ToolType.pen);
    Future<void> tap() async {
      await tester.tapAt(const Offset(140, 100));
      await tester.pump();
    }
    await tap();
    expect(StrokeEngine.isTapeOpen(c.page.strokes.single), isTrue);
    await tap();
    expect(StrokeEngine.isTapeOpen(c.page.strokes.single), isFalse);
    c.undo();
    expect(StrokeEngine.isTapeOpen(c.page.strokes.single), isTrue);
    c.undo();
    c.undo();
    expect(c.page.strokes, isEmpty);
    await finish(tester);
  });

  test('Index: page title and default names', () {
    expect(c.page.hasCustomName, isFalse);
    c.renamePage(0, '  Tema 1: derivadas ');
    expect(c.page.name, 'Tema 1: derivadas');
    expect(c.page.hasCustomName, isTrue);
    c.renamePage(0, '   ');
    expect(c.page.name, 'Tema 1: derivadas', reason: 'vacío no borra el título');
    c.addPage();
    expect(c.page.hasCustomName, isFalse);
  });

  testWidgets('link: selection leads to another page with a finger touch and keeps', (tester) async {
    await pumpCanvas(tester);
    c.setFingerDrawing(true);
    await drag(tester, const Offset(100, 100), PointerDeviceKind.touch);
    c.addPage();
    c.goToPage(0);
    c.selectAll();
    c.linkSelectionTo(1);
    expect(c.page.links, hasLength(1));
    expect(Page.fromJson(c.page.toJson()).links.single.toPageId, c.pages[1].id);
    c.setFingerDrawing(false);
    await tester.tapAt(const Offset(140, 100));
    await tester.pump();
    expect(c.pageIndex, 1);
    c.goToPage(0);
    c.selectAll();
    c.linkSelectionTo(null);
    expect(c.page.links, isEmpty);
    await finish(tester);
  });

  testWidgets('card: question + answer in two selections, review and save', (tester) async {
    await pumpCanvas(tester);
    c.setFingerDrawing(true);
    await drag(tester, const Offset(100, 100), PointerDeviceKind.touch);
    c.selectAll();
    expect(c.flashcardFromSelection(), isFalse, reason: 'primero queda pendiente la pregunta');
    expect(c.hasPendingFlashcard, isTrue);
    c.selectAll();
    expect(c.flashcardFromSelection(), isTrue);
    final card = c.note.flashcards.single;
    expect(card.back, isNotNull);
    expect(c.dueFlashcards(DateTime.now()), 1);
    c.reviewFlashcard(card.id, ReviewGrade.good);
    expect(c.dueFlashcards(DateTime.now()), 0);
    expect(Note.fromJson(c.note.toJson()).flashcards.single.intervalDays, 1);
    c.selectAll();
    c.flashcardFromSelection();
    c.finishFlashcardWithoutBack();
    expect(c.note.flashcards.last.back, isNull);
    await finish(tester);
  });

  test('paddles: opening another note does not change its date and mark as modified', () {
    final other = Note.newBlank(title: 'Otra');
    final stamp = DateTime(2020, 1, 1);
    other.updatedAt = stamp;
    final before = c.contentVersion;
    c.openNote(other);
    expect(c.note, same(other));
    expect(other.updatedAt, stamp);
    expect(c.contentVersion, greaterThan(before), reason: 'repinta');
    expect(c.pageIndex, 0);
  });
}
