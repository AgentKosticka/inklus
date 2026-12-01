// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/l10n/app_localizations.dart';
import 'package:inklus/logic/canvas_controller.dart';
import 'package:inklus/logic/function_plot.dart';
import 'package:inklus/models/construction.dart';
import 'package:inklus/models/function_graph.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/services/image_service.dart';
import 'package:inklus/services/storage_service.dart';
import 'package:inklus/ui/canvas/drawing_canvas.dart';
import 'package:inklus/ui/canvas/graph_painter.dart';
import 'package:inklus/ui/editor/function_graph_dialogs.dart';
import 'package:inklus/ui/editor/math_field.dart';
import 'package:inklus/ui/editor/step_check_dialog.dart';
import 'package:inklus/logic/ink_memory.dart';
import 'package:inklus/logic/math_ink.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

/// The rules every pointer follows on the page, whatever tool is in hand, and what they do to
/// graphs.
void main() {
  late Directory tmp;
  late CanvasController c;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('inklus_gesture_');
    c = CanvasController(StorageService(baseDir: tmp))
      ..setHapticEnabled(false)
      ..setShapeDetection(false);
  });

  tearDown(() {
    c.dispose();
    tmp.deleteSync(recursive: true);
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: DrawingCanvas(controller: c, imageService: ImageService())),
    ));
    await tester.pump();
    // A pen is in use: fingers move things, they do not write.
    c.onStylusDetected();
    await tester.pump();
  }

  Offset screen(Offset world) => c.worldToViewport(world, c.viewportSize);
  GraphSpec spec([int index = 0]) => c.page.geometry[index].graph!;

  Future<void> hold(WidgetTester tester, Offset at, PointerDeviceKind kind) async {
    final g = await tester.startGesture(at, kind: kind);
    await tester.pump(const Duration(milliseconds: 700));
    await g.up();
    await tester.pumpAndSettle();
  }

  testWidgets('two fingers inside a graph move and zoom what it shows, not the page', (tester) async {
    await pump(tester);
    c.addGraph(const Rect.fromLTWH(100, 100, 400, 320), functions: const [GraphFunction('x^2')]);
    await tester.pump();
    final view = (c.scale, c.translate);
    final before = spec();
    final box = c.page.geometry.single.position & before.size;

    // Side by side and apart: the horizontal axis alone shows less.
    final left = await tester.startGesture(screen(box.center + const Offset(-40, 0)), pointer: 1);
    final right = await tester.startGesture(screen(box.center + const Offset(40, 0)), pointer: 2);
    await right.moveBy(const Offset(20, 0));
    await right.moveBy(const Offset(20, 0));
    await left.moveBy(const Offset(-20, 0));
    await left.moveBy(const Offset(-20, 0));
    await tester.pump();
    expect(graphDraft, isTrue, reason: 'sampled coarsely while it changes on every frame');
    await left.up();
    await right.up();
    await tester.pump();
    expect(graphDraft, isFalse);
    expect((c.scale, c.translate), view, reason: 'the page stayed');
    expect(spec().xMax - spec().xMin, lessThan((before.xMax - before.xMin) * 0.7));
    expect(spec().yMax - spec().yMin, closeTo(before.yMax - before.yMin, 1e-9));
    expect(c.page.geometry.single.position, box.topLeft, reason: 'the box stayed');
    expect(plotGraph(spec()).draft, isFalse, reason: 'worked out in full once the fingers lift');

    // Both moving the same way: the view follows.
    final zoomed = spec();
    final one = await tester.startGesture(screen(box.center + const Offset(-30, 30)), pointer: 3);
    final two = await tester.startGesture(screen(box.center + const Offset(30, -30)), pointer: 4);
    for (var k = 0; k < 4; k++) {
      await one.moveBy(const Offset(0, 15));
      await two.moveBy(const Offset(0, 15));
    }
    await one.up();
    await two.up();
    await tester.pump();
    expect(spec().yMin, greaterThan(zoomed.yMin), reason: 'dragged down: higher values come into view');
    expect(spec().yMax - spec().yMin, closeTo(zoomed.yMax - zoomed.yMin, 1e-6));

    // Each gesture is one step back.
    c.undo();
    expect(spec().yMin, zoomed.yMin);
    c.undo();
    expect(spec().xMin, before.xMin);
    await tester.runAsync(c.flush);
  });

  testWidgets('two fingers beside a graph still move the page', (tester) async {
    await pump(tester);
    c.addGraph(const Rect.fromLTWH(300, 100, 200, 160));
    await tester.pump();
    final before = spec();
    final scale = c.scale;
    final one = await tester.startGesture(const Offset(60, 500), pointer: 1);
    final two = await tester.startGesture(const Offset(160, 500), pointer: 2);
    await two.moveBy(const Offset(40, 0));
    await two.moveBy(const Offset(40, 0));
    await one.up();
    await two.up();
    await tester.pump();
    expect(c.scale, greaterThan(scale));
    expect(identical(spec(), before), isTrue);
    await tester.runAsync(c.flush);
  });

  testWidgets('two fingers scroll without zooming; a real pinch zooms and settles on 100%', (tester) async {
    await pump(tester);
    expect(c.scale, 1);
    // Scrolling: the fingers travel together, and as fingers do, drift apart a little.
    var one = await tester.startGesture(const Offset(300, 300), pointer: 1);
    var two = await tester.startGesture(const Offset(500, 300), pointer: 2);
    for (var k = 1; k <= 10; k++) {
      await one.moveBy(const Offset(0, 20));
      await two.moveBy(const Offset(1, 20));
    }
    await one.up();
    await two.up();
    await tester.pump();
    expect(c.scale, 1, reason: 'a spread of 5% is not a zoom');
    expect(c.translate.dy, closeTo(200, 1), reason: 'the page went with the fingers');

    // A pinch: past the slack the page zooms with the fingers, from where it was.
    one = await tester.startGesture(const Offset(300, 300), pointer: 3);
    two = await tester.startGesture(const Offset(500, 300), pointer: 4);
    for (var k = 1; k <= 10; k++) {
      await two.moveBy(const Offset(10, 0));
    }
    await tester.pump();
    expect(c.scale, greaterThan(1.3));
    // Back to a little over 100%, and let go: it settles on 100%.
    await two.moveTo(const Offset(521, 300));
    await two.moveTo(const Offset(522, 300));
    await tester.pump();
    expect(c.scale, isNot(1));
    expect((c.scale - 1).abs(), lessThan(0.06));
    await one.up();
    await two.up();
    await tester.pump();
    expect(c.scale, 1);
    await tester.runAsync(c.flush);
  });

  testWidgets('with the zoom locked two fingers only move the page', (tester) async {
    await pump(tester);
    c.setZoomLocked(true);
    final one = await tester.startGesture(const Offset(300, 300), pointer: 1);
    final two = await tester.startGesture(const Offset(500, 300), pointer: 2);
    for (var k = 1; k <= 10; k++) {
      await one.moveBy(const Offset(-5, 10));
      await two.moveBy(const Offset(15, 10));
    }
    await one.up();
    await two.up();
    await tester.pump();
    expect(c.scale, 1);
    expect(c.translate.dy, closeTo(100, 1));
    c.zoomAt(2, const Offset(400, 300), c.viewportSize);
    expect(c.scale, 1, reason: 'nor do the buttons or the wheel');
    c.setZoomLocked(false);
    c.zoomAt(2, const Offset(400, 300), c.viewportSize);
    expect(c.scale, 2);
    await tester.runAsync(c.flush);
  });

  testWidgets('a three-finger tap redoes what a two-finger tap undid, when the gesture is on', (tester) async {
    await pump(tester);
    c.setGeometry(const [Construction(GeoKind.point, position: Offset(400, 300), label: 'A')]);
    Future<void> tap(int fingers) async {
      final down = [
        for (var k = 0; k < fingers; k++)
          await tester.startGesture(Offset(200.0 + 90 * k, 500), pointer: 20 + k),
      ];
      for (final g in down) {
        await g.up();
      }
      await tester.pump();
    }

    // Off unless asked for: a hand on the page must not take work away.
    await tap(2);
    expect(c.page.geometry, hasLength(1));
    c.setTwoFingerUndo(true);
    await tap(2);
    expect(c.page.geometry, isEmpty);
    await tap(3);
    expect(c.page.geometry, hasLength(1));
    await tap(4);
    expect(c.page.geometry, hasLength(1), reason: 'a whole hand is not a gesture');
    await tester.runAsync(c.flush);
  });

  testWidgets('what a resting hand dragged is put back when the pen lands', (tester) async {
    await pump(tester);
    c.setGeometry(const [Construction(GeoKind.point, position: Offset(400, 300), label: 'A')]);
    c.selectGeometryAt(const Offset(400, 300));
    await tester.pump();
    final hand = await tester.startGesture(const Offset(400, 300), pointer: 1);
    await hand.moveBy(const Offset(0, 20));
    await hand.moveBy(const Offset(0, 20));
    await tester.pump();
    expect(c.page.geometry.single.position, isNot(const Offset(400, 300)));
    // The pen comes down to write somewhere else.
    final pen = await tester.startGesture(const Offset(150, 520), kind: PointerDeviceKind.stylus, pointer: 2);
    await tester.pump();
    expect(c.page.geometry.single.position, const Offset(400, 300));
    await hand.moveBy(const Offset(0, 30));
    await hand.up();
    await pen.moveBy(const Offset(30, 0));
    await pen.up();
    await tester.pump();
    expect(c.page.geometry.single.position, const Offset(400, 300), reason: 'and that hand moves nothing more');
    c.undo();
    c.undo();
    expect(c.page.geometry, isEmpty, reason: 'the stroke, then the point: the drag left no step');
    await tester.runAsync(c.flush);
  });

  testWidgets('two fingers turn a selection without resizing it, and resize it without turning it', (tester) async {
    await pump(tester);
    c.setGeometry(const [
      Construction(GeoKind.point, position: Offset(300, 300), label: 'A'),
      Construction(GeoKind.point, position: Offset(500, 300), label: 'B'),
      Construction(GeoKind.segment, a: 0, b: 1),
    ]);
    c.selectAll();
    await tester.pump();
    Offset ab() => c.page.geometry[1].position - c.page.geometry[0].position;

    // A twist: the fingers go round their middle and keep their distance.
    const middle = Offset(400, 300);
    Offset at(double degrees, double radius) =>
        middle + Offset.fromDirection(degrees * math.pi / 180, radius);
    var one = await tester.startGesture(at(180, 60), pointer: 1);
    var two = await tester.startGesture(at(0, 60), pointer: 2);
    for (var d = 2; d <= 40; d += 2) {
      await one.moveTo(at(180.0 + d, 60));
      await two.moveTo(at(d.toDouble(), 60));
    }
    await tester.pump();
    expect(ab().distance, closeTo(200, 0.5), reason: 'turned, not resized');
    // The first ten degrees are slack; the turn begins from there.
    expect(ab().direction * 180 / math.pi, closeTo(30, 1.5));
    expect(c.turnReadout, isNotNull);
    await one.up();
    await two.up();
    await tester.pump();
    c.undo();
    expect(ab(), const Offset(200, 0));

    // A spread: straight apart.
    one = await tester.startGesture(at(180, 60), pointer: 3);
    two = await tester.startGesture(at(0, 60), pointer: 4);
    for (var r = 62; r <= 90; r += 2) {
      await one.moveTo(at(180, r.toDouble()));
      await two.moveTo(at(0, r.toDouble()));
    }
    await one.up();
    await two.up();
    await tester.pump();
    expect(ab().distance, greaterThan(250));
    expect(ab().dy.abs(), lessThan(1e-6), reason: 'resized, not turned');
    await tester.runAsync(c.flush);
  });

  testWidgets('a flick lets the page run on and come to rest; a touch stops it', (tester) async {
    await pump(tester);
    final start = c.translate;
    c.onFling!(const Offset(0, -3000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final moving = c.translate.dy;
    expect(moving, lessThan(start.dy - 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.translate.dy, lessThan(moving), reason: 'still running');
    // A finger on the page: it stops where it is.
    final finger = await tester.startGesture(const Offset(400, 300));
    final stopped = c.translate.dy;
    await tester.pump(const Duration(milliseconds: 200));
    expect(c.translate.dy, stopped);
    await finger.up();
    // Left alone it comes to rest by itself.
    c.onFling!(const Offset(0, -3000));
    await tester.pumpAndSettle();
    final rest = c.translate.dy;
    await tester.pump(const Duration(seconds: 1));
    expect(c.translate.dy, rest);
    // A slow lift is not a flick.
    c.onFling!(const Offset(0, -100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.translate.dy, rest);
    await tester.runAsync(c.flush);
  });

  testWidgets('a selection carried to the edge of the screen scrolls the page under it', (tester) async {
    await pump(tester);
    c.setGeometry(const [Construction(GeoKind.point, position: Offset(400, 300), label: 'A')]);
    c.setTool(ToolType.select);
    await tester.pump();
    final pen = await tester.startGesture(const Offset(400, 300), kind: PointerDeviceKind.stylus);
    await pen.moveTo(const Offset(600, 300));
    await pen.moveTo(const Offset(790, 300));
    await tester.pump();
    final view = c.translate.dx;
    expect(c.page.geometry.single.position.dx, closeTo(790, 1));
    // Held there, the page keeps scrolling and the point goes with the pen.
    await tester.pump(const Duration(milliseconds: 320));
    expect(c.translate.dx, lessThan(view - 100));
    expect(c.page.geometry.single.position.dx, greaterThan(890));
    expect(screen(c.page.geometry.single.position).dx, closeTo(790, 1));
    // Away from the edge it stops.
    await pen.moveTo(const Offset(500, 300));
    final rest = c.translate.dx;
    await tester.pump(const Duration(milliseconds: 200));
    expect(c.translate.dx, rest);
    await pen.up();
    await tester.pump();
    c.undo();
    expect(c.page.geometry.single.position, const Offset(400, 300), reason: 'one step');
    await tester.runAsync(c.flush);
  });

  testWidgets('a tap on an object that is already selected opens its menu', (tester) async {
    await pump(tester);
    c.setGeometry(const [Construction(GeoKind.point, position: Offset(400, 300), label: 'A')]);
    c.addGraph(const Rect.fromLTWH(450, 100, 300, 240), functions: const [GraphFunction('x')]);
    await tester.pump();
    // While writing, with a finger: the first tap selects, the second opens the menu.
    await tester.tapAt(const Offset(400, 300));
    await tester.pump();
    expect(c.selectedGeometryIndices, {0});
    expect(find.text('Rename'), findsNothing);
    await tester.tapAt(const Offset(400, 300));
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsOneWidget);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(c.page.geometry[0].position, const Offset(400, 300), reason: 'nothing moved');

    // The same for a graph, with its own menu.
    await tester.tapAt(const Offset(600, 300));
    await tester.pump();
    expect(c.selectedGraphs, [1]);
    await tester.tapAt(const Offset(600, 300));
    await tester.pumpAndSettle();
    expect(find.text('Edit graph'), findsOneWidget);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    // With the selection tool and the pen.
    c.setTool(ToolType.select);
    c.clearLassoSelection();
    await tester.pump();
    var pen = await tester.startGesture(const Offset(400, 300), kind: PointerDeviceKind.stylus);
    await pen.up();
    await tester.pumpAndSettle();
    expect(c.selectedGeometryIndices, {0});
    expect(find.text('Rename'), findsNothing);
    pen = await tester.startGesture(const Offset(400, 300), kind: PointerDeviceKind.stylus);
    await pen.up();
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsOneWidget);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    // A drag of what is selected still just moves it.
    pen = await tester.startGesture(const Offset(400, 300), kind: PointerDeviceKind.stylus);
    await pen.moveBy(const Offset(30, 0));
    await pen.moveBy(const Offset(30, 0));
    await pen.up();
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsNothing);
    expect(c.page.geometry[0].position, const Offset(460, 300));
    await tester.runAsync(c.flush);
  });

  testWidgets('holding an empty place offers paste, with a finger and with the pen', (tester) async {
    await pump(tester);
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.stylus]) {
      await hold(tester, const Offset(300, 420), kind);
      expect(find.text('Paste'), findsOneWidget, reason: '$kind');
      expect(find.text('Select all'), findsOneWidget);
      expect(c.page.strokes, isEmpty, reason: 'the pen left no dot while it waited');
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 450)));
    }
    // A pen that moves is writing, however slowly.
    final pen = await tester.startGesture(const Offset(300, 420), kind: PointerDeviceKind.stylus);
    await pen.moveBy(const Offset(20, 0));
    await tester.pump(const Duration(milliseconds: 700));
    await pen.moveBy(const Offset(20, 0));
    await pen.up();
    await tester.pumpAndSettle();
    expect(find.text('Paste'), findsNothing);
    expect(c.page.strokes, hasLength(1));

    // What was copied is pasted from there.
    c.selectAll();
    c.copySelectedStrokes();
    c.clearLassoSelection();
    c.setTool(ToolType.pen);
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 450)));
    await hold(tester, const Offset(500, 200), PointerDeviceKind.touch);
    await tester.tap(find.text('Paste'));
    await tester.pumpAndSettle();
    expect(c.page.strokes, hasLength(2));
    // Centred where the finger was held.
    final pasted = c.page.strokes.last.points;
    final middle = (pasted.first.x + pasted.last.x) / 2;
    expect(middle, closeTo(500, 2));
    expect(pasted.first.y, closeTo(200, 2));
    await tester.runAsync(c.flush);
  });

  testWidgets('a turned selection shows its degrees and snaps to every 45°', (tester) async {
    await pump(tester);
    c.setGeometry(const [
      Construction(GeoKind.point, position: Offset(300, 300), label: 'A'),
      Construction(GeoKind.point, position: Offset(420, 300), label: 'B'),
      Construction(GeoKind.segment, a: 0, b: 1),
    ]);
    c.setTool(ToolType.select);
    await tester.pump();
    c.selectAll();
    await tester.pump();
    final pivot = c.selectionBoundsAll.center;
    final handle = c.selectionHandles.rotate;
    final radius = (handle - pivot).distance;
    Offset at(double degrees) =>
        screen(pivot + Offset.fromDirection((handle - pivot).direction + degrees * math.pi / 180, radius));

    final finger = await tester.startGesture(screen(handle), kind: PointerDeviceKind.stylus);
    await finger.moveTo(at(10));
    await finger.moveTo(at(20.3));
    await tester.pump();
    expect(c.turnReadout, closeTo(20.3, 0.05));
    Offset b() => c.page.geometry[1].position - c.page.geometry[0].position;
    expect(b().direction * 180 / math.pi, closeTo(20.3, 0.05));
    // Close to an eighth of a turn it is held there, and says so.
    await finger.moveTo(at(43));
    await tester.pump();
    expect(c.turnReadout, 45);
    expect(b().direction * 180 / math.pi, closeTo(45, 1e-6));
    await finger.moveTo(at(88));
    await finger.moveTo(at(92));
    await tester.pump();
    expect(c.turnReadout, 90);
    await finger.moveTo(at(1.5));
    await tester.pump();
    expect(c.turnReadout, 0);
    expect(b().dy.abs(), lessThan(1e-6), reason: 'back where it was');
    await finger.up();
    await tester.pump();
    expect(c.turnReadout, isNull);
    expect(CanvasController.turnDegrees(-0.2), -11.5);
    await tester.runAsync(c.flush);
  });

  testWidgets('one cursor serves geometry and graphs: tap selects, a marked point shows its coordinates, a slider slides', (tester) async {
    await pump(tester);
    c.addGraph(const Rect.fromLTWH(100, 100, 400, 320), functions: const [GraphFunction('a x^2 - 1')]);
    c.setGeometry([
      ...c.page.geometry,
      const Construction(GeoKind.point, position: Offset(650, 300), label: 'A'),
    ]);
    // The same tool from either bar.
    c.setGraphTool(GraphTool.edit);
    expect(c.geoTool, GeoTool.edit);
    expect(c.cursorActive, isTrue);
    expect(c.graphBarOpen, isTrue);
    expect(c.geoBarOpen, isFalse);
    c.setGeoTool(GeoTool.edit);
    expect(c.cursorActive, isTrue);
    expect(c.geoBarOpen, isTrue);
    expect(c.graphBarOpen, isFalse);
    await tester.pump();

    final origin = c.page.geometry.first.position;
    await tester.tapAt(screen(origin + const Offset(120, 40)));
    await tester.pump();
    expect(c.selectedGraphs, [0], reason: 'a tap selects the graph');
    await tester.tapAt(screen(const Offset(650, 300)));
    await tester.pump();
    expect(c.selectedGeometryIndices, {1}, reason: 'and the same tap a point');
    expect(c.selectedGraphs, isEmpty);
    await tester.tapAt(screen(const Offset(700, 520)));
    await tester.pump();
    expect(c.hasLassoSelection, isFalse, reason: 'a tap on nothing lets go');

    // The zero at x = 1.
    final zero = origin + graphToBox(spec(), 1, 0);
    await tester.tapAt(screen(zero));
    await tester.pump();
    expect(spec().pins, hasLength(1));
    expect(spec().pins.single.dx, closeTo(1, 1e-6));
    await tester.tapAt(screen(zero));
    await tester.pump();
    expect(spec().pins, isEmpty);

    final slider = graphSliders(spec()).single;
    final knob = origin + Offset(slider.track.left + slider.track.width * 0.6, slider.track.center.dy);
    final finger = await tester.startGesture(screen(knob));
    await finger.moveBy(const Offset(10, 0));
    await finger.moveTo(screen(origin + Offset(slider.track.right, slider.track.center.dy)));
    await tester.pump();
    expect(spec().params['a']!.value, 5);
    expect(c.page.geometry.first.position, origin, reason: 'the slider moved, not the graph');
    await finger.up();
    await tester.pump();
    c.undo();
    expect(spec().params['a'], isNull, reason: 'one step back');
    await tester.runAsync(c.flush);
  });

  testWidgets('the pen drags a slider instead of writing on it', (tester) async {
    await pump(tester);
    c.addGraph(const Rect.fromLTWH(100, 100, 400, 320), functions: const [GraphFunction('a x')]);
    await tester.pump();
    final origin = c.page.geometry.first.position;
    final slider = graphSliders(spec()).single;
    final from = origin + Offset(slider.track.left + slider.track.width * 0.6, slider.track.center.dy);
    final pen = await tester.startGesture(screen(from), kind: PointerDeviceKind.stylus);
    await pen.moveBy(const Offset(12, 0));
    await pen.moveTo(screen(origin + Offset(slider.track.right, slider.track.center.dy)));
    await pen.up();
    await tester.pump();
    expect(spec().params['a']!.value, 5);
    expect(c.page.strokes, isEmpty);
    // Anywhere else in the graph the pen writes, as before.
    final write = await tester.startGesture(screen(origin + const Offset(200, 60)), kind: PointerDeviceKind.stylus);
    await write.moveBy(const Offset(30, 10));
    await write.moveBy(const Offset(30, 10));
    await write.up();
    await tester.pump();
    expect(c.page.strokes, hasLength(1));
    await tester.runAsync(c.flush);
  });

  testWidgets('a formula is shown as mathematics while it is typed, with a cursor that can be stepped', (tester) async {
    final field = TextEditingController();
    addTearDown(field.dispose);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Center(child: SizedBox(width: 360, child: MathField(controller: field, autofocus: true)))),
    ));
    await tester.pump();
    for (final text in ['s', 'sq', 'sqrt', 'sqrt(', 'sqrt(x', 'sqrt(x)/', 'sqrt(x)/2', 'sqrt(x)/2^', '2+*', '']) {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: text);
    }
    await tester.enterText(find.byType(TextField), '12+x');
    await tester.pump();
    expect(field.selection.extentOffset, 4);
    await tester.tap(find.byTooltip('Cursor left'));
    await tester.tap(find.byTooltip('Cursor left'));
    await tester.pump();
    expect(field.selection.extentOffset, 2);
    await tester.tap(find.byTooltip('Cursor right'));
    await tester.pump();
    expect(field.selection.extentOffset, 3);
    // What is typed next goes in where the cursor stands.
    tester.testTextInput.enterText('12+3x');
    await tester.pump();
    expect(field.text, '12+3x');
    // A tap in the formula puts the cursor there.
    final box = tester.getRect(find.byType(MathField));
    await tester.tapAt(box.centerLeft + const Offset(15, 0));
    await tester.pump();
    expect(field.selection.extentOffset, 0);
  });

  testWidgets('a graph is edited in one dialog, and cancelling leaves no trace', (tester) async {
    await pump(tester);
    c.addGraph(const Rect.fromLTWH(100, 100, 400, 320), functions: const [GraphFunction('x')]);
    await tester.pump();
    final before = c.page.geometry;
    final context = tester.element(find.byType(DrawingCanvas));
    final done = editGraph(context: context, canvas: c, index: 0);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'y <= a sin(x)');
    await tester.pump();
    expect(spec().functions.single.expression, 'y <= a sin(x)', reason: 'the page follows');
    expect(spec().params.keys, ['a']);
    expect(find.text('Parameters'), findsOneWidget);
    await tester.tap(find.text('Axes and style'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Axis names'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Axis names'));
    await tester.pump();
    expect(spec().axisNames, isTrue);
    await tester.ensureVisible(find.text('Fit curves'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fit curves'));
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await done;
    expect(identical(c.page.geometry, before), isTrue);

    // Plane or space is chosen where the letters are put on the axes.
    final again = editGraph(context: context, canvas: c, index: 0);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('3D'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3D'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await again;
    expect(spec().threeD, isTrue);
    c.undo();
    expect(identical(c.page.geometry, before), isTrue, reason: 'one step');
    await tester.runAsync(c.flush);
  });

  testWidgets('a written derivation is shown line by line with what is wrong where', (tester) async {
    // Three lines of handwriting; what each says is given by the stand-in for the recogniser.
    Stroke written(String id, double y) => Stroke(
      id: id,
      points: [StrokePoint(0, y + 20, 0.5), StrokePoint(10, y, 0.5), StrokePoint(20, y + 20, 0.5), StrokePoint(0, y + 10, 0.5)],
      tool: ToolType.pen,
      colorValue: 0xFF000000,
      size: 2,
    );
    const says = {'a': '2x+3=11', 'b': '2x=9', 'c': 'x=4.5'};
    final lines = await readMathLines(
      [written('a', 0), written('b', 80), written('c', 160)],
      (run) async => [says[run.single.id]!],
    );
    expect(lines, hasLength(3));
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showStepCheck(context: context, lines: lines),
            child: const Text('check'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('check'));
    await tester.pumpAndSettle();
    expect(find.text('Starting point'), findsOneWidget);
    expect(find.text('Loses a solution of the line above (x = 4)'), findsOneWidget);
    expect(find.text('Follows from the line above'), findsOneWidget);
    // The slip is put right in the dialog: the check follows.
    await tester.enterText(find.byType(TextField).at(1), '2x=8');
    await tester.pump();
    expect(find.textContaining('Loses a solution'), findsOneWidget, reason: 'now the last line is the odd one');
    await tester.enterText(find.byType(TextField).at(2), 'x=4');
    await tester.pump();
    expect(find.text('Follows from the line above'), findsNWidgets(2));
    expect(find.textContaining('Loses'), findsNothing);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    InkMemory.forget();
  });

  test('of two points in the same place, the one that can be moved is taken', () {
    const nodes = [
      Construction(GeoKind.point, position: Offset(0, 0), label: 'A'),
      Construction(GeoKind.point, position: Offset(100, 0), label: 'B'),
      Construction(GeoKind.segment, a: 0, b: 1),
      Construction(GeoKind.point, position: Offset(50, 0), label: 'M'),
      // Follows A and B, and lies exactly on M.
      Construction(GeoKind.midpoint, a: 0, b: 1, label: 'N'),
    ];
    expect(hitConstruction(nodes, const Offset(50, 1), 16), 3);
    expect(hitConstruction([...nodes.take(3), nodes[4], nodes[3]], const Offset(50, 1), 16), 4);
    // A clearly nearer point still wins, movable or not.
    final apart = [...nodes]..[3] = nodes[3].edit(position: const Offset(60, 0));
    expect(hitConstruction(apart, const Offset(50, 1), 16), 4);
  });

  test('what is copied in one notebook is pasted in another, in view', () {
    CanvasController.clearClipboard();
    c.setGeometry(const [Construction(GeoKind.point, position: Offset(5000, 5000), label: 'A')]);
    c.addGraph(const Rect.fromLTWH(5100, 5000, 200, 160), functions: const [GraphFunction('x^2')]);
    c.selectAll();
    c.copySelectedStrokes();

    final otherDir = Directory.systemTemp.createTempSync('inklus_other_');
    final other = CanvasController(StorageService(baseDir: otherDir))..setHapticEnabled(false);
    addTearDown(() {
      other.dispose();
      otherDir.deleteSync(recursive: true);
    });
    other.viewportSize = const Size(800, 600);
    expect(other.hasClipboard, isTrue, reason: 'the clipboard belongs to the app, not to one note');
    other.pasteStrokes();
    expect(other.page.geometry, hasLength(2));
    expect(other.page.geometry.last.graph!.functions.single.expression, 'x^2');
    // Not where it lay on the page it came from, which may be far outside this one's view.
    final middle = other.viewportToWorld(const Offset(400, 300), const Size(800, 600));
    expect(other.selectionBoundsAll.contains(middle), isTrue);
    other.undo();
    expect(other.page.geometry, isEmpty);

    // On the page it came from it still lands beside the original.
    c.pasteStrokes();
    expect(c.page.geometry[2].position.dx, closeTo(5000, 100));
    CanvasController.clearClipboard();
  });

  test('a selection of graphs alone is known as that', () {
    c.addGraph(const Rect.fromLTWH(0, 0, 200, 160));
    c.setGeometry([...c.page.geometry, const Construction(GeoKind.point, position: Offset(400, 0))]);
    c.selectGeometryAt(const Offset(100, 80));
    expect(c.selectedGraphs, [0]);
    c.selectAll();
    expect(c.selectedGraphs, isEmpty);
  });
}
