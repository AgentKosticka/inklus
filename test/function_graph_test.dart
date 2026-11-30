// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/l10n/app_localizations.dart';
import 'package:inklus/logic/canvas_controller.dart';
import 'package:inklus/logic/function_parser.dart';
import 'package:inklus/logic/function_plot.dart';
import 'package:inklus/logic/geometry_transform.dart';
import 'package:inklus/models/construction.dart';
import 'package:inklus/models/function_graph.dart';
import 'package:inklus/models/page.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/services/image_service.dart';
import 'package:inklus/services/storage_service.dart';
import 'package:inklus/ui/canvas/drawing_canvas.dart';
import 'package:inklus/ui/canvas/graph_painter.dart';
import 'package:inklus/ui/editor/function_graph_dialogs.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

Construction graphAt(Offset at, {Size size = const Size(200, 160), List<String> functions = const ['x^2']}) =>
    Construction(
      GeoKind.graph,
      position: at,
      graph: GraphSpec(size: size, functions: [for (final f in functions) GraphFunction(f)]),
    );

void main() {
  group('function parser', () {
    double value(String source, double x) => compileFunction(source)!(x);

    test('reads what people write', () {
      expect(value('2x^2 - 3', 2), 5);
      expect(value('y = 2x + 1', 3), 7);
      expect(value('f(x) = -x^2', 3), -9);
      expect(value('0,5x', 4), 2);
      expect(value('x(x+1)', 3), 12);
      expect(value('2^-x', 1), 0.5);
      expect(value('2^3^2', 0), 512);
      expect(value('|x - 3|', 1), 2);
      expect(value('√x', 9), 3);
      expect(value('x²', 4), 16);
      expect(value('2·x ÷ 4', 6), 3);
      expect(value('sin x', math.pi / 2), closeTo(1, 1e-12));
      expect(value('2sin(x)^2', math.pi / 2), closeTo(2, 1e-12));
      expect(value('xcos(x)', 0), 0);
      expect(value('e^x', 1), closeTo(math.e, 1e-12));
      expect(value('max(x, 2)', 1), 2);
      expect(value('max(1.5; x)', 1), 1.5);
      expect(value('ln(exp(x))', 2.5), closeTo(2.5, 1e-12));
      expect(value('SEN(X)', 0), 0);
    });

    test('gives NaN where a function is not defined', () {
      expect(value('sqrt(x)', -1).isNaN, isTrue);
      expect(value('ln x', -1).isNaN, isTrue);
    });

    test('refuses what it does not understand instead of guessing', () {
      for (final bad in ['', '2x +', 'x = 3 = 4', 'foo(x)', 'z + 1', '(x', 'sin^2 x', '2 x )', 'x,', 'max(x)']) {
        expect(compileFunction(bad), isNull, reason: bad);
      }
    });
  });

  group('plot', () {
    test('breaks a curve at a pole and where it is undefined', () {
      const spec = GraphSpec(size: Size(200, 160), functions: [
        GraphFunction('1/x'),
        GraphFunction('sqrt(x)'),
        GraphFunction('what'),
      ]);
      final plot = plotGraph(spec);
      expect(plot.curves[0], hasLength(2));
      expect(plot.curves[1], hasLength(1));
      expect(plot.curves[1].single.first.dx, greaterThanOrEqualTo(100));
      expect(plot.curves[2], isEmpty);
      expect(identical(plotGraph(spec), plot), isTrue);
    });

    test('ticks are round numbers', () {
      expect(tickStep(10, 260), 2);
      expect(tickStep(1, 260), 0.2);
      expect(formatTick(-0.5, 0.5), '−0.5');
      expect(formatTick(0.30000000000000004, 0.1), '0.3');
      expect(formatTick(2, 1), '2');
    });

    test('painting never throws on what was typed', () {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      paintGraph(
        canvas,
        graphAt(Offset.zero, functions: ['tan(x)', '1/0', '((', 'x^x', 'floor(x)', '']),
        const Rect.fromLTWH(-10, -10, 400, 400),
      );
      recorder.endRecording().dispose();
    });
  });

  group('model', () {
    test('survives saving and loading', () {
      const node = Construction(
        GeoKind.graph,
        position: Offset(30, 40),
        style: GeoStyle(color: 0xFF112233, pattern: GeoPattern.dashed),
        graph: GraphSpec(
          size: Size(300, 120),
          xMin: -2,
          xMax: 8,
          yMin: 0,
          yMax: 3,
          grid: false,
          functions: [GraphFunction('sin(x)', style: GeoStyle(color: 0xFF00AA00, pattern: GeoPattern.dotted))],
        ),
      );
      final page = Page.blank()..geometry = [node];
      final loaded = Page.fromJson(page.toJson()).geometry.single;
      final spec = loaded.graph!;
      expect(loaded.position, const Offset(30, 40));
      expect(loaded.style.pattern, GeoPattern.dashed);
      expect(spec.size, const Size(300, 120));
      expect((spec.xMin, spec.xMax, spec.yMin, spec.yMax), (-2.0, 8.0, 0.0, 3.0));
      expect((spec.grid, spec.numbers, spec.legend), (false, true, true));
      expect(spec.functions.single.expression, 'sin(x)');
      expect(spec.functions.single.style.color, 0xFF00AA00);
      expect(spec.functions.single.style.pattern, GeoPattern.dotted);
    });

    test('deleting or copying something else leaves a graph whole', () {
      final nodes = [
        const Construction(GeoKind.point, position: Offset(1, 1), label: 'A'),
        graphAt(const Offset(50, 50)),
      ];
      final left = deleteConstructions(nodes, {0});
      expect(left.single.graph!.functions.single.expression, 'x^2');
      expect(copyConstructions(nodes, {1}).single.graph, isNotNull);
    });

    test('moves and grows with a selection', () {
      final nodes = [graphAt(const Offset(100, 100))];
      final moved = transformConstructions(nodes, {0}, (p) => p + const Offset(10, -20), 1);
      expect(moved.single.position, const Offset(110, 80));
      expect(identical(moved.single.graph, nodes.single.graph), isTrue);
      const centre = Offset(200, 180);
      final grown = transformConstructions(nodes, {0}, (p) => centre + (p - centre) * 2, 2);
      expect(grown.single.graph!.size, const Size(400, 320));
      expect(grown.single.position, const Offset(0, 20));
    });

    test('a corner resizes against the opposite corner and stops at the smallest box', () {
      final nodes = [graphAt(const Offset(100, 100))];
      final wider = resizeGraph(nodes, 0, GraphCorner.bottomRight, const Offset(400, 300));
      expect(graphBox(wider, 0), const Rect.fromLTRB(100, 100, 400, 300));
      final squeezed = resizeGraph(nodes, 0, GraphCorner.topLeft, const Offset(900, 900));
      final box = graphBox(squeezed, 0)!;
      expect(box.bottomRight, const Offset(300, 260));
      expect(box.size, GraphSpec.minSize);
    });

    test('a pen takes a graph by its frame only, a tool anywhere in its box', () {
      final nodes = [graphAt(const Offset(100, 100))];
      const inside = Offset(200, 180), onFrame = Offset(101, 180);
      expect(hitConstruction(nodes, inside, 10, inline: true), isNull);
      expect(hitConstruction(nodes, onFrame, 10, inline: true), 0);
      expect(hitConstruction(nodes, inside, 10), 0);
      expect(hitGraph(nodes, inside, 4), 0);
      expect(hitGraph(nodes, const Offset(10, 10), 4), isNull);
      expect(graphCornerAt(nodes, const Offset(298, 262), 8), (0, GraphCorner.bottomRight));
    });
  });

  group('reading handwriting', () {
    test('a clear reading is offered without a warning', () {
      final r = FunctionReading.from(['2x+1']);
      expect((r.text, r.unsure), ('2x+1', false));
    });

    test('is unsure when the best reading is no function or several are', () {
      var r = FunctionReading.from(['zx+1', '2x+1']);
      expect((r.text, r.unsure), ('2x+1', true));
      r = FunctionReading.from(['2x+1', '2x+7']);
      expect((r.text, r.unsure), ('2x+1', true));
      expect(r.others, ['2x+7']);
      r = FunctionReading.from(['hello']);
      expect((r.text, r.unsure), ('hello', true));
      r = FunctionReading.from(['21']);
      expect((r.text, r.unsure), ('21', true));
      r = FunctionReading.from([]);
      expect((r.text, r.unsure), ('', true));
    });
  });

  group('on the page', () {
    late Directory tmp;
    late CanvasController c;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      tmp = Directory.systemTemp.createTempSync('inklus_graph_');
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
    }

    Rect box() => graphBox(c.page.geometry, 0)!;
    Offset screen(Offset world) => c.worldToViewport(world, c.viewportSize);

    testWidgets('a drag draws a graph, asks for its function, and hands the pen back', (tester) async {
      await pump(tester);
      c.setGraphTool(GraphTool.create);
      await tester.pump();
      expect(c.graphBarOpen, isTrue);
      expect(c.geoBarOpen, isFalse);

      final pen = await tester.startGesture(const Offset(150, 200), kind: PointerDeviceKind.stylus);
      await pen.moveTo(const Offset(250, 260));
      await pen.moveTo(const Offset(400, 380));
      await pen.up();
      await tester.pumpAndSettle();

      expect(c.page.geometry.single.kind, GeoKind.graph);
      expect(box().width, closeTo(250 / c.scale, 1));
      expect(box().height, closeTo(180 / c.scale, 1));
      // Its functions are asked for at once; one that cannot be read cannot be confirmed.
      expect(find.byType(TextField), findsOneWidget);
      await tester.enterText(find.byType(TextField), '2x +');
      await tester.pump();
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'x^2 - 1');
      await tester.pump();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(c.page.geometry.single.graph!.functions.single.expression, 'x^2 - 1');
      expect(c.graphTool, isNull);
      expect(c.graphBarOpen, isTrue);

      c.undo();
      expect(c.page.geometry.single.graph!.functions, isEmpty);
      c.undo();
      expect(c.page.geometry, isEmpty);
      await tester.runAsync(c.flush);
    });

    testWidgets('the edit tool moves a graph by its body and resizes it by a corner', (tester) async {
      await pump(tester);
      c.addGraph(const Rect.fromLTWH(100, 100, 200, 160), functions: const [GraphFunction('x')]);
      c.setGraphTool(GraphTool.edit);
      await tester.pump();
      final before = box();

      var pen = await tester.startGesture(screen(before.center), kind: PointerDeviceKind.stylus);
      await pen.moveBy(const Offset(20, 10));
      await pen.moveBy(const Offset(20, 10));
      await pen.up();
      await tester.pump();
      final moved = box();
      expect(moved.size, before.size);
      expect(moved.topLeft - before.topLeft, const Offset(40, 20) / c.scale);

      pen = await tester.startGesture(screen(moved.bottomRight), kind: PointerDeviceKind.stylus);
      await pen.moveBy(const Offset(30, 30));
      await pen.moveBy(const Offset(30, 30));
      await pen.up();
      await tester.pump();
      final resized = box();
      expect(resized.topLeft, moved.topLeft);
      expect(resized.size.width, closeTo(moved.width + 60 / c.scale, 0.01));
      expect(resized.size.height, closeTo(moved.height + 60 / c.scale, 0.01));

      // Each gesture is one step back.
      c.undo();
      expect(box(), moved);
      c.undo();
      expect(box(), before);
      await tester.runAsync(c.flush);
    });

    testWidgets('writing inside a graph leaves it where it is', (tester) async {
      await pump(tester);
      c.addGraph(const Rect.fromLTWH(100, 100, 200, 160));
      await tester.pump();
      final before = box();
      final pen = await tester.startGesture(screen(before.center), kind: PointerDeviceKind.stylus);
      await pen.moveBy(const Offset(25, 5));
      await pen.moveBy(const Offset(25, 5));
      await pen.up();
      await tester.pump();
      expect(box(), before);
      expect(c.page.strokes, hasLength(1));
      await tester.runAsync(c.flush);
    });

    testWidgets('a lasso around a graph selects it, and it can be turned into ink', (tester) async {
      await pump(tester);
      c.addGraph(const Rect.fromLTWH(100, 100, 200, 160), functions: const [GraphFunction('x')]);
      c.setTool(ToolType.lasso);
      c.beginLasso(const Offset(80, 80));
      for (final p in const [Offset(320, 80), Offset(320, 280), Offset(80, 280), Offset(80, 80)]) {
        c.addLassoPoint(p);
      }
      c.endLasso();
      expect(c.hasSelectedGeometry, isTrue);
      expect(c.selectionBoundsAll.contains(const Offset(200, 180)), isTrue);
      c.convertSelectedGeometryToInk();
      expect(c.page.geometry, isEmpty);
      // Two axes and the line y = x.
      expect(c.page.strokes, hasLength(3));
      await tester.runAsync(c.flush);
    });
  });
}
