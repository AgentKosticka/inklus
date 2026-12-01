// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/l10n/app_localizations.dart';
import 'package:inklus/logic/canvas_controller.dart';
import 'package:inklus/logic/function_plot.dart';
import 'package:inklus/logic/latex_math.dart';
import 'package:inklus/logic/math_expr.dart';
import 'package:inklus/models/function_graph.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/services/image_service.dart';
import 'package:inklus/services/storage_service.dart';
import 'package:inklus/ui/canvas/drawing_canvas.dart';
import 'package:inklus/ui/canvas/graph_painter.dart';
import 'package:inklus/ui/editor/axes_board.dart';
import 'package:inklus/ui/editor/function_graph_dialogs.dart';
import 'package:inklus/ui/editor/math_field.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

/// Typing [keys] one at a time into an empty field, `~` standing for backspace.
String typed(String keys, {MathInputFormatter? formatter}) {
  final f = formatter ?? MathInputFormatter();
  var v = const TextEditingValue(selection: TextSelection.collapsed(offset: 0));
  for (final key in keys.split('')) {
    final at = v.selection.extentOffset;
    final next = key == '~'
        ? TextEditingValue(
            text: v.text.substring(0, at - 1) + v.text.substring(at),
            selection: TextSelection.collapsed(offset: at - 1),
          )
        : TextEditingValue(
            text: v.text.substring(0, at) + key + v.text.substring(at),
            selection: TextSelection.collapsed(offset: at + 1),
          );
    v = f.formatEditUpdate(v, next);
  }
  final at = v.selection.extentOffset;
  return '${v.text.substring(0, at)}|${v.text.substring(at)}';
}

void main() {
  group('typing a formula', () {
    test('a function name gets its brackets, with the cursor inside', () {
      expect(typed('abs'), 'abs(|)');
      expect(typed('absx-4'), 'abs(x-4|)');
      expect(typed('2sqrtx'), '2sqrt(x|)');
      expect(typed('sinh'), 'sinh(|)');
      expect(typed('cotg'), 'cotg(|)');
      expect(typed('arctg'), 'arctg(|)');
      expect(typed('xy+a'), 'xy+a|');
      expect(typed('log_2x'), 'log_2(x|)');
      expect(typed('log_10x'), 'log_10(x|)');
      expect(typed('logx'), 'log(x|)');
      expect(typed('cosecx'), 'cosec(x|)');
      expect(typed('integral'), 'integral(|)');
      expect(typed('cos(e^x'), 'cos(e^(x|))');
    });

    test('brackets typed out of habit are not doubled', () {
      expect(typed('sin(x)+1'), 'sin(x)+1|');
      expect(typed('(x)'), '(x)|');
      // An h after an opening bracket that was typed is a letter, not the end of "sinh".
      expect(typed('tan(h'), 'tan(h|)');
    });

    test('deleting takes a whole element', () {
      expect(typed('abs~'), '|');
      expect(typed('2+absx~~'), '2+|');
      expect(typed('x<='), 'x<=|');
      expect(typed('x<=').replaceAll('|', '').length, 3);
      final f = MathInputFormatter();
      const before = TextEditingValue(text: 'x<=2', selection: TextSelection.collapsed(offset: 3));
      final after = f.formatEditUpdate(
        before,
        const TextEditingValue(text: 'x<2', selection: TextSelection.collapsed(offset: 2)),
      );
      expect(after.text, 'x2');
      // Backspace behind a closing bracket steps inside instead of unbalancing the formula.
      const closed = TextEditingValue(text: 'abs(x)', selection: TextSelection.collapsed(offset: 6));
      final inside = f.formatEditUpdate(
        closed,
        const TextEditingValue(text: 'abs(x', selection: TextSelection.collapsed(offset: 5)),
      );
      expect((inside.text, inside.selection.extentOffset), ('abs(x)', 5));
    });

    test('the cursor rests between elements only', () {
      expect(mathElements('2abs(x)<=sin(pi)'), [(0, 1), (1, 5), (5, 6), (6, 7), (7, 9), (9, 13), (13, 15), (15, 16)]);
      expect(mathStop('abs(x)', 4, toward: -1), 0);
      expect(mathStop('abs(x)', 0, toward: 1), 4);
      expect(mathStop('abs(x)', 3), 4);
      expect(mathStop('x<=2', 3, toward: -1), 1);
    });

    test('a power is a place of its own', () {
      expect(typed('x^2)+1'), 'x^(2)+1|');
      expect(typed('^'), '^(|)');
      expect(parseForDisplay('^()'), isNotNull);
      expect(parseForDisplay('2+^()'), isNotNull);
      expect(bracketPowers('x^2+y^-3+e^x+2^sin(x)'), 'x^(2)+y^(-3)+e^(x)+2^sin(x)');
      expect(mathElements('y^(2)'), [(0, 1), (1, 3), (3, 4), (4, 5)]);
    });

    test('empty brackets are shown as a place to fill in', () {
      expect(parseForDisplay('abs()'), isNotNull);
      expect(parseForDisplay('2+sqrt()-4'), isNotNull);
    });

    test('formulas are copied as LaTeX and pasted from it', () {
      for (final source in [
        'x^2-3x+1', 'sqrt(x)/2+|x-4|', 'y=sin(x)^2', 'f(x)=ln(x)+e^(-x)', 'x^2+y^2<=9', 'root(3,x)',
        'max(x,2)', 'int(sin(x),0,x)', 'sum(k,1,3,x^k)',
      ]) {
        final latex = mathToLatex(source)!;
        final back = pastedMath(latex);
        final a = GraphProgram.of([source]).relations.single, b = GraphProgram.of([back]).relations.single;
        expect(b, isNotNull, reason: '$source -> $latex -> $back');
        expect(b!.kind, a!.kind, reason: source);
      }
      expect(mathToLatex('sqrt(x)/2'), r'\frac{\sqrt{x}}{2}');
      expect(pastedMath(r'$\frac{x^{2}-1}{2x}$'), '((x^(2)-1)/(2x))');
      expect(pastedMath('2x+1'), '2x+1');
      // Pasted with the keyboard, LaTeX is converted on its way in.
      final f = MathInputFormatter();
      final pasted = f.formatEditUpdate(
        const TextEditingValue(text: 'y=', selection: TextSelection.collapsed(offset: 2)),
        const TextEditingValue(text: r'y=\sqrt{x}', selection: TextSelection.collapsed(offset: 10)),
      );
      expect(pasted.text, 'y=sqrt(x)');
    });
  });

  group('graphs', () {
    GraphSpec graph(List<String> statements) =>
        GraphSpec(size: const Size(400, 320), functions: [for (final s in statements) GraphFunction(s)]);

    test('points are marked on a statement that is not solved for y, and on inequalities', () {
      final solved = plotGraph(graph(['4x^2-3x=2y', '2y=4x']));
      expect(solved.functions[0].points.any((p) => p.kind == PointKind.minimum), isTrue);
      expect(solved.functions[0].points.any((p) => p.kind == PointKind.crossing), isTrue);
      final edge = plotGraph(graph(['y>=x^2-2', 'y<x']));
      expect(edge.functions[0].points.any((p) => p.kind == PointKind.minimum), isTrue);
      expect(edge.functions[0].points.any((p) => p.kind == PointKind.crossing), isTrue);
      // A circle has no single y for an x: it is marked where it crosses the axes, and where a
      // function crosses it.
      final circle = plotGraph(graph(['x^2+y^2=a^2', 'x']).copyWith(params: {'a': const GraphParam(value: 2)}));
      final marks = circle.functions[0].points;
      expect([for (final p in marks) if (p.kind == PointKind.zero) p.x.round()]..sort(), [-2, 2]);
      expect([for (final p in marks) if (p.kind == PointKind.intercept) p.y.round()]..sort(), [-2, 2]);
      expect(marks.where((p) => p.kind == PointKind.crossing), hasLength(2));
    });

    test('in a view of space a surface is a function of both letters on its axes', () {
      final program = GraphProgram.of(const ['x^2 + y^2'], threeD: true);
      expect(program.inputs.single, ['x', 'y']);
      expect(GraphProgram.of(const ['x^2 + y^2']).inputs.single, ['x']);
    });

    test('with both axes chosen a statement is a relation between those two letters', () {
      // As typed, x² − y² = a is read as a function a of x; over x and y it is a curve, a slides.
      final loose = GraphProgram.of(const ['x^2-y^2=a']);
      expect(loose.relations.single!.kind, RelationKind.explicit);
      final plane = GraphProgram.of(const ['x^2-y^2=a'], axes: const ['x', 'y']);
      expect(plane.relations.single!.kind, RelationKind.implicit);
      expect(plane.parameters, ['a']);
      final spec = graph(['x^2-y^2=a']).copyWith(axes: const ['x', 'y'], params: {'a': const GraphParam(value: 1)});
      final plot = plotGraph(spec);
      expect(plot.functions.single.runs, isNotEmpty);
      expect((plot.xName, plot.yName), ('x', 'y'));
      expect([for (final p in plot.functions.single.points) if (p.kind == PointKind.zero) p.x.round()]..sort(), [-1, 1]);
      // y = 2x stays a function over x and y.
      expect(GraphProgram.of(const ['y=2x'], axes: const ['x', 'y']).relations.single!.kind, RelationKind.explicit);
    });

    test('a shown coordinate follows its point while a parameter is slid, and points stay marked', () {
      var spec = graph(['x^2+a']).copyWith(params: {'a': const GraphParam(value: 1)});
      final low = plotGraph(spec).functions.single.points.firstWhere((p) => p.kind == PointKind.minimum);
      spec = togglePin(spec, low);
      final slid = carryPins(spec, spec.copyWith(params: {'a': const GraphParam(value: 2)}));
      expect(slid.pins.single.dy, closeTo(2, 1e-6));
      graphDraft = true;
      addTearDown(() => graphDraft = false);
      final moving = plotGraph(slid.copyWith(params: {'a': const GraphParam(value: 2.5)}));
      expect(moving.functions.single.points, isNotEmpty);
    });

    test('sliding a parameter works out only the curves it is in', () {
      final spec = graph(['a x^2', 'sin(x)', 'f(x)+1']).copyWith(params: {'a': const GraphParam(value: 1)});
      final before = plotGraph(spec).functions;
      final after = plotGraph(spec.copyWith(params: {'a': const GraphParam(value: 2)})).functions;
      expect(identical(after[1].runs, before[1].runs), isTrue, reason: 'sin(x) has no a in it');
      expect(identical(after[0].runs, before[0].runs), isFalse);
      // The third calls the first: it changes with a as well.
      expect(identical(after[2].runs, before[2].runs), isFalse);
    });

    test('a locked parameter has no slider and survives saving', () {
      final spec = graph(['a x + b']).copyWith(
        params: {'a': const GraphParam(value: 2, locked: true), 'b': const GraphParam()},
        locked: true,
      );
      expect([for (final s in graphSliders(spec)) s.name], ['b']);
      final back = GraphSpec.fromJson(spec.toJson());
      expect(back.locked, isTrue);
      expect(back.params['a']!.locked, isTrue);
      expect(back.params['b']!.locked, isFalse);
    });
  });

  group('on the page', () {
    late Directory tmp;
    late CanvasController c;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      tmp = Directory.systemTemp.createTempSync('inklus_rules_');
      c = CanvasController(StorageService(baseDir: tmp))
        ..setHapticEnabled(false)
        ..setShapeDetection(false);
    });

    tearDown(() {
      c.dispose();
      tmp.deleteSync(recursive: true);
    });

    /// Lets the save that every change schedules run before the test ends.
    Future<void> settle(WidgetTester tester) => tester.pump(const Duration(seconds: 2));

    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: DrawingCanvas(controller: c, imageService: ImageService())),
      ));
      await tester.pump();
      c.onStylusDetected();
      await tester.pump();
    }

    Offset screen(Offset world) => c.worldToViewport(world, c.viewportSize);

    Future<void> drag(WidgetTester tester, List<Offset> world, PointerDeviceKind kind) async {
      final g = await tester.startGesture(screen(world.first), kind: kind);
      for (final p in world.skip(1)) {
        await tester.pump(const Duration(milliseconds: 16));
        await g.moveTo(screen(p));
      }
      await tester.pump(const Duration(milliseconds: 16));
      await g.up();
      await tester.pump();
    }

    List<Offset> loop(Rect r) => [
      r.topLeft, r.topCenter, r.topRight, r.centerRight, r.bottomRight, r.bottomCenter, r.bottomLeft,
      r.centerLeft, r.topLeft + const Offset(0, 4),
    ];

    testWidgets('a finger tap selects a graph whatever the pen is set to', (tester) async {
      await pump(tester);
      c.addGraph(const Rect.fromLTWH(100, 100, 300, 240), functions: const [GraphFunction('x^2')]);
      for (final tool in [ToolType.pen, ToolType.lasso, ToolType.eraser, ToolType.bucket]) {
        c.clearLassoSelection();
        c.setTool(tool);
        await tester.pump();
        await tester.tapAt(screen(const Offset(180, 150)));
        await tester.pumpAndSettle();
        expect(c.selectedGeometryIndices, {0}, reason: '$tool');
        expect(c.page.geometry, hasLength(1), reason: '$tool');
      }
      await settle(tester);
    });

    testWidgets('the lasso takes a graph it only partly goes around, but not from inside it', (tester) async {
      await pump(tester);
      c.addGraph(const Rect.fromLTWH(200, 200, 300, 240), functions: const [GraphFunction('x^2')]);
      c.setTool(ToolType.lasso);
      await tester.pump();
      // Around one corner only.
      await drag(tester, loop(const Rect.fromLTWH(150, 150, 120, 120)), PointerDeviceKind.stylus);
      expect(c.selectedGeometryIndices, {0});
      c.clearLassoSelection();
      c.setTool(ToolType.lasso);
      await tester.pump();
      // Wholly inside the box: what is written on a graph can be picked up without it.
      await drag(tester, loop(const Rect.fromLTWH(300, 300, 60, 60)), PointerDeviceKind.stylus);
      expect(c.selectedGeometryIndices, isEmpty);
      await settle(tester);
    });

    testWidgets('the capturing lasso hands over what it circled and gives the tool back', (tester) async {
      await pump(tester);
      c.setTool(ToolType.pen);
      await drag(tester, const [Offset(300, 300), Offset(320, 310), Offset(340, 300)], PointerDeviceKind.stylus);
      expect(c.page.strokes, hasLength(1));
      c.addGraph(const Rect.fromLTWH(360, 200, 300, 240), functions: const [GraphFunction('x^2')]);
      final calls = <(InkCapture, int?, int)>[];
      c.onInkCaptured = (kind, graph) => calls.add((kind, graph, c.selectedStrokes.length));
      c.beginInkCapture(InkCapture.function, graph: 0);
      await tester.pump();
      expect(c.tool, ToolType.lasso);
      // The loop runs over the graph too: only the writing is handed over.
      await drag(tester, loop(const Rect.fromLTWH(280, 280, 120, 60)), PointerDeviceKind.stylus);
      expect(calls, [(InkCapture.function, 0, 1)]);
      expect(c.selectedGeometryIndices, isEmpty);
      c.inkCaptureHandled(converted: true);
      expect(c.inkCapture, isNull);
      expect(c.tool, ToolType.pen);
      // Kept for the next piece of writing when nothing came of it.
      c.beginInkCapture(InkCapture.geometry);
      c.inkCaptureHandled(converted: false);
      expect(c.inkCapture, InkCapture.geometry);
      expect(c.tool, ToolType.lasso);
      c.setTool(ToolType.eraser);
      expect(c.inkCapture, isNull);
      await settle(tester);
    });

    testWidgets('a letter dragged onto an axis of the editor puts it there', (tester) async {
      await pump(tester);
      c.addGraph(const Rect.fromLTWH(100, 100, 300, 240), functions: const [GraphFunction('x^2-y^2=a')]);
      await tester.pump();
      final done = editGraph(context: tester.element(find.byType(DrawingCanvas)), canvas: c, index: 0);
      await tester.pumpAndSettle();
      // As typed it is a of x: a stands on the upright axis, y is left over.
      final board = find.byType(AxesBoard);
      Finder tile(String letter) => find.descendant(of: board, matching: find.text(letter));
      expect(tile('a'), findsOneWidget);
      await tester.ensureVisible(tile('y'));
      await tester.pumpAndSettle();
      final from = tester.getCenter(tile('y')), to = tester.getCenter(tile('a'));
      final finger = await tester.startGesture(from);
      for (var k = 1; k <= 8; k++) {
        await tester.pump(const Duration(milliseconds: 16));
        await finger.moveTo(Offset.lerp(from, to, k / 8)!);
      }
      await tester.pump(const Duration(milliseconds: 16));
      await finger.up();
      await tester.pumpAndSettle();
      expect(c.page.geometry.single.graph!.axes, ['x', 'y']);
      expect(graphProgram(c.page.geometry.single.graph!).parameters, ['a']);
      await tester.ensureVisible(find.text('3D'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3D'));
      await tester.pumpAndSettle();
      expect(c.page.geometry.single.graph!.threeD, isTrue);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await done;
      await settle(tester);
    });

    testWidgets('two fingers on a locked graph leave its view alone', (tester) async {
      await pump(tester);
      c.addGraph(const Rect.fromLTWH(100, 100, 400, 320), functions: const [GraphFunction('x^2')]);
      final node = c.page.geometry.single;
      c.setGeometry([node.edit(graph: node.graph!.copyWith(locked: true))]);
      await tester.pump();
      final before = c.page.geometry.single.graph!;
      final centre = const Offset(300, 260);
      final a = await tester.startGesture(screen(centre + const Offset(-40, 0)), pointer: 1);
      final b = await tester.startGesture(screen(centre + const Offset(40, 0)), pointer: 2);
      for (var k = 1; k <= 6; k++) {
        await a.moveTo(screen(centre + Offset(-40.0 - 10 * k, 0)));
        await b.moveTo(screen(centre + Offset(40.0 + 10 * k, 0)));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
      final after = c.page.geometry.single.graph!;
      expect((after.xMin, after.xMax, after.yMin, after.yMax), (before.xMin, before.xMax, before.yMin, before.yMax));
      await settle(tester);
    });
  });
}
