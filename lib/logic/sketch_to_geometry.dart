// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui';

import '../models/construction.dart';
import '../models/stroke.dart';
import 'ruler.dart';

/// Turns a hand-drawn figure into a construction.
///
/// The work is split so that everything except handwriting recognition is plain geometry:
///
/// 1. [analyseSketch] separates the long strokes (the figure) from the small ones (what was
///    written on it), straightens the figure into vertices, edges and circles, and groups the
///    writing into labels.
/// 2. The caller reads each label ([SketchLabel.text]) with whatever recogniser the platform has.
/// 3. [buildSketchGeometry] gives names to vertices, lengths to sides and sizes to angles, and
///    builds the construction. A triangle with measurements is drawn to those measurements; when
///    they do not pin it down it reports [SketchOutcome.needsGuess] instead of inventing the rest.

/// Something written next to the figure.
class SketchLabel {
  SketchLabel(this.strokes, this.bounds);

  final List<Stroke> strokes;
  final Rect bounds;

  /// Recognised text; filled in by the caller. Several candidates may be offered, best first.
  List<String> candidates = const [];

  String get text => candidates.isEmpty ? '' : candidates.first;
}

/// The straightened figure.
class SketchShape {
  SketchShape({
    required this.vertices,
    required this.edges,
    required this.circles,
    required this.shapeStrokes,
    required this.labels,
    required this.size,
  });

  final List<Offset> vertices;
  final List<(int, int)> edges;
  final List<({Offset centre, double radius})> circles;
  final List<Stroke> shapeStrokes;
  final List<SketchLabel> labels;

  /// Diagonal of the largest stroke: the yardstick for "near".
  final double size;

  bool get isTriangle => vertices.length == 3 && edges.length == 3 && circles.isEmpty;
}

enum SketchProblem {
  /// The written measurements contradict each other (no such triangle exists).
  impossible,
}

class SketchOutcome {
  const SketchOutcome({
    this.geometry = const [],
    this.consumed = const [],
    this.needsGuess = false,
    this.problem,
  });

  /// New objects; parent indices are relative to this list.
  final List<Construction> geometry;

  /// Strokes the construction replaces: the figure and every label that was understood.
  final List<Stroke> consumed;

  /// Some measurements were given but not enough to fix the figure. Nothing was built; build
  /// again with `guess: true` to take the rest from the sketch.
  final bool needsGuess;
  final SketchProblem? problem;
}

Rect _bounds(Iterable<Offset> points) {
  var left = double.infinity, top = double.infinity;
  var right = -double.infinity, bottom = -double.infinity;
  for (final p in points) {
    left = math.min(left, p.dx);
    top = math.min(top, p.dy);
    right = math.max(right, p.dx);
    bottom = math.max(bottom, p.dy);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

double _diagonal(Rect r) => math.sqrt(r.width * r.width + r.height * r.height);

double _toSegment(Offset p, Offset a, Offset b) {
  final v = b - a;
  final length2 = v.distanceSquared;
  if (length2 < 1e-12) return (p - a).distance;
  final t = (((p - a).dx * v.dx + (p - a).dy * v.dy) / length2).clamp(0.0, 1.0);
  return (p - a - v * t).distance;
}

/// Ramer-Douglas-Peucker: the corners of a wobbly line.
List<Offset> _simplify(List<Offset> points, double tolerance) {
  if (points.length < 3) return points;
  final keep = List<bool>.filled(points.length, false);
  keep[0] = keep[points.length - 1] = true;
  final stack = [(0, points.length - 1)];
  while (stack.isNotEmpty) {
    final (first, last) = stack.removeLast();
    var worst = 0.0;
    var index = -1;
    for (var i = first + 1; i < last; i++) {
      final d = _toSegment(points[i], points[first], points[last]);
      if (d > worst) {
        worst = d;
        index = i;
      }
    }
    if (index >= 0 && worst > tolerance) {
      keep[index] = true;
      stack
        ..add((first, index))
        ..add((index, last));
    }
  }
  return [
    for (var i = 0; i < points.length; i++)
      if (keep[i]) points[i],
  ];
}

({Offset centre, double radius})? _asCircle(List<Offset> points, double diagonal) {
  if (points.length < 12) return null;
  final centre = points.reduce((a, b) => a + b) / points.length.toDouble();
  final radii = [for (final p in points) (p - centre).distance];
  final mean = radii.reduce((a, b) => a + b) / radii.length;
  if (mean < 1e-6) return null;
  var spread = 0.0;
  for (final r in radii) {
    spread += (r - mean) * (r - mean);
  }
  spread = math.sqrt(spread / radii.length) / mean;
  var length = 0.0;
  for (var i = 1; i < points.length; i++) {
    length += (points[i] - points[i - 1]).distance;
  }
  final closed = (points.first - points.last).distance < 0.6 * mean;
  final round = length > 0.8 * 2 * math.pi * mean && length < 1.4 * 2 * math.pi * mean;
  return spread < 0.13 && closed && round ? (centre: centre, radius: mean) : null;
}

/// Splits a selection into figure and writing and straightens the figure. Null when nothing in
/// it looks like a figure.
SketchShape? analyseSketch(List<Stroke> strokes) {
  final drawn = [
    for (final s in strokes)
      if (s.points.length >= 2) s,
  ];
  if (drawn.isEmpty) return null;
  final boxes = {
    for (final s in drawn) s: _bounds(s.points.map((p) => p.offset)),
  };
  final size = drawn.map((s) => _diagonal(boxes[s]!)).reduce(math.max);
  if (size < 12) return null;

  final shapeStrokes = <Stroke>[], writing = <Stroke>[];
  for (final s in drawn) {
    (_diagonal(boxes[s]!) >= 0.4 * size ? shapeStrokes : writing).add(s);
  }

  // Corners of every figure stroke.
  final corners = <Offset>[];
  final links = <(int, int)>[];
  final circles = <({Offset centre, double radius})>[];
  for (final s in shapeStrokes) {
    final points = [for (final p in s.points) p.offset];
    final diagonal = _diagonal(boxes[s]!);
    final circle = _asCircle(points, diagonal);
    if (circle != null) {
      circles.add(circle);
      continue;
    }
    var line = _simplify(points, math.max(3.0, 0.07 * diagonal));
    // Drop the hook a pen leaves at either end, and corners that barely turn.
    line = [
      for (var i = 0; i < line.length; i++)
        if (i == 0 ||
            i == line.length - 1 ||
            _turn(line[i - 1], line[i], line[i + 1]) > 0.42)
          line[i],
    ];
    if (line.length > 2 && (line[1] - line[0]).distance < 0.12 * diagonal) {
      line.removeAt(0);
    }
    if (line.length > 2 &&
        (line.last - line[line.length - 2]).distance < 0.12 * diagonal) {
      line.removeLast();
    }
    final start = corners.length;
    corners.addAll(line);
    for (var i = 0; i < line.length - 1; i++) {
      links.add((start + i, start + i + 1));
    }
  }

  // Corners that meet are one vertex.
  final near = 0.14 * size;
  final group = List<int>.generate(corners.length, (i) => i);
  int root(int i) {
    while (group[i] != i) {
      i = group[i] = group[group[i]];
    }
    return i;
  }

  for (var i = 0; i < corners.length; i++) {
    for (var j = i + 1; j < corners.length; j++) {
      if ((corners[i] - corners[j]).distance <= near) group[root(j)] = root(i);
    }
  }
  final index = <int, int>{};
  final sums = <Offset>[];
  final counts = <int>[];
  for (var i = 0; i < corners.length; i++) {
    final k = index.putIfAbsent(root(i), () {
      sums.add(Offset.zero);
      counts.add(0);
      return sums.length - 1;
    });
    sums[k] += corners[i];
    counts[k]++;
  }
  final vertices = [
    for (var k = 0; k < sums.length; k++) sums[k] / counts[k].toDouble(),
  ];
  final edges = <(int, int)>{};
  for (final (i, j) in links) {
    final a = index[root(i)]!, b = index[root(j)]!;
    if (a != b) edges.add((math.min(a, b), math.max(a, b)));
  }
  if (edges.isEmpty && circles.isEmpty) return null;

  // Writing: strokes close to each other form one label.
  final labels = <SketchLabel>[];
  if (writing.isNotEmpty) {
    final sizes = [for (final s in writing) _diagonal(boxes[s]!)]..sort();
    final gap = math.max(4.0, 0.55 * sizes[sizes.length ~/ 2]);
    final owner = List<int>.generate(writing.length, (i) => i);
    int head(int i) {
      while (owner[i] != i) {
        i = owner[i] = owner[owner[i]];
      }
      return i;
    }

    for (var i = 0; i < writing.length; i++) {
      for (var j = i + 1; j < writing.length; j++) {
        if (boxes[writing[i]]!.inflate(gap).overlaps(boxes[writing[j]]!)) {
          owner[head(j)] = head(i);
        }
      }
    }
    final grouped = <int, List<Stroke>>{};
    for (var i = 0; i < writing.length; i++) {
      grouped.putIfAbsent(head(i), () => []).add(writing[i]);
    }
    for (final members in grouped.values) {
      labels.add(
        SketchLabel(
          members,
          members.map((s) => boxes[s]!).reduce((a, b) => a.expandToInclude(b)),
        ),
      );
    }
  }

  return SketchShape(
    vertices: vertices,
    edges: edges.toList(),
    circles: circles,
    shapeStrokes: shapeStrokes,
    labels: labels,
    size: size,
  );
}

/// How sharply the path turns at [b], in radians (0 = straight on).
double _turn(Offset a, Offset b, Offset c) {
  final u = b - a, w = c - b;
  if (u.distance < 1e-9 || w.distance < 1e-9) return 0;
  var d = (w.direction - u.direction).abs();
  if (d > math.pi) d = 2 * math.pi - d;
  return d;
}

enum _Meaning { name, length, angle, number }

/// What a piece of writing says: a point name, a length in cm, an angle in degrees, or a bare
/// number whose meaning depends on where it stands.
({_Meaning meaning, String name, double value})? _read(String raw) {
  final text = raw.trim().replaceAll(',', '.').replaceAll(' ', '');
  if (text.isEmpty) return null;
  if (RegExp(r"^[A-Za-z]['′’]?$").hasMatch(text)) {
    return (meaning: _Meaning.name, name: text.toUpperCase(), value: 0);
  }
  var m = RegExp(r'^(\d+(?:\.\d+)?)(?:°|º|˚|deg|o|O)$').firstMatch(text);
  if (m != null) {
    return (meaning: _Meaning.angle, name: '', value: double.parse(m[1]!));
  }
  m = RegExp(r'^(\d+(?:\.\d+)?)(cm|mm|m)$', caseSensitive: false).firstMatch(text);
  if (m != null) {
    final unit = m[2]!.toLowerCase();
    final value = double.parse(m[1]!);
    return (
      meaning: _Meaning.length,
      name: '',
      value: unit == 'mm'
          ? value / 10
          : unit == 'm'
          ? value * 100
          : value,
    );
  }
  m = RegExp(r'^(\d+(?:\.\d+)?)$').firstMatch(text);
  if (m != null) {
    return (meaning: _Meaning.number, name: '', value: double.parse(m[1]!));
  }
  return null;
}

/// The reading of [label] that means something, preferring the recogniser's own order.
({_Meaning meaning, String name, double value})? _meaning(SketchLabel label) {
  for (final candidate in label.candidates) {
    final read = _read(candidate);
    if (read != null) return read;
  }
  return null;
}

class TriangleSolution {
  const TriangleSolution.sides(List<double> this.sides)
    : needsGuess = false,
      impossible = false;
  const TriangleSolution.needsGuess()
    : sides = null,
      needsGuess = true,
      impossible = false;
  const TriangleSolution.impossible()
    : sides = null,
      needsGuess = false,
      impossible = true;

  /// Side k lies opposite vertex k.
  final List<double>? sides;
  final bool needsGuess, impossible;
}

/// Works out the three sides of a triangle from whatever was written on it.
///
/// [sides] and [angles] (radians) are indexed by vertex: side k is opposite vertex k. Missing
/// values are null. When the given values fix the triangle (three sides, two sides and an angle,
/// one side and two angles) it is solved exactly. When they do not, the result asks for a guess
/// unless [guess] is set; then the missing values are taken from the sketch.
TriangleSolution solveTriangle({
  required List<double?> sides,
  required List<double?> angles,
  required List<double> sketchSides,
  required List<double> sketchAngles,
  required bool guess,
}) {
  final s = [...sides];
  var a = [...angles];
  final givenSides = s.whereType<double>().length;
  var givenAngles = a.whereType<double>().length;
  if (givenSides == 0 && givenAngles == 0) {
    return TriangleSolution.sides(sketchSides);
  }
  const degree = math.pi / 180;
  if (s.whereType<double>().any((x) => x <= 0) ||
      a.whereType<double>().any((x) => x <= 0 || x >= math.pi)) {
    return const TriangleSolution.impossible();
  }

  TriangleSolution bySines(List<double> all, int known, double length) => all.any((x) => x <= degree / 2)
      ? const TriangleSolution.impossible()
      : TriangleSolution.sides([
          for (var j = 0; j < 3; j++) length * math.sin(all[j]) / math.sin(all[known]),
        ]);

  if (givenAngles == 3) {
    final sum = a[0]! + a[1]! + a[2]!;
    if ((sum - math.pi).abs() > 4 * degree) return const TriangleSolution.impossible();
    a = [for (final x in a) x! * math.pi / sum];
  } else if (givenAngles == 2) {
    final missing = a.indexOf(null);
    final rest = math.pi - a.whereType<double>().reduce((x, y) => x + y);
    if (rest <= degree) return const TriangleSolution.impossible();
    a[missing] = rest;
    givenAngles = 3;
  }
  if (givenAngles == 3) {
    final all = [for (final x in a) x!];
    final known = s.indexWhere((x) => x != null);
    if (known >= 0) return bySines(all, known, s[known]!);
    if (!guess) return const TriangleSolution.needsGuess();
    return bySines(all, 0, sketchSides[0]);
  }

  if (givenSides == 3) {
    final all = [for (final x in s) x!];
    final longest = all.reduce(math.max);
    if (longest >= all[0] + all[1] + all[2] - longest - 1e-9) {
      return const TriangleSolution.impossible();
    }
    return TriangleSolution.sides(all);
  }

  if (givenAngles == 1) {
    final i = a.indexWhere((x) => x != null);
    final angle = a[i]!;
    final j = (i + 1) % 3, k = (i + 2) % 3;
    if (givenSides == 2) {
      if (s[i] == null) {
        // Two sides and the angle between them.
        final opposite = math.sqrt(
          s[j]! * s[j]! + s[k]! * s[k]! - 2 * s[j]! * s[k]! * math.cos(angle),
        );
        return TriangleSolution.sides([
          for (var n = 0; n < 3; n++) n == i ? opposite : s[n]!,
        ]);
      }
      // Two sides and an angle opposite one of them: up to two triangles fit, take the one that
      // looks like the sketch.
      final m = s[j] != null ? j : k;
      final n = m == j ? k : j;
      final sine = s[m]! * math.sin(angle) / s[i]!;
      if (sine > 1 + 1e-9) return const TriangleSolution.impossible();
      final acute = math.asin(sine.clamp(-1.0, 1.0));
      final fits = [
        for (final x in [acute, math.pi - acute])
          if (x > degree / 2 && angle + x < math.pi - degree / 2) x,
      ];
      if (fits.isEmpty) return const TriangleSolution.impossible();
      fits.sort(
        (x, y) => (x - sketchAngles[m]).abs().compareTo((y - sketchAngles[m]).abs()),
      );
      final last = math.pi - angle - fits.first;
      final result = List<double>.filled(3, 0);
      result[i] = s[i]!;
      result[m] = s[m]!;
      result[n] = s[i]! * math.sin(last) / math.sin(angle);
      return TriangleSolution.sides(result);
    }
    if (!guess) return const TriangleSolution.needsGuess();
    // One angle and at most one side: share out the remaining angle as the sketch does.
    final rest = math.pi - angle;
    final share = sketchAngles[j] / (sketchAngles[j] + sketchAngles[k]);
    final all = List<double>.filled(3, 0);
    all[i] = angle;
    all[j] = rest * share;
    all[k] = rest - all[j];
    final known = s.indexWhere((x) => x != null);
    return known >= 0
        ? bySines(all, known, s[known]!)
        : bySines(all, 0, sketchSides[0]);
  }

  // Sides only, one or two of them.
  if (!guess) return const TriangleSolution.needsGuess();
  if (givenSides == 2) {
    final i = s.indexOf(null);
    final j = (i + 1) % 3, k = (i + 2) % 3;
    final opposite = math.sqrt(
      s[j]! * s[j]! + s[k]! * s[k]! - 2 * s[j]! * s[k]! * math.cos(sketchAngles[i]),
    );
    return TriangleSolution.sides([
      for (var n = 0; n < 3; n++) n == i ? opposite : s[n]!,
    ]);
  }
  final known = s.indexWhere((x) => x != null);
  final factor = s[known]! / sketchSides[known];
  return TriangleSolution.sides([for (final x in sketchSides) x * factor]);
}

double _angleAt(Offset vertex, Offset p, Offset q) {
  final u = p - vertex, w = q - vertex;
  if (u.distance < 1e-9 || w.distance < 1e-9) return 0;
  return math.acos(
    ((u.dx * w.dx + u.dy * w.dy) / (u.distance * w.distance)).clamp(-1.0, 1.0),
  );
}

/// Builds the construction for [shape] once its labels have been read.
SketchOutcome buildSketchGeometry(
  SketchShape shape, {
  required bool guess,
  Set<String> usedNames = const {},
  GeoStyle style = const GeoStyle(),
}) {
  final points = [...shape.vertices];
  final centroid = points.isEmpty
      ? Offset.zero
      : points.reduce((a, b) => a + b) / points.length.toDouble();
  final hull = points.isEmpty ? Rect.zero : _bounds(points);

  // What each label means and what it belongs to.
  final names = <int, String>{};
  final lengths = <int, double>{}; // edge index -> world units
  final sizes = <int, double>{}; // vertex index -> radians
  final radii = <int, double>{}; // circle index -> world units
  final understood = <SketchLabel>{};
  final angleLabels = <SketchLabel>{};

  final readings = [
    for (final label in shape.labels)
      if (_meaning(label) case final read?) (label: label, read: read),
  ];
  // Names: nearest vertex first, each vertex and each label once.
  final pairs = [
    for (final r in readings)
      if (r.read.meaning == _Meaning.name)
        for (var v = 0; v < points.length; v++)
          (label: r.label, name: r.read.name, vertex: v, distance: (r.label.bounds.center - points[v]).distance),
  ]..sort((x, y) => x.distance.compareTo(y.distance));
  for (final pair in pairs) {
    if (pair.distance > 0.5 * shape.size ||
        names.containsKey(pair.vertex) ||
        understood.contains(pair.label) ||
        names.containsValue(pair.name)) {
      continue;
    }
    names[pair.vertex] = pair.name;
    understood.add(pair.label);
  }

  int degree(int v) => shape.edges.where((e) => e.$1 == v || e.$2 == v).length;
  for (final r in readings) {
    if (r.read.meaning == _Meaning.name) continue;
    final at = r.label.bounds.center;
    int? nearestEdge, nearestVertex;
    var edgeDistance = double.infinity, middleDistance = double.infinity;
    for (var e = 0; e < shape.edges.length; e++) {
      final (i, j) = shape.edges[e];
      final d = _toSegment(at, points[i], points[j]);
      if (d < edgeDistance) {
        edgeDistance = d;
        nearestEdge = e;
        middleDistance = (at - (points[i] + points[j]) / 2).distance;
      }
    }
    var vertexDistance = double.infinity;
    for (var v = 0; v < points.length; v++) {
      if (degree(v) < 2) continue;
      final d = (at - points[v]).distance;
      if (d < vertexDistance) {
        vertexDistance = d;
        nearestVertex = v;
      }
    }
    var meaning = r.read.meaning;
    var value = r.read.value;
    if (meaning == _Meaning.number) {
      // A bare number tucked into a corner is an angle; beside a side it is a length.
      final inCorner =
          nearestVertex != null &&
          hull.inflate(1).contains(at) &&
          vertexDistance < 0.6 * middleDistance;
      meaning = inCorner ? _Meaning.angle : _Meaning.length;
      // "60°" is often read as "600": no angle of a figure reaches 180.
      if (inCorner && value >= 180 && r.label.text.trim().endsWith('0')) {
        value = (value / 10).floorToDouble();
      }
    }
    if (meaning == _Meaning.angle) {
      if (nearestVertex == null ||
          vertexDistance > 0.5 * shape.size ||
          sizes.containsKey(nearestVertex) ||
          value <= 0 ||
          value >= 180) {
        continue;
      }
      sizes[nearestVertex] = value * math.pi / 180;
      understood.add(r.label);
      angleLabels.add(r.label);
      continue;
    }
    // A length: the nearest side, or the circle it stands in or next to.
    int? circle;
    var circleDistance = double.infinity;
    for (var k = 0; k < shape.circles.length; k++) {
      final c = shape.circles[k];
      final d = math.max(0.0, (at - c.centre).distance - c.radius);
      if (d < circleDistance) {
        circleDistance = d;
        circle = k;
      }
    }
    if (value <= 0) continue;
    if (nearestEdge != null &&
        edgeDistance <= 0.35 * shape.size &&
        edgeDistance <= circleDistance &&
        !lengths.containsKey(nearestEdge)) {
      lengths[nearestEdge] = value * kWorldUnitsPerCm;
      understood.add(r.label);
    } else if (circle != null &&
        circleDistance <= 0.35 * shape.size &&
        !radii.containsKey(circle)) {
      radii[circle] = value * kWorldUnitsPerCm;
      understood.add(r.label);
    }
  }

  if (shape.isTriangle) {
    // Side k is the edge that does not touch vertex k.
    int edgeOpposite(int v) =>
        shape.edges.indexWhere((e) => e.$1 != v && e.$2 != v);
    final sketchSides = [
      (points[1] - points[2]).distance,
      (points[0] - points[2]).distance,
      (points[0] - points[1]).distance,
    ];
    final sketchAngles = [
      _angleAt(points[0], points[1], points[2]),
      _angleAt(points[1], points[0], points[2]),
      _angleAt(points[2], points[0], points[1]),
    ];
    final solution = solveTriangle(
      sides: [for (var v = 0; v < 3; v++) lengths[edgeOpposite(v)]],
      angles: [for (var v = 0; v < 3; v++) sizes[v]],
      sketchSides: sketchSides,
      sketchAngles: sketchAngles,
      guess: guess,
    );
    if (solution.impossible) {
      return const SketchOutcome(problem: SketchProblem.impossible);
    }
    if (solution.needsGuess) return const SketchOutcome(needsGuess: true);
    final s = solution.sides!;
    // Keep the first side's direction and the side of it the third vertex was drawn on.
    final along = (points[1] - points[0]) / sketchSides[2];
    final u = points[1] - points[0], w = points[2] - points[0];
    final side = (u.dx * w.dy - u.dy * w.dx) < 0 ? -1.0 : 1.0;
    final corner = math.acos(
      ((s[1] * s[1] + s[2] * s[2] - s[0] * s[0]) / (2 * s[1] * s[2])).clamp(-1.0, 1.0),
    );
    final placed = [
      Offset.zero,
      along * s[2],
      Offset.fromDirection(along.direction + side * corner, s[1]),
    ];
    final shift = centroid - placed.reduce((a, b) => a + b) / 3;
    for (var v = 0; v < 3; v++) {
      points[v] = placed[v] + shift;
    }
  } else {
    // Any other figure keeps its drawn shape; a length moves the loose end of its line.
    lengths.forEach((e, length) {
      final (i, j) = shape.edges[e];
      final loose = degree(j) == 1
          ? j
          : degree(i) == 1
          ? i
          : -1;
      if (loose < 0) return;
      final fixed = loose == j ? i : j;
      final v = points[loose] - points[fixed];
      if (v.distance > 1e-9) points[loose] = points[fixed] + v / v.distance * length;
    });
    // Angles written on other figures are not acted on, so their ink stays.
    understood.removeAll(angleLabels);
    sizes.clear();
  }

  final used = {...usedNames, ...names.values};
  String fresh() {
    final name = nextPointName(used);
    used.add(name);
    return name;
  }

  final geometry = <Construction>[
    for (var v = 0; v < points.length; v++)
      Construction(
        GeoKind.point,
        style: style,
        position: points[v],
        label: names[v] ?? fresh(),
      ),
    for (var e = 0; e < shape.edges.length; e++)
      Construction(
        GeoKind.segment,
        style: style,
        a: shape.edges[e].$1,
        b: shape.edges[e].$2,
        measure: lengths.containsKey(e),
      ),
  ];
  for (final v in sizes.keys) {
    final others = [0, 1, 2]..remove(v);
    geometry.add(
      Construction(GeoKind.angle, style: style, a: others[0], b: v, c: others[1]),
    );
  }
  for (var k = 0; k < shape.circles.length; k++) {
    final circle = shape.circles[k];
    geometry.add(
      Construction(
        GeoKind.point,
        style: style,
        position: circle.centre,
        label: fresh(),
      ),
    );
    geometry.add(
      Construction(
        GeoKind.circle,
        style: style,
        a: geometry.length - 1,
        radius: radii[k] ?? circle.radius,
        measure: radii.containsKey(k),
      ),
    );
  }

  return SketchOutcome(
    geometry: geometry,
    consumed: [
      ...shape.shapeStrokes,
      for (final label in understood) ...label.strokes,
    ],
  );
}

/// The reverse: the outline of each figure as points a pen could have drawn.
List<List<Offset>> geometryOutlines(
  List<Construction> nodes,
  Set<int> selected,
) {
  final figures = resolveGeometry(nodes);
  final outlines = <List<Offset>>[];
  // Unbounded lines are cut a little beyond the points of the selection.
  final anchor = [
    for (final i in selected)
      if (figures[i] case final f? when f.point) f.p,
  ];
  final reach = anchor.isEmpty ? 200.0 : math.max(60.0, _diagonal(_bounds(anchor)) * 0.25);
  for (final i in selected.toList()..sort()) {
    final f = figures[i];
    if (f == null || f.point) continue;
    if (f.line) {
      final unit = f.v / f.v.distance;
      final from = f.boundedStart ? f.p : f.p - unit * reach;
      final to = f.boundedEnd ? f.p + f.v : f.p + f.v + unit * reach;
      outlines.add([
        for (var k = 0; k <= 16; k++) Offset.lerp(from, to, k / 16)!,
      ]);
    } else if (f.kind == GeoKind.circle || f.arc) {
      final sweep = f.arc ? f.sweep : 2 * math.pi;
      final start = f.arc ? f.v.direction : 0.0;
      final steps = math.max(8, (sweep.abs() * 12).ceil());
      outlines.add([
        for (var k = 0; k <= steps; k++)
          f.p + Offset.fromDirection(start + sweep * k / steps, f.v.distance),
      ]);
    } else {
      final corners = f.polygonVertices(nodes[i].sides).toList();
      outlines.add([
        for (var k = 0; k < corners.length; k++)
          for (var t = 0; t < 8; t++)
            Offset.lerp(corners[k], corners[(k + 1) % corners.length], t / 8)!,
        corners.first,
      ]);
    }
  }
  return outlines;
}
