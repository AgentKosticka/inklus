// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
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

  test('too few measurements ask before guessing, then keep what was written', () {
    final strokes = [..._triangle(), _mark((_a + _b) / 2 + const Offset(0, 22))];
    final shape = analyseSketch(strokes)!;
    shape.labels.single.candidates = ['6'];
    expect(buildSketchGeometry(shape, guess: false).needsGuess, isTrue);
    expect(buildSketchGeometry(shape, guess: false).geometry, isEmpty);
    final outcome = buildSketchGeometry(shape, guess: true);
    final figures = resolveGeometry(outcome.geometry);
    final sides = [
      for (var i = 0; i < figures.length; i++)
        if (outcome.geometry[i].kind == GeoKind.segment) (outcome.geometry[i], figures[i]!.v.distance),
    ];
    expect(_cm(sides.singleWhere((s) => s.$1.measure).$2), closeTo(6, 1e-6));
    // The rest keeps the sketch's proportions.
    final sketchRatio = (_b - _c).distance / (_a - _b).distance;
    final given = sides.singleWhere((s) => s.$1.measure).$2;
    expect(sides.any((s) => (s.$2 / given - sketchRatio).abs() < 0.08), isTrue);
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
      (<double?>[8, null, null], <double?>[null, null, null]),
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
    expect(solve([8, null, null], [null, null, null], guess: true).sides, [8, 10, 12]);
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
}
