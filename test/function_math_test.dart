// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/function_plot.dart';
import 'package:inklus/logic/math_expr.dart';
import 'package:inklus/models/construction.dart';
import 'package:inklus/models/function_graph.dart';
import 'package:inklus/ui/canvas/graph_painter.dart';

GraphSpec graph(List<String> statements, {Map<String, GraphParam> params = const {}, bool threeD = false}) =>
    GraphSpec(
      size: const Size(400, 320),
      functions: [for (final s in statements) GraphFunction(s)],
      params: params,
      threeD: threeD,
    );

/// The value of the last statement of [statements] at [x].
double value(List<String> statements, double x, {Map<String, double> params = const {}}) {
  final spec = graph(statements, params: {
    for (final e in params.entries) e.key: GraphParam(value: e.value, min: -100, max: 100),
  });
  // One sample exactly at x: a window of which x is the left edge.
  final plot = plotGraph(spec.copyWith(xMin: x, xMax: x + 1, yMin: -1e6, yMax: 1e6));
  final run = plot.curves.last.firstOrNull;
  if (run == null || run.first.dx != 0) return double.nan;
  return 1e6 - run.first.dy / 320 * 2e6;
}

void main() {
  group('statements', () {
    test('a function may carry any name and any variable', () {
      for (final text in ['f1(x) = 2x', 'f_1(x) = 2x', 'f₁(x) = 2x', 'y = 2x', 'f(b) = 2b', 'f(x): y = 2x', 'g: y=2x']) {
        final r = parseRelation(text)!;
        expect(r.kind, RelationKind.explicit, reason: text);
        expect(value([text], 3), closeTo(6, 1e-3), reason: text);
      }
      expect(parseRelation('f1(x) = 2x')!.name, 'f1');
      expect(parseRelation('f(b) = 2b')!.inputs, ['b']);
      expect(parseRelation('f(x): y = 2x')!.output, 'y');
      // A colon between numbers still divides.
      expect(value(['6:2 + x'], 1), closeTo(4, 1e-3));
    });

    test('other letters are parameters', () {
      final r = parseRelation('y = a x^2 + b')!;
      expect(r.parameters(), {'a', 'b'});
      expect(value(['a x^2 + b'], 2, params: {'a': 3, 'b': -1}), closeTo(11, 1e-3));
      expect(plotGraph(graph(['a sin(k x)'])).parameters, ['a', 'k']);
      // A second variable in the header is a parameter until the graph is a view of space.
      expect(parseRelation('f(x, y) = x y')!.parameters(), {'y'});
      expect(parseRelation('f(x, y) = x y')!.parameters(threeD: true), isEmpty);
    });

    test('x = … is read sideways, anything else in x and y is a curve', () {
      expect(parseRelation('x = -1')!.kind, RelationKind.inverse);
      expect(parseRelation('x = y^2')!.kind, RelationKind.inverse);
      expect(parseRelation('x^2 + y^2 = 4')!.kind, RelationKind.implicit);
      final line = plotGraph(graph(['x = -1'])).curves.single.single;
      // -1 of -5..5 on 400 units.
      expect(line.every((p) => (p.dx - 160).abs() < 1e-9), isTrue);
      expect(line.first.dy, 0);
      expect(line.last.dy, 320);
      final circle = plotGraph(graph(['x^2 + y^2 = 4'])).curves.single;
      expect(circle, hasLength(1));
      for (final p in circle.single) {
        final g = boxToGraph(graph(const []), p);
        expect(g.distance, closeTo(2, 0.02));
      }
    });

    test('inequalities are regions with their edge', () {
      for (final (text, comparison) in [('y < 2x', '<'), ('y ≤ x^2', '<='), ('y >= 1', '>='), ('2x > y', '<'), ('x > 1', '>')]) {
        final r = parseRelation(text)!;
        expect(r.comparison, comparison, reason: text);
        expect(plotGraph(graph([text])).functions.single.region, isNotEmpty, reason: text);
      }
      expect(parseRelation('y < 2x')!.strict, isTrue);
      expect(parseRelation('y ≤ 2x')!.strict, isFalse);
      expect(plotGraph(graph(['x^2 + y^2 < 4'])).functions.single.region, isNotEmpty);
      expect(parseRelation('1 < x < 2'), isNull);
    });

    test('functions call each other, but not themselves', () {
      expect(value(['x^2', 'g(x) = f(x) + 1'], 3), closeTo(10, 1e-3));
      expect(value(['x^3', "f'(x)"], 2), closeTo(12, 1e-3));
      expect(value(['x^3', "f''(x)"], 2), closeTo(12, 1e-2));
      expect(plotGraph(graph(['f(x) = f(x) + 1'])).functions.single.relation, isNull);
      expect(plotGraph(graph(['f(x) = g(x)', 'g(x) = f(x)'])).functions.every((f) => f.relation == null), isTrue);
    });
  });

  group('algebra and calculus', () {
    test('logarithms, roots and powers', () {
      expect(value(['log_2(x)'], 8), closeTo(3, 1e-3));
      expect(value(['log_a(x)'], 9, params: {'a': 3}), closeTo(2, 1e-3));
      expect(value(['root(3, x)'], -8), closeTo(-2, 1e-3));
      expect(value(['x^(1/3)'], -8), closeTo(-2, 1e-3));
      expect(value(['x^(2/3)'], -8), closeTo(4, 1e-3));
      expect(value(['x^(1/2)'], -4).isNaN, isTrue);
      expect(value(['round(x)!'], 5), closeTo(120, 1e-3));
      expect(value(['arcsinh(x)'], 0), closeTo(0, 1e-3));
    });

    test('Greek letters, typed or by name', () {
      expect(value(['f(θ) = sin(θ)'], 0), closeTo(0, 1e-3));
      expect(parseRelation('f(θ) = 2θ')!.inputs, ['θ']);
      expect(parseRelation('y = alpha x + beta')!.parameters(), {'α', 'β'});
      expect(value(['lambda x'], 3, params: {'λ': 2}), closeTo(6, 1e-3));
      // π is still the number, and words that only contain a name are left alone.
      expect(value(['x + π'], 0), closeTo(3.14159, 1e-3));
      expect(value(['tan(x)'], 0), 0);
    });

    test('complex numbers', () {
      expect(value(['re((x + 2i)^2)'], 3), closeTo(5, 1e-3));
      expect(value(['im((x + 2i)^2)'], 3), closeTo(12, 1e-3));
      expect(value(['|x + 4i|'], 3), closeTo(5, 1e-3));
      // Not a real number: nothing to draw.
      expect(value(['x + i'], 3).isNaN, isTrue);
    });

    test('derivatives, integrals, limits and sums', () {
      expect(value(['d/dx sin(x)'], 0), closeTo(1, 1e-3));
      expect(value(['diff(x^3)'], 2), closeTo(12, 1e-3));
      expect(value(['int(t^2, t, 0, x)'], 3), closeTo(9, 1e-3));
      expect(value(['int(x^2, 0, x)'], 3), closeTo(9, 1e-3));
      expect(value(['∫(cos(x), 0, x)'], math.pi / 2), closeTo(1, 1e-3));
      expect(value(['lim(sin(t)/t, t->0) + x'], 1), closeTo(2, 1e-3));
      expect(value(['lim((1 + 1/t)^t, t->inf) x'], 1), closeTo(math.e, 1e-2));
      expect(value(['1/lim(1/t, t->0+) + x'], 1), closeTo(1, 1e-3));
      expect(value(['lim(1/t, t->0) + x'], 1).isNaN, isTrue);
      expect(value(['sum(k, 1, 4, k^2) + x'], 0), closeTo(30, 1e-3));
    });

    test('work that multiplies is cut off instead of stalling the page', () {
      final watch = Stopwatch()..start();
      // Each fits in a statement, and without a limit is billions of steps for every point.
      for (final text in [
        'sum(a,1,2000,sum(b,1,2000,sum(c,1,2000,x)))',
        'int(int(int(x t u, t, 0, x), u, 0, x), 0, x)',
        "sum(k,1,2000,int(lim(d/dx sin(k t x), t->0), 0, x))",
      ]) {
        final plot = plotGraph(graph([text, 'x^2']));
        // What comes after it is drawn as ever.
        expect(plot.curves.last, isNotEmpty, reason: text);
      }
      expect(watch.elapsed, lessThan(const Duration(seconds: 4)));
      // Ordinary calculus is far from the limit.
      expect(value(['int(int(t u, t, 0, u), u, 0, x)'], 2), closeTo(2, 1e-3));
    });

    test('nothing typed takes forever or throws', () {
      final deep = '${'(' * 60}x${')' * 60}';
      expect(parseRelation(deep), isNull);
      expect(parseRelation('x' * 400), isNull);
      for (final text in ['int(int(int(int(x,0,x),0,x),0,x),0,x)', 'lim(', 'd/d', 'log_', "f'''''(x)", 'sum(x, 1, 1e9, x)', '<', '=', 'y <', 'f(x):', ':']) {
        plotGraph(graph([text, 'x']));
      }
    });
  });

  test('an empty graph and a graph with one empty statement are not taken for each other', () {
    // What the editor asks for right after an empty graph was drawn.
    expect(GraphProgram.of(const []).relations, isEmpty);
    expect(GraphProgram.of(const ['']).relations, hasLength(1));
    expect(GraphProgram.of(const ['', '']).names, hasLength(2));
    expect(GraphProgram.of(const []).relations, isEmpty);
  });

  group('axes and sliders', () {
    test('in space the second axis is a letter the function uses, not what it gives', () {
      final program = GraphProgram.of(const ['y = 3x + z'], threeD: true);
      expect(program.axes, ['x', 'z']);
      expect(program.parameters, isEmpty);
      final plot = plotGraph(graph(['y = 3x + z'], threeD: true));
      expect(plot.axes.map((a) => a.name), ['x', 'z', 'y']);
      expect(plot.faces, isNotEmpty);
      // On a plane z is a slider.
      expect(GraphProgram.of(const ['y = 3x + z']).parameters, ['z']);
      // What it gives is a letter too: it can be put on an axis of the plane.
      expect(GraphProgram.of(const ['y = 3x + z']).variables, ['x', 'y', 'z']);
    });

    test('the letters on the axes can be chosen; the rest are sliders', () {
      final plane = GraphProgram.of(const ['y = a x + b'], axes: const ['a']);
      expect(plane.axes, ['a']);
      expect(plane.parameters, ['b', 'x']);
      final space = GraphProgram.of(const ['a x + b y'], threeD: true, axes: const ['a', 'b']);
      expect(space.axes, ['a', 'b']);
      expect(space.parameters, ['x', 'y']);
      // Drawn along a: with x = 2 and b = 1 the line is y = 2a + 1.
      final spec = graph(['y = a x + b']).copyWith(
        axes: const ['a'],
        params: const {'x': GraphParam(value: 2), 'b': GraphParam(value: 1)},
        xMin: 0,
        xMax: 1,
        yMin: -1e6,
        yMax: 1e6,
      );
      final first = plotGraph(spec).curves.single.single.first;
      expect(1e6 - first.dy / 320 * 2e6, closeTo(1, 1e-3));
      expect(GraphSpec.fromJson(spec.toJson()).axes, ['a']);
      expect(GraphSpec.fromJson({'axes': [1, 'toolong', 'a', 'b', 'c']}).axes, ['a', 'b']);
    });
  });

  group('showing a formula while it is typed', () {
    test('what is still missing is a place to fill in', () {
      for (final text in ['sqrt', 'sqrt(', '1/', 'x^', '2+', 'f(x)=', 'max(', 'sin(2x+', '|x-', 'y<']) {
        final relation = parseForDisplay(text);
        expect(relation, isNotNull, reason: text);
        expect(relation!.expr.nodes.any((n) => n.name == placeholder), isTrue, reason: text);
      }
      // Brackets still open are closed.
      expect(parseForDisplay('sin(2x'), isNotNull);
      expect(parseForDisplay('|x'), isNotNull);
      expect(parseForDisplay(''), isNull);
      expect(parseForDisplay('2+*3'), isNull);
      // A whole formula is taken as it is.
      expect(parseForDisplay('sqrt(x)')!.expr.nodes.any((n) => n.name == placeholder), isFalse);
    });

    test('numbers, letters and names know where they were typed', () {
      final r = parseRelation('y = 12x² + Sin(x)')!;
      final spans = {
        for (final n in r.expr.nodes)
          if (n.start >= 0) 'y = 12x² + Sin(x)'.substring(n.start, n.end),
      };
      expect(spans, containsAll(['12', 'x', '²', 'Sin']));
      expect(r.left!.start, 0);
      expect(r.left!.end, 1);
    });
  });

  group('reading a graph', () {
    test('zeros, turning points and crossings are found', () {
      final plot = plotGraph(graph(['x^2 - 1', 'x + 1']));
      final points = plot.functions.first.points;
      expect(points.where((p) => p.kind == PointKind.zero).map((p) => p.x), unorderedMatches([closeTo(-1, 1e-6), closeTo(1, 1e-6)]));
      final low = points.singleWhere((p) => p.kind == PointKind.minimum);
      expect(low.x, closeTo(0, 1e-5));
      expect(low.y, closeTo(-1, 1e-9));
      // The other crossing is the zero at -1, and is named as that.
      expect(points.where((p) => p.kind == PointKind.crossing).map((p) => p.x), [closeTo(2, 1e-6)]);
      expect(points.firstWhere((p) => p.kind == PointKind.zero && p.x > 0).label, '(1, 0)');
    });

    test('a function that repeats gives its points once for all periods', () {
      final sine = plotGraph(graph(['sin(x)'])).functions.single.points;
      expect(sine.where((p) => p.kind == PointKind.maximum).map((p) => p.label).toSet(), {'(π/2 + 2kπ, 1)'});
      expect(sine.where((p) => p.kind == PointKind.zero).map((p) => p.label).toSet(), {'(0 + 2kπ, 0)', '(π + 2kπ, 0)'});
      final tan = plotGraph(graph(['tan(2x)'])).functions.single.points;
      expect(tan.where((p) => p.kind == PointKind.zero).map((p) => p.label).toSet(), {'(0 + kπ/2, 0)'});
      // A pole is not a zero.
      expect(plotGraph(graph(['1/x'])).functions.single.points.where((p) => p.kind == PointKind.zero), isEmpty);
    });

    test('a gap of one point is marked, a pole is not', () {
      final gap = plotGraph(graph(['(x^2 - 1)/(x - 1)'])).functions.single.holes;
      expect(gap, hasLength(1));
      final at = boxToGraph(graph(const []), gap.single);
      expect(at.dx, closeTo(1, 1e-6));
      expect(at.dy, closeTo(2, 1e-3));
      expect(plotGraph(graph(['sin(x)/x'])).functions.single.holes, hasLength(1));
      expect(plotGraph(graph(['1/x'])).functions.single.holes, isEmpty);
    });

    test('a touched point shows its coordinates, a second touch hides them', () {
      final spec = graph(['x^2 - 1']);
      final at = graphToBox(spec, 1, 0);
      final point = pointOfInterestAt(spec, at + const Offset(3, 2), 10)!;
      final shown = togglePin(spec, point);
      expect(shown.pins, hasLength(1));
      expect(isPinned(shown, point), isTrue);
      expect(togglePin(shown, point).pins, isEmpty);
      expect(pointOfInterestAt(spec, const Offset(5, 5), 10), isNull);
    });

    test('a surface is cut where it leaves the box or its domain, not dropped by the cell', () {
      for (final statement in ['x^2 + y^2', 'sqrt(9 - x^2 - y^2)', '1/(x y)', 'ln(x) + y']) {
        final faces = plotGraph(graph([statement], threeD: true)).faces;
        // Cells on the rim keep the part of them that is on the surface.
        expect(faces.any((f) => f.corners.length != 4), isTrue, reason: statement);
        for (final f in faces) {
          expect(f.corners.length, greaterThanOrEqualTo(3));
          expect(f.light.isFinite && f.depth.isFinite, isTrue, reason: statement);
          expect(f.corners.every((c) => c.dx.isFinite && c.dy.isFinite), isTrue, reason: statement);
        }
      }
      // Poles between the points that are sampled: nothing there breaks what is drawn.
      for (final statement in ['1/(x y)', '1/x + y', 'tan(x) + y']) {
        final spec = graph([statement], threeD: true).copyWith(xMin: -4.9, xMax: 5.1, yMin: -3.9, yMax: 4.1);
        final faces = plotGraph(spec).faces;
        expect(faces, isNotEmpty);
        for (final f in faces) {
          expect(f.corners.length, greaterThanOrEqualTo(3));
          expect(f.light.isFinite && f.depth.isFinite, isTrue, reason: statement);
          expect(f.corners.every((c) => c.dx.isFinite && c.dy.isFinite), isTrue, reason: statement);
        }
      }
      // The rim of a bowl cut by the top of the box is level: its highest corners share one height.
      final bowl = plotGraph(graph(['x^2 + y^2'], threeD: true).copyWith(yaw: 0, pitch: 0)).faces;
      final top = bowl.expand((f) => f.corners).map((c) => c.dy).reduce(math.min);
      final rim = bowl.where((f) => f.corners.length != 4).expand((f) => f.corners).where((c) => c.dy < top + 0.5);
      expect(rim.length, greaterThan(20));
      expect(rim.every((c) => (c.dy - top).abs() < 1e-6), isTrue);
    });

    test('a view of space has faces', () {
      final plot = plotGraph(graph(['z = x^2 - y^2'], threeD: true));
      expect(plot.faces, isNotEmpty);
      expect(plot.axes, hasLength(3));
      // Back to front.
      for (var k = 1; k < plot.faces.length; k++) {
        expect(plot.faces[k - 1].depth, greaterThanOrEqualTo(plot.faces[k].depth));
      }
    });
  });

  group('drawing', () {
    void draw(Construction node) {
      final recorder = PictureRecorder();
      paintGraph(Canvas(recorder), node, const Rect.fromLTWH(-10, -10, 2000, 2000));
      recorder.endRecording().dispose();
    }

    test('a graph is worked out and drawn once, however often the page repaints', () {
      final node = Construction(GeoKind.graph, graph: graph(['sin(x)/x', 'y < x', 'x^2 + y^2 = 4', 'a x']));
      draw(node);
      final plots = graphPlotCount, paints = graphPaintCount;
      for (var k = 0; k < 50; k++) {
        draw(node);
      }
      // Moved: the same spec somewhere else.
      draw(node.edit(position: const Offset(40, 40)));
      expect(graphPlotCount, plots);
      expect(graphPaintCount, paints);
    });

    test('every kind of statement paints', () {
      draw(Construction(GeoKind.graph, graph: graph([
        'f1(x) = a x^2', 'y ≥ sqrt(x)', 'x = 2', 'x^2 + y^2 ≤ 9', "f1'(x)", 'int(sin(x), 0, x)', '∑(k,1,3,x^k)/x', '((',
      ]).copyWith(
        axisNames: true,
        background: 0xFFFFF8E1,
        functions: [const GraphFunction('x^2 - 1', derivative: true, area: true, areaFrom: -1, areaTo: 1)],
      )));
      draw(Construction(GeoKind.graph, graph: graph(['z = sin(x) cos(y)', 'x + y'], threeD: true)));
    });

    test('the area under a curve is its integral', () {
      final spec = graph(const []).copyWith(functions: [const GraphFunction('x^2', area: true, areaFrom: 0, areaTo: 3)]);
      expect(plotGraph(spec).functions.single.areaValue, closeTo(9, 1e-6));
    });

    test('sliders set their parameter', () {
      final spec = graph(['a x']);
      final slider = graphSliders(spec).single;
      expect(slider.name, 'a');
      final right = slideParameter(spec, slider, slider.track.right);
      expect(right.params['a']!.value, 5);
      final middle = slideParameter(spec, slider, slider.track.center.dx);
      expect(middle.params['a']!.value, closeTo(0, 1e-9));
    });
  });

  test('everything new survives saving and loading, and hostile files are cut to size', () {
    final spec = graph(['a x']).copyWith(
      params: {'a': const GraphParam(value: 2, min: 0, max: 4)},
      axisNames: true,
      xName: 't',
      yName: 's',
      pins: const [Offset(1, 2)],
      background: 0xFF112233,
      threeD: true,
      yaw: 1,
      pitch: 0.3,
      zMin: -2,
      zMax: 6,
      holes: false,
      points: false,
      functions: [const GraphFunction('a x', derivative: true, area: true, areaFrom: -1, areaTo: 2)],
    );
    final back = GraphSpec.fromJson(spec.toJson());
    expect(back.toJson(), spec.toJson());
    final hostile = GraphSpec.fromJson({
      'functions': [
        {'expr': 'x' * 5000, 'areaFrom': double.nan},
        'no', 7,
      ],
      'params': {'a': {'value': double.infinity, 'min': 3, 'max': 1}, '': {}, 'toolong': {}},
      'pins': [[1, 'x'], [double.nan, 0], 'p'],
      'xName': 'n' * 500,
      'w': 1e30,
      'zMin': 5,
      'zMax': 5,
    });
    expect(hostile.functions.single.expression.length, 160);
    expect(hostile.params.keys, ['a']);
    expect(hostile.params['a']!.value.isFinite, isTrue);
    expect(hostile.pins, isEmpty);
    expect(hostile.xName.length, 16);
    expect(hostile.size.width, 20000);
    plotGraph(hostile);
  });
}
