// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/geometry_labels.dart';
import 'package:inklus/logic/ruler.dart';
import 'package:inklus/logic/sketch_to_geometry.dart';
import 'package:inklus/models/construction.dart';
import 'package:inklus/models/stroke.dart';

var _id = 0;
Stroke _stroke(List<Offset> points) => Stroke(
  id: 's${_id++}',
  points: [for (final p in points) StrokePoint(p.dx, p.dy, 0.5)],
  tool: ToolType.pen,
  colorValue: 0xFF000000,
  size: 2,
);

/// A hand-drawn line: not straight, not evenly paced.
Stroke _wobbly(Offset a, Offset b, {double wobble = 2.5}) {
  final normal = Offset(-(b - a).dy, (b - a).dx) / (b - a).distance;
  return _stroke([
    for (var i = 0; i <= 30; i++)
      Offset.lerp(a, b, i / 30)! + normal * (sin(i * 0.9) * wobble),
  ]);
}

/// A scribble the size of a written character, centred on [at].
Stroke _mark(Offset at, {double size = 7}) => _stroke([
  for (var i = 0; i <= 8; i++)
    at + Offset(cos(i * 0.8) * size, sin(i * 0.8) * size),
]);

const _a = Offset(100, 300), _b = Offset(400, 310), _c = Offset(180, 90);

/// A rough triangle, each side its own stroke, corners not quite meeting.
List<Stroke> _triangle() => [
  _wobbly(_a + const Offset(3, -2), _b + const Offset(-4, 3)),
  _wobbly(_b + const Offset(2, 2), _c + const Offset(3, 4)),
  _wobbly(_c + const Offset(-3, 1), _a + const Offset(-2, 4)),
];

SketchLabel _label(SketchShape shape, Offset near) => shape.labels.reduce(
  (x, y) => (x.bounds.center - near).distance < (y.bounds.center - near).distance ? x : y,
);

double _cm(double world) => world / kWorldUnitsPerCm;

void main() {
  test('a rough triangle with letters becomes three named points and three segments', () {
    final strokes = [
      ..._triangle(),
      _mark(_a + const Offset(-22, 18)),
      _mark(_b + const Offset(22, 16)),
      _mark(_c + const Offset(-6, -24)),
    ];
    final shape = analyseSketch(strokes)!;
    expect(shape.isTriangle, isTrue);
    expect(shape.labels, hasLength(3));
    _label(shape, _a).candidates = ['a', 'A'];
    _label(shape, _b).candidates = ['B'];
    _label(shape, _c).candidates = ['c'];
    final outcome = buildSketchGeometry(shape, guess: false);
    expect(outcome.needsGuess, isFalse);
    expect(outcome.consumed, hasLength(6), reason: 'the letters go with the lines');
    final points = outcome.geometry.where((n) => n.kind == GeoKind.point).toList();
    expect(points.map((n) => n.label).toSet(), {'A', 'B', 'C'});
    final named = {for (final n in points) n.label: n.position};
    expect((named['A']! - _a).distance, lessThan(12));
    expect((named['B']! - _b).distance, lessThan(12));
    expect((named['C']! - _c).distance, lessThan(12));
    expect(outcome.geometry.where((n) => n.kind == GeoKind.segment), hasLength(3));
    expect(resolveGeometry(outcome.geometry).every((f) => f != null), isTrue);
  });

  test('one stroke around the triangle and unread labels still convert; new names avoid used ones', () {
    final loop = _stroke([
      for (final (from, to) in [(_a, _b), (_b, _c), (_c, _a)])
        for (var i = 0; i < 25; i++)
          Offset.lerp(from, to, i / 25)! + Offset(sin(i * 1.3) * 2, cos(i * 1.1) * 2),
      _a + const Offset(4, -3),
    ]);
    final shape = analyseSketch([loop, _mark(_a + const Offset(-20, 20))])!;
    expect(shape.isTriangle, isTrue);
    final outcome = buildSketchGeometry(shape, guess: false, usedNames: {'A', 'B'});
    expect(outcome.consumed, [loop], reason: 'writing that was not understood stays as ink');
    expect(
      outcome.geometry.where((n) => n.kind == GeoKind.point).map((n) => n.label),
      ['C', 'D', 'E'],
    );
  });

  test('three written sides give exactly that triangle, with the lengths shown', () {
    final strokes = [
      ..._triangle(),
      _mark((_a + _b) / 2 + const Offset(0, 22)),
      _mark((_b + _c) / 2 + const Offset(26, -8)),
      _mark((_c + _a) / 2 + const Offset(-26, 0)),
    ];
    final shape = analyseSketch(strokes)!;
    _label(shape, (_a + _b) / 2).candidates = ['5'];
    _label(shape, (_b + _c) / 2).candidates = ['4cm'];
    _label(shape, (_c + _a) / 2).candidates = ['3 cm'];
    final outcome = buildSketchGeometry(shape, guess: false);
    expect(outcome.needsGuess, isFalse);
    final figures = resolveGeometry(outcome.geometry);
    final lengths = [
      for (var i = 0; i < figures.length; i++)
        if (outcome.geometry[i].kind == GeoKind.segment) _cm(figures[i]!.v.distance),
    ]..sort();
    expect(lengths[0], closeTo(3, 1e-6));
    expect(lengths[1], closeTo(4, 1e-6));
    expect(lengths[2], closeTo(5, 1e-6));
    expect(
      outcome.geometry.where((n) => n.kind == GeoKind.segment).every((n) => n.measure),
      isTrue,
    );
    // Same way up as drawn: the vertex opposite the long side stays above it.
    final top = outcome.geometry.where((n) => n.kind == GeoKind.point).map((n) => n.position.dy).reduce(min);
    final bottom = outcome.geometry.where((n) => n.kind == GeoKind.point).map((n) => n.position.dy).reduce(max);
    expect(bottom - top, greaterThan(100));
  });

  test('one written side simply resizes the triangle; two sides ask before guessing the angle', () {
    final one = analyseSketch([..._triangle(), _mark((_a + _b) / 2 + const Offset(0, 22))])!;
    one.labels.single.candidates = ['6'];
    final resized = buildSketchGeometry(one, guess: false);
    expect(resized.needsGuess, isFalse);
    final figures = resolveGeometry(resized.geometry);
    final sides = [
      for (var i = 0; i < figures.length; i++)
        if (resized.geometry[i].kind == GeoKind.segment) (resized.geometry[i], figures[i]!.v.distance),
    ];
    final given = sides.singleWhere((s) => s.$1.measure).$2;
    expect(_cm(given), closeTo(6, 1e-6));
    // The rest keeps the sketch's proportions.
    final sketchRatio = (_b - _c).distance / (_a - _b).distance;
    expect(sides.any((s) => (s.$2 / given - sketchRatio).abs() < 0.08), isTrue);

    final two = analyseSketch([
      ..._triangle(),
      _mark((_a + _b) / 2 + const Offset(0, 22)),
      _mark((_b + _c) / 2 + const Offset(26, -8)),
    ])!;
    _label(two, (_a + _b) / 2).candidates = ['6'];
    _label(two, (_b + _c) / 2).candidates = ['5'];
    expect(buildSketchGeometry(two, guess: false).needsGuess, isTrue);
    expect(buildSketchGeometry(two, guess: false).geometry, isEmpty);
    final guessed = buildSketchGeometry(two, guess: true);
    final lengths = [
      for (final (i, f) in resolveGeometry(guessed.geometry).indexed)
        if (guessed.geometry[i].measure) _cm(f!.v.distance),
    ]..sort();
    expect(lengths[0], closeTo(5, 1e-6));
    expect(lengths[1], closeTo(6, 1e-6));
  });

  test('angles in the corners: a side and two angles are enough, 60° read as 600 included', () {
    final inA = _a + const Offset(34, -14), inB = _b + const Offset(-52, -12);
    final strokes = [
      ..._triangle(),
      _mark((_a + _b) / 2 + const Offset(0, 24)),
      _mark(inA, size: 5),
      _mark(inB, size: 5),
    ];
    final shape = analyseSketch(strokes)!;
    _label(shape, (_a + _b) / 2).candidates = ['8'];
    _label(shape, inA).candidates = ['600'];
    _label(shape, inB).candidates = ['45°'];
    final outcome = buildSketchGeometry(shape, guess: false);
    expect(outcome.needsGuess, isFalse);
    expect(outcome.problem, isNull);
    final figures = resolveGeometry(outcome.geometry);
    final angles = [
      for (var i = 0; i < figures.length; i++)
        if (outcome.geometry[i].kind == GeoKind.angle) angleDegrees(figures[i]!),
    ]..sort();
    expect(angles, hasLength(2));
    expect(angles[0], closeTo(45, 1e-6));
    expect(angles[1], closeTo(60, 1e-6));
    final measured = [
      for (var i = 0; i < figures.length; i++)
        if (outcome.geometry[i].measure) _cm(figures[i]!.v.distance),
    ];
    expect(measured.single, closeTo(8, 1e-6));
  });

  test('the triangle solver covers every case and refuses impossible input', () {
    const sketch = [4.0, 5.0, 6.0];
    final sketchAngles = [
      acos((25 + 36 - 16) / 60),
      acos((16 + 36 - 25) / 48),
      acos((16 + 25 - 36) / 40),
    ];
    TriangleSolution solve(List<double?> s, List<double?> a, {bool guess = false}) => solveTriangle(
      sides: s,
      angles: [for (final x in a) x == null ? null : x * pi / 180],
      sketchSides: sketch,
      sketchAngles: sketchAngles,
      guess: guess,
    );
    expect(solve([null, null, null], [null, null, null]).sides, sketch);
    expect(solve([3, 4, 5], [null, null, null]).sides, [3, 4, 5]);
    expect(solve([1, 1, 5], [null, null, null]).impossible, isTrue);
    // Two sides and the right angle between them.
    expect(solve([null, 3, 4], [90, null, null]).sides![0], closeTo(5, 1e-9));
    // A side and two angles: equilateral.
    final equal = solve([7, null, null], [60, 60, null]).sides!;
    expect(equal.every((x) => (x - 7).abs() < 1e-9), isTrue);
    // Two sides and an angle opposite one of them (30-60-90).
    final ssa = solve([1, 2, null], [30, null, null]).sides!;
    expect(ssa[2], closeTo(sqrt(3), 1e-6));
    expect(solve([1, 5, null], [80, null, null]).impossible, isTrue);
    expect(solve([null, null, null], [100, 100, null]).impossible, isTrue);
    expect(solve([null, null, null], [60, 60, 100]).impossible, isTrue);
    // Underdetermined: asks, then follows the sketch.
    for (final (s, a) in [
      (<double?>[8, 10, null], <double?>[null, null, null]),
      (<double?>[null, null, null], <double?>[60, 60, 60]),
      (<double?>[null, null, null], <double?>[50, null, null]),
      (<double?>[9, null, null], <double?>[50, null, null]),
    ]) {
      expect(solve(s, a).needsGuess, isTrue, reason: '$s $a');
      final guessed = solve(s, a, guess: true).sides!;
      expect(guessed.every((x) => x > 0 && x.isFinite), isTrue);
      for (var k = 0; k < 3; k++) {
        if (s[k] != null) expect(guessed[k], closeTo(s[k]!, 1e-9));
      }
    }
    expect(solve([8, null, null], [null, null, null]).sides, [8, 10, 12], reason: 'one side resizes');
  });

  test('a drawn circle keeps its place and takes a written radius; a line takes a length', () {
    const centre = Offset(300, 300);
    final ring = _stroke([
      for (var i = 0; i <= 60; i++)
        centre + Offset.fromDirection(i / 60 * 2 * pi + 0.1, 80 + sin(i * 0.7) * 3),
    ]);
    final circle = analyseSketch([ring, _mark(centre + const Offset(20, 10))])!;
    expect(circle.circles.single.radius, closeTo(80, 4));
    circle.labels.single.candidates = ['2'];
    final round = buildSketchGeometry(circle, guess: false).geometry;
    expect(round.last.kind, GeoKind.circle);
    expect(round.last.radius, closeTo(2 * kWorldUnitsPerCm, 1e-9));
    expect((round.first.position - centre).distance, lessThan(5));

    final line = analyseSketch([
      _wobbly(const Offset(50, 50), const Offset(350, 60)),
      _mark(const Offset(200, 30)),
    ])!;
    line.labels.single.candidates = ['4'];
    final segment = buildSketchGeometry(line, guess: false).geometry;
    final figure = resolveGeometry(segment).last!;
    expect(_cm(figure.v.distance), closeTo(4, 1e-6));
    expect(analyseSketch([_mark(const Offset(10, 10), size: 2)]), isNull);
  });

  test('a construction turns back into outlines a pen could have drawn', () {
    const nodes = [
      Construction(GeoKind.point, position: Offset(0, 0), label: 'A'),
      Construction(GeoKind.point, position: Offset(100, 0), label: 'B'),
      Construction(GeoKind.segment, a: 0, b: 1),
      Construction(GeoKind.circle, a: 0, radius: 50),
    ];
    final outlines = geometryOutlines(nodes, {0, 1, 2, 3});
    expect(outlines, hasLength(2));
    expect(outlines[0].first, Offset.zero);
    expect(outlines[0].last, const Offset(100, 0));
    expect(outlines[1].every((p) => (p.distance - 50).abs() < 1e-9), isTrue);
  });

  /// One closed stroke through [corners], as unsteady as a hand.
  Stroke loop(List<Offset> corners) => _stroke([
    for (var k = 0; k < corners.length; k++)
      for (var i = 0; i < 24; i++)
        Offset.lerp(corners[k], corners[(k + 1) % corners.length], i / 24)! +
            Offset(sin(i * 1.3 + k) * 2.2, cos(i * 0.9 + k) * 2.2),
    corners.first + const Offset(4, -3),
  ]);

  List<Offset> pointsOf(SketchOutcome outcome) => [
    for (final n in outcome.geometry)
      if (n.kind == GeoKind.point) n.position,
  ];

  test('a square in one stroke is a square, not a circle, and takes the 4 written on two sides', () {
    const corners = [Offset(100, 100), Offset(262, 106), Offset(256, 268), Offset(96, 260)];
    final square = analyseSketch([loop(corners)])!;
    expect(square.circles, isEmpty);
    expect(square.ellipses, isEmpty);
    expect(square.polygon, hasLength(4));

    final labelled = analyseSketch([
      loop(corners),
      _mark(const Offset(180, 82)),
      _mark(const Offset(284, 186)),
    ])!;
    _label(labelled, const Offset(180, 82)).candidates = ['4'];
    _label(labelled, const Offset(284, 186)).candidates = ['4'];
    final outcome = buildSketchGeometry(labelled, guess: false);
    expect(outcome.needsGuess, isFalse);
    final p = pointsOf(outcome);
    expect(p, hasLength(4));
    for (var k = 0; k < 4; k++) {
      final side = p[(k + 1) % 4] - p[k];
      expect(_cm(side.distance), closeTo(4, 1e-6));
      // Upright, with right angles.
      expect(min(side.dx.abs(), side.dy.abs()), lessThan(1e-6));
    }
    expect(outcome.geometry.where((n) => n.kind == GeoKind.segment), hasLength(4));
    expect(outcome.geometry.where((n) => n.measure), hasLength(2));
  });

  test('a rectangle keeps its proportions with one length and takes two', () {
    const corners = [Offset(100, 100), Offset(400, 108), Offset(396, 250), Offset(98, 244)];
    final strokes = [loop(corners), _mark(const Offset(250, 80)), _mark(const Offset(424, 176))];
    final one = analyseSketch(strokes.sublist(0, 2))!;
    one.labels.single.candidates = ['6'];
    var p = pointsOf(buildSketchGeometry(one, guess: false));
    expect(_cm((p[1] - p[0]).distance), closeTo(6, 1e-6));
    expect((p[2] - p[1]).distance / (p[1] - p[0]).distance, closeTo(144 / 299, 0.03));
    expect((p[1] - p[0]).dy.abs(), lessThan(1e-6));

    final two = analyseSketch(strokes)!;
    _label(two, const Offset(250, 80)).candidates = ['6cm'];
    _label(two, const Offset(424, 176)).candidates = ['2'];
    p = pointsOf(buildSketchGeometry(two, guess: false));
    expect(_cm((p[1] - p[0]).distance), closeTo(6, 1e-6));
    expect(_cm((p[2] - p[1]).distance), closeTo(2, 1e-6));
  });

  test('round strokes: a circle stays a circle, an oval becomes an ellipse, a hexagon a hexagon', () {
    const centre = Offset(300, 300);
    Stroke round(double a, double b, double tilt) => _stroke([
      for (var i = 0; i <= 64; i++)
        () {
          final t = i / 64 * 2 * pi + 0.07;
          final x = (a + sin(i * 0.8) * 2.5) * cos(t), y = (b + cos(i * 0.6) * 2.5) * sin(t);
          return centre + Offset(x * cos(tilt) - y * sin(tilt), x * sin(tilt) + y * cos(tilt));
        }(),
    ]);
    final circle = analyseSketch([round(90, 86, 0)])!;
    expect(circle.circles, hasLength(1));
    expect(circle.vertices, isEmpty);

    final oval = analyseSketch([round(140, 70, 0.4)])!;
    expect(oval.circles, isEmpty);
    final ellipse = oval.ellipses.single;
    expect(ellipse.major, closeTo(140, 8));
    expect(ellipse.minor, closeTo(70, 6));
    expect(ellipse.tilt, closeTo(0.4, 0.06));
    final built = buildSketchGeometry(oval, guess: false).geometry;
    expect(built.last.kind, GeoKind.ellipse);
    final figure = resolveGeometry(built).last!;
    expect(figure.closed, isTrue);
    expect(figure.contains(centre), isTrue);
    expect(figure.distance(centre + Offset.fromDirection(0.4, 140)), lessThan(8));
    expect(figure.distance(centre + Offset.fromDirection(0.4 + pi / 2, 70)), lessThan(8));

    final hexagon = analyseSketch([
      loop([for (var k = 0; k < 6; k++) centre + Offset.fromDirection(k * pi / 3 + 0.05, 110 + (k.isEven ? 6 : -5))]),
      _mark(centre + Offset.fromDirection(pi / 6, 122)),
    ])!;
    expect(hexagon.circles, isEmpty);
    expect(hexagon.polygon, hasLength(6));
    hexagon.labels.single.candidates = ['3'];
    final regular = pointsOf(buildSketchGeometry(hexagon, guess: false));
    for (var k = 0; k < 6; k++) {
      expect(_cm((regular[(k + 1) % 6] - regular[k]).distance), closeTo(3, 1e-6));
    }
  });

  test('tidying leaves an irregular quadrilateral alone apart from its size', () {
    const kite = [Offset(0, 0), Offset(300, 0), Offset(220, 140), Offset(80, 140)];
    expect(tidyPolygon(kite, [null, null, null, null]), kite);
    final scaled = tidyPolygon(kite, [(kite[1] - kite[0]).distance * 2, null, null, null]);
    for (var k = 0; k < 4; k++) {
      expect((scaled[(k + 1) % 4] - scaled[k]).distance,
          closeTo((kite[(k + 1) % 4] - kite[k]).distance * 2, 1e-9));
    }
  });

  test('a right-angle mark in a corner makes that corner 90 degrees, in either notation', () {
    // A loose right triangle: the corner at A is drawn at about 80 degrees.
    const a = Offset(100, 400), b = Offset(420, 410), c = Offset(150, 120);
    List<Stroke> sides() => [
      _wobbly(a + const Offset(3, 0), b),
      _wobbly(b, c + const Offset(2, 3)),
      _wobbly(c, a + const Offset(-2, -3)),
    ];
    final up = (c - a) / (c - a).distance, along = (b - a) / (b - a).distance;

    // 1. A small square: one bent stroke from one side to the other.
    final square = _stroke([
      for (var i = 0; i <= 6; i++) a + up * 34 + along * (34.0 * i / 6),
      for (var i = 1; i <= 6; i++) a + along * 34 + up * (34.0 * (6 - i) / 6),
    ]);
    // 2. A quarter circle with a dot.
    final arc = _stroke([
      for (var i = 0; i <= 10; i++)
        a + Offset.fromDirection(along.direction + (up.direction - along.direction) * i / 10, 40),
    ]);
    final dot = _mark(a + (up + along) * 14, size: 2.5);

    for (final mark in [
      [square],
      [arc, dot],
    ]) {
      final shape = analyseSketch([...sides(), ...mark, _mark((a + b) / 2 + const Offset(0, 24))])!;
      final marked = shape.labels.where((l) => l.rightAngleAt != null).toList();
      expect(marked, hasLength(1), reason: '${mark.length} stroke mark');
      shape.labels.firstWhere((l) => l.rightAngleAt == null).candidates = ['6'];
      final outcome = buildSketchGeometry(shape, guess: true);
      expect(outcome.consumed, containsAll(mark), reason: 'the mark is replaced by the real one');
      final figures = resolveGeometry(outcome.geometry);
      final angles = [
        for (var i = 0; i < figures.length; i++)
          if (outcome.geometry[i].kind == GeoKind.angle) angleDegrees(figures[i]!),
      ];
      expect(angles.single, closeTo(90, 1e-6));
      final measured = [
        for (var i = 0; i < figures.length; i++)
          if (outcome.geometry[i].measure) _cm(figures[i]!.v.distance),
      ];
      expect(measured.single, closeTo(6, 1e-6));
    }

    // An arc without a dot only says "an angle here": it is not a right-angle mark.
    final plain = analyseSketch([...sides(), arc])!;
    expect(plain.labels.every((l) => l.rightAngleAt == null), isTrue);
  });

  test('a marked corner squares up a loosely drawn quadrilateral', () {
    // Too skewed to be taken for a rectangle on its own.
    const corners = [Offset(100, 100), Offset(400, 100), Offset(520, 300), Offset(220, 300)];
    final loose = analyseSketch([loop(corners)])!;
    final before = pointsOf(buildSketchGeometry(loose, guess: false));
    final u0 = before[1] - before[0], w0 = before[2] - before[1];
    expect((u0.dx * w0.dx + u0.dy * w0.dy).abs(), greaterThan(1000), reason: 'left as drawn');

    final along = (corners[1] - corners[0]) / (corners[1] - corners[0]).distance;
    final down = (corners[3] - corners[0]) / (corners[3] - corners[0]).distance;
    final mark = _stroke([
      for (var i = 0; i <= 6; i++) corners[0] + down * 30 + along * (30.0 * i / 6),
      for (var i = 1; i <= 6; i++) corners[0] + along * 30 + down * (30.0 * (6 - i) / 6),
    ]);
    final marked = analyseSketch([loop(corners), mark])!;
    expect(marked.labels.single.rightAngleAt, isNotNull);
    final outcome = buildSketchGeometry(marked, guess: false);
    final p = pointsOf(outcome);
    for (var k = 0; k < 4; k++) {
      final u = p[(k + 1) % 4] - p[k], w = p[(k + 2) % 4] - p[(k + 1) % 4];
      expect((u.dx * w.dx + u.dy * w.dy).abs(), lessThan(1e-6), reason: 'right angles');
    }
    expect(outcome.geometry.where((n) => n.kind == GeoKind.angle), hasLength(1));
    expect(geometryLabelText(outcome.geometry.last, resolveGeometry(outcome.geometry).last!), '',
        reason: 'a right angle shows its mark, not a number');
  });

  test('values given on the figure override what was read, and a misread one can be removed', () {
    final shape = analyseSketch([
      ..._triangle(),
      _mark((_a + _b) / 2 + const Offset(0, 22)),
      _mark((_b + _c) / 2 + const Offset(26, -8)),
    ])!;
    _label(shape, (_a + _b) / 2).candidates = ['6'];
    _label(shape, (_b + _c) / 2).candidates = ['50']; // misread: no triangle has 6, 50 and a short third side
    final first = buildSketchGeometry(shape, guess: false);
    expect(first.needsGuess, isTrue);
    expect(first.lengths.values.map(_cm).toList()..sort(), [closeTo(6, 1e-9), closeTo(50, 1e-9)]);
    final wrong = first.lengths.entries.firstWhere((e) => _cm(e.value) > 40).key;
    final other = [0, 1, 2].firstWhere((e) => !first.lengths.containsKey(e));

    // Correct the misread side and give the third: now three sides fix the triangle.
    final fixed = buildSketchGeometry(
      shape,
      guess: false,
      givenLengths: {wrong: 5 * kWorldUnitsPerCm, other: 4 * kWorldUnitsPerCm},
    );
    expect(fixed.needsGuess, isFalse);
    final sides = [
      for (final (i, f) in resolveGeometry(fixed.geometry).indexed)
        if (fixed.geometry[i].kind == GeoKind.segment) _cm(f!.v.distance),
    ]..sort();
    expect(sides[0], closeTo(4, 1e-6));
    expect(sides[1], closeTo(5, 1e-6));
    expect(sides[2], closeTo(6, 1e-6));

    // Taking the misread value away leaves one side: the sketch is simply resized.
    final cleared = buildSketchGeometry(shape, guess: false, givenLengths: {wrong: null});
    expect(cleared.needsGuess, isFalse);
    expect(cleared.lengths.keys, isNot(contains(wrong)));

    // An angle given on a corner counts like a written one.
    final withAngle = buildSketchGeometry(
      shape,
      guess: false,
      givenLengths: {wrong: 5 * kWorldUnitsPerCm},
      givenAngles: {for (var v = 0; v < 3; v++) v: v == 0 ? pi / 2 : null},
    );
    expect(withAngle.problem == null && !withAngle.needsGuess || withAngle.problem != null, isTrue);
    expect(withAngle.angles[0], closeTo(pi / 2, 1e-9));
  });
}
