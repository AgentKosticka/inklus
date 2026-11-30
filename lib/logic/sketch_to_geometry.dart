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

  /// Set when this is not writing but a right-angle mark in the corner at that vertex: a small
  /// square, or a quarter circle with a dot. Such a label needs no reading.
  int? rightAngleAt;

  String get text => candidates.isEmpty ? '' : candidates.first;
}

/// The straightened figure.
class SketchShape {
  SketchShape({
    required this.vertices,
    required this.edges,
    required this.circles,
    this.ellipses = const [],
    required this.shapeStrokes,
    required this.labels,
    required this.size,
    required this.color,
  });

  /// The pen colour most of the figure was drawn in (opaque ARGB): the colour of the construction.
  final int color;

  final List<Offset> vertices;
  final List<(int, int)> edges;
  final List<({Offset centre, double radius})> circles;
  final List<SketchEllipse> ellipses;
  final List<Stroke> shapeStrokes;
  final List<SketchLabel> labels;

  /// Diagonal of the largest stroke: the yardstick for "near".
  final double size;

  bool get isTriangle => polygon?.length == 3;

  /// The corners in drawing order when the lines form one closed polygon, else null.
  List<int>? get polygon {
    if (vertices.length < 3 || edges.length != vertices.length) return null;
    final next = <int, List<int>>{};
    for (final (a, b) in edges) {
      next.putIfAbsent(a, () => []).add(b);
      next.putIfAbsent(b, () => []).add(a);
    }
    if (next.length != vertices.length || next.values.any((n) => n.length != 2)) {
      return null;
    }
    final order = [0];
    var previous = -1;
    while (true) {
      final here = order.last;
      final step = next[here]!.firstWhere((n) => n != previous, orElse: () => -1);
      if (step < 0) return null;
      if (step == 0) break;
      if (order.contains(step)) return null;
      previous = here;
      order.add(step);
    }
    return order.length == vertices.length ? order : null;
  }
}

/// A drawn oval: centre, half axes and the direction of the long one.
typedef SketchEllipse = ({Offset centre, double major, double minor, double tilt});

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
    this.lengths = const {},
    this.angles = const {},
  });

  /// What was understood, whether or not the figure could be built: the length of each side
  /// (edge index to world units) and the size of each corner (vertex index to radians). A dialog
  /// can show these on the figure and let the user correct or complete them.
  final Map<int, double> lengths;
  final Map<int, double> angles;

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

/// [count] points spread evenly along the path, so a slow stretch of the pen weighs no more than
/// a fast one.
List<Offset> _resample(List<Offset> points, int count) {
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    total += (points[i] - points[i - 1]).distance;
  }
  if (total < 1e-9) return [points.first];
  final result = <Offset>[points.first];
  final step = total / count;
  var walked = 0.0, wanted = step;
  for (var i = 1; i < points.length && result.length < count; i++) {
    final length = (points[i] - points[i - 1]).distance;
    while (length > 0 && walked + length >= wanted && result.length < count) {
      result.add(Offset.lerp(points[i - 1], points[i], (wanted - walked) / length)!);
      wanted += step;
    }
    walked += length;
  }
  return result;
}

double _pathLength(List<Offset> points) {
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    total += (points[i] - points[i - 1]).distance;
  }
  return total;
}

/// The corners of a closed outline: at most a handful, each a real turn.
List<Offset> _closedCorners(List<Offset> points, double diagonal) {
  var line = _simplify(points, math.max(3.0, 0.06 * diagonal));
  if (line.length > 1 && (line.first - line.last).distance < 0.2 * diagonal) {
    line = line.sublist(0, line.length - 1);
  }
  // Corners that sit almost on top of each other are one corner.
  var merged = true;
  while (merged && line.length > 3) {
    merged = false;
    for (var i = 0; i < line.length; i++) {
      final j = (i + 1) % line.length;
      if ((line[i] - line[j]).distance < 0.15 * diagonal) {
        line[i] = (line[i] + line[j]) / 2;
        line.removeAt(j);
        merged = true;
        break;
      }
    }
  }
  // And a corner must turn: points along a side are not corners.
  var straightened = true;
  while (straightened && line.length > 3) {
    straightened = false;
    for (var i = 0; i < line.length; i++) {
      final before = line[(i - 1 + line.length) % line.length];
      final after = line[(i + 1) % line.length];
      if (_turn(before, line[i], after) < 0.45) {
        line.removeAt(i);
        straightened = true;
        break;
      }
    }
  }
  return line;
}

double _toOutline(Offset p, List<Offset> corners) {
  var nearest = double.infinity;
  for (var i = 0; i < corners.length; i++) {
    nearest = math.min(nearest, _toSegment(p, corners[i], corners[(i + 1) % corners.length]));
  }
  return nearest;
}

/// What a closed stroke is: a polygon with three to six corners, a circle or an ellipse. Each
/// candidate is laid over the stroke and the one that follows the pen most closely wins.
({List<Offset>? corners, ({Offset centre, double radius})? circle, SketchEllipse? ellipse}) _closedShape(
  List<Offset> points,
  double diagonal,
) {
  final even = _resample(points, 72);
  final centre = even.reduce((a, b) => a + b) / even.length.toDouble();

  // Ellipse through the spread of the points along their two main directions.
  var xx = 0.0, yy = 0.0, xy = 0.0;
  for (final p in even) {
    final d = p - centre;
    xx += d.dx * d.dx;
    yy += d.dy * d.dy;
    xy += d.dx * d.dy;
  }
  xx /= even.length;
  yy /= even.length;
  xy /= even.length;
  // The spread gives the direction of the long axis; the half axes are measured along it and
  // across it, which holds however unevenly the pen moved.
  final tilt = 0.5 * math.atan2(2 * xy, xx - yy);
  final cosT = math.cos(tilt), sinT = math.sin(tilt);
  var alongMin = double.infinity, alongMax = -double.infinity;
  var acrossMin = double.infinity, acrossMax = -double.infinity;
  for (final p in even) {
    final d = p - centre;
    final along = d.dx * cosT + d.dy * sinT, across = -d.dx * sinT + d.dy * cosT;
    alongMin = math.min(alongMin, along);
    alongMax = math.max(alongMax, along);
    acrossMin = math.min(acrossMin, across);
    acrossMax = math.max(acrossMax, across);
  }
  final major = math.max((alongMax - alongMin) / 2, 1e-6);
  final minor = math.max((acrossMax - acrossMin) / 2, 1e-6);
  final ovalCentre = centre +
      Offset(cosT, sinT) * ((alongMax + alongMin) / 2) +
      Offset(-sinT, cosT) * ((acrossMax + acrossMin) / 2);
  var ovalError = 0.0, roundError = 0.0;
  final radius = even.map((p) => (p - centre).distance).reduce((a, b) => a + b) / even.length;
  for (final p in even) {
    final d = p - centre;
    final o = p - ovalCentre;
    final along = o.dx * cosT + o.dy * sinT, across = -o.dx * sinT + o.dy * cosT;
    final rho = math.sqrt(
      (along / major) * (along / major) + (across / minor) * (across / minor),
    );
    ovalError += (rho - 1).abs() * (major + minor) / 2;
    roundError += (d.distance - radius).abs();
  }
  ovalError /= even.length;
  roundError /= even.length;

  final corners = _closedCorners(points, diagonal);
  if (corners.length >= 3 && corners.length <= 6) {
    var cornerError = 0.0;
    for (final p in even) {
      cornerError += _toOutline(p, corners);
    }
    cornerError /= even.length;
    // Straight sides fit a polygon far better than any oval; a drawn circle fits its own
    // six-cornered approximation only about as well as the circle, so it stays round.
    if (cornerError < 0.75 * math.min(ovalError, roundError)) {
      return (corners: corners, circle: null, ellipse: null);
    }
  }
  if (minor / major >= 0.82) {
    return (corners: null, circle: (centre: centre, radius: radius), ellipse: null);
  }
  return (
    corners: null,
    circle: null,
    ellipse: (centre: ovalCentre, major: major, minor: minor, tilt: tilt),
  );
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
  final ellipses = <SketchEllipse>[];
  for (final s in shapeStrokes) {
    final points = [for (final p in s.points) p.offset];
    final diagonal = _diagonal(boxes[s]!);
    final start = corners.length;
    // A stroke that comes back to where it began encloses something.
    final closed =
        points.length >= 8 &&
        (points.first - points.last).distance < 0.22 * diagonal &&
        _pathLength(points) > 1.7 * diagonal;
    if (closed) {
      final shape = _closedShape(points, diagonal);
      if (shape.circle case final circle?) {
        circles.add(circle);
      } else if (shape.ellipse case final ellipse?) {
        ellipses.add(ellipse);
      } else {
        final ring = shape.corners!;
        corners.addAll(ring);
        for (var i = 0; i < ring.length; i++) {
          links.add((start + i, start + (i + 1) % ring.length));
        }
      }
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
  if (edges.isEmpty && circles.isEmpty && ellipses.isEmpty) return null;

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

  for (final label in labels) {
    label.rightAngleAt = _rightAngleCorner(label, vertices, edges.toList());
  }

  return SketchShape(
    vertices: vertices,
    edges: edges.toList(),
    circles: circles,
    ellipses: ellipses,
    shapeStrokes: shapeStrokes,
    labels: labels,
    size: size,
    color: _mainColour(shapeStrokes),
  );
}

/// The vertex whose corner [label] marks as a right angle, if it is such a mark.
///
/// Two conventions are understood: a small square (drawn as one bent stroke or two short ones)
/// and a quarter circle with a dot in it. Either way the mark runs from one side of the corner
/// to the other; an arc without a dot only says "an angle" and is left alone.
int? _rightAngleCorner(SketchLabel label, List<Offset> vertices, List<(int, int)> edges) {
  final mark = _diagonal(label.bounds);
  if (mark < 3 || label.strokes.isEmpty) return null;
  final lines = [
    for (final s in label.strokes) [for (final p in s.points) p.offset],
  ]..sort((a, b) => _pathLength(b).compareTo(_pathLength(a)));
  var main = lines.first;
  final rest = lines.sublist(1);
  // A square drawn as two short strokes that meet: read them as one bent stroke.
  if (rest.isNotEmpty && _pathLength(rest.first) > 0.45 * _pathLength(main)) {
    final other = rest.first;
    final joins = [
      (main.reversed.toList(), other, (main.first - other.first).distance),
      (main.reversed.toList(), other.reversed.toList(), (main.first - other.last).distance),
      (main, other, (main.last - other.first).distance),
      (main, other.reversed.toList(), (main.last - other.last).distance),
    ]..sort((a, b) => a.$3.compareTo(b.$3));
    if (joins.first.$3 < 0.45 * mark) {
      main = [...joins.first.$1, ...joins.first.$2];
      rest.removeAt(0);
    }
  }
  for (var v = 0; v < vertices.length; v++) {
    final arms = [
      for (final (a, b) in edges)
        if (a == v) b else if (b == v) a,
    ];
    if (arms.length != 2) continue;
    final corner = vertices[v], q = vertices[arms[0]], r = vertices[arms[1]];
    final shortest = math.min((q - corner).distance, (r - corner).distance);
    final away = (label.bounds.center - corner).distance;
    if (mark > 0.45 * shortest || away > 0.5 * shortest) continue;
    // The mark spans the corner: one end on each side.
    final reach = 0.4 * mark + 2;
    final first = main.first, last = main.last;
    final spans =
        (_toSegment(first, corner, q) < reach && _toSegment(last, corner, r) < reach) ||
        (_toSegment(first, corner, r) < reach && _toSegment(last, corner, q) < reach);
    if (!spans) continue;
    final bends = _simplify(main, math.max(1.5, 0.2 * mark));
    final square =
        bends.length == 3 &&
        _turn(bends[0], bends[1], bends[2]) > 0.85 &&
        _turn(bends[0], bends[1], bends[2]) < 2.3;
    final size = (first - corner).distance;
    final dotted = rest.any(
      (dot) =>
          _diagonal(_bounds(dot)) < 0.4 * mark &&
          (_bounds(dot).center - corner).distance < size * 1.05,
    );
    if (square || dotted) return v;
  }
  return null;
}

/// Tidies a hand-drawn polygon and fits it to the lengths written on it.
///
/// [corners] are in drawing order and `lengths[k]` belongs to the side from corner k to k + 1.
/// A four-sided figure with right-looking corners becomes a true rectangle (a square when its
/// sides look equal); five or six similar sides become a regular polygon. Written lengths then
/// set the sizes; one length alone simply resizes the whole figure.
List<Offset> tidyPolygon(
  List<Offset> corners,
  List<double?> lengths, {
  bool markedRight = false,
}) {
  final n = corners.length;
  final centre = corners.reduce((a, b) => a + b) / n.toDouble();
  Offset side(int k) => corners[(k + 1) % n] - corners[k];
  final sideLengths = [for (var k = 0; k < n; k++) side(k).distance];
  final angles = [
    for (var k = 0; k < n; k++)
      _angleAt(corners[k], corners[(k - 1 + n) % n], corners[(k + 1) % n]),
  ];
  final turn = [
    for (var k = 0; k < n; k++)
      side(k).dx * side((k + 1) % n).dy - side(k).dy * side((k + 1) % n).dx,
  ].reduce((a, b) => a + b);
  final way = turn < 0 ? -1.0 : 1.0;
  const degree = math.pi / 180;

  // A right-angle mark says the figure is meant to be square-cornered even if drawn loosely.
  final slack = (markedRight ? 38 : 24) * degree;
  if (n == 4 && angles.every((a) => (a - math.pi / 2).abs() < slack)) {
    // The direction of one pair of sides, upright if it nearly is.
    final across = side(0) / sideLengths[0] - side(2) / sideLengths[2];
    var tilt = across.direction;
    final off = tilt - (tilt / (math.pi / 2)).round() * (math.pi / 2);
    if (off.abs() < 9 * degree) tilt -= off;
    var width = (sideLengths[0] + sideLengths[2]) / 2;
    var height = (sideLengths[1] + sideLengths[3]) / 2;
    final square = (width - height).abs() / math.max(width, height) < 0.2;
    if (square) width = height = (width + height) / 2;
    final wide = lengths[0] ?? lengths[2], high = lengths[1] ?? lengths[3];
    if (wide != null && high != null) {
      width = wide;
      height = high;
    } else if (wide != null || high != null) {
      // One length: a square takes it on every side, a rectangle keeps its proportions.
      final factor = wide != null ? wide / width : high! / height;
      width *= factor;
      height *= factor;
    }
    final u = Offset.fromDirection(tilt), v = Offset(-u.dy, u.dx) * way;
    final first = centre - u * (width / 2) - v * (height / 2);
    return [first, first + u * width, first + u * width + v * height, first + v * height];
  }

  final mean = sideLengths.reduce((a, b) => a + b) / n;
  final inner = (n - 2) * math.pi / n;
  final regular =
      n >= 5 &&
      sideLengths.every((l) => (l - mean).abs() < 0.28 * mean) &&
      angles.every((a) => (a - inner).abs() < 24 * degree);
  final given = [
    for (var k = 0; k < n; k++)
      if (lengths[k] case final l?) l / sideLengths[k],
  ];
  if (regular) {
    final written = lengths.whereType<double>();
    final length = written.isEmpty ? mean : written.reduce((a, b) => a + b) / written.length;
    final radius = length / (2 * math.sin(math.pi / n));
    final start = (corners[0] - centre).direction;
    return [
      for (var k = 0; k < n; k++)
        centre + Offset.fromDirection(start + way * 2 * math.pi * k / n, radius),
    ];
  }
  if (given.isEmpty) return corners;
  final factor = given.reduce((a, b) => a + b) / given.length;
  return [for (final c in corners) centre + (c - centre) * factor];
}

int _mainColour(List<Stroke> strokes) {
  final lengths = <int, double>{};
  for (final s in strokes) {
    var length = 0.0;
    for (var i = 1; i < s.points.length; i++) {
      length += (s.points[i].offset - s.points[i - 1].offset).distance;
    }
    final colour = s.colorValue | 0xFF000000;
    lengths[colour] = (lengths[colour] ?? 0) + length;
  }
  return lengths.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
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

  // One side alone says how big the triangle is, not what shape: the sketch is simply resized.
  if (givenSides == 1) {
    final known = s.indexWhere((x) => x != null);
    final factor = s[known]! / sketchSides[known];
    return TriangleSolution.sides([for (final x in sketchSides) x * factor]);
  }
  // Two sides leave the angle between them open.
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
  return const TriangleSolution.impossible();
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
  Map<int, double?> givenLengths = const {},
  Map<int, double?> givenAngles = const {},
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
  final markedCorners = <(int, int, int)>[];

  // Corners marked as right angles need no reading.
  final rightAngles = <int>{};
  for (final label in shape.labels) {
    if (label.rightAngleAt case final v? when !sizes.containsKey(v)) {
      sizes[v] = math.pi / 2;
      rightAngles.add(v);
      understood.add(label);
    }
  }
  final readings = [
    for (final label in shape.labels)
      if (label.rightAngleAt == null)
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

  // What the user typed on the figure wins over what was read from the handwriting; a null
  // takes a misread value away.
  givenLengths.forEach((e, v) => v == null ? lengths.remove(e) : lengths[e] = v);
  givenAngles.forEach((v, a) => a == null ? sizes.remove(v) : sizes[v] = a);
  final readLengths = {...lengths}, readAngles = {...sizes};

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
      return SketchOutcome(
        problem: SketchProblem.impossible,
        lengths: readLengths,
        angles: readAngles,
      );
    }
    if (solution.needsGuess) {
      return SketchOutcome(needsGuess: true, lengths: readLengths, angles: readAngles);
    }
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
  } else if (shape.polygon case final ring?) {
    int edgeBetween(int i, int j) => shape.edges.indexWhere(
      (e) => (e.$1 == i && e.$2 == j) || (e.$1 == j && e.$2 == i),
    );
    final tidy = tidyPolygon(
      [for (final v in ring) points[v]],
      [
        for (var k = 0; k < ring.length; k++)
          lengths[edgeBetween(ring[k], ring[(k + 1) % ring.length])],
      ],
      markedRight: rightAngles.isNotEmpty,
    );
    for (var k = 0; k < ring.length; k++) {
      points[ring[k]] = tidy[k];
    }
    // Angles written on other figures are not acted on, so their ink stays; right-angle marks
    // are kept as marks.
    understood.removeAll(angleLabels);
    sizes.removeWhere((v, _) => !rightAngles.contains(v));
    for (final v in rightAngles) {
      final k = ring.indexOf(v);
      markedCorners.add((
        ring[(k - 1 + ring.length) % ring.length],
        v,
        ring[(k + 1) % ring.length],
      ));
    }
    sizes.clear();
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
    // Angles written on other figures are not acted on, so their ink stays; a marked corner
    // keeps its mark.
    understood.removeAll(angleLabels);
    for (final v in rightAngles) {
      final arms = [
        for (final (a, b) in shape.edges)
          if (a == v) b else if (b == v) a,
      ];
      if (arms.length == 2) markedCorners.add((arms[0], v, arms[1]));
    }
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
  for (final (before, v, after) in markedCorners) {
    geometry.add(Construction(GeoKind.angle, style: style, a: before, b: v, c: after));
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

  for (final oval in shape.ellipses) {
    // Two foci and a point on the curve, as the ellipse tool builds it.
    final along = Offset.fromDirection(oval.tilt);
    final focal = math.sqrt(
      math.max(0.0, oval.major * oval.major - oval.minor * oval.minor),
    );
    final first = geometry.length;
    for (final at in [
      oval.centre - along * focal,
      oval.centre + along * focal,
      oval.centre + along * oval.major,
    ]) {
      geometry.add(
        Construction(GeoKind.point, style: style, position: at, label: fresh()),
      );
    }
    geometry.add(
      Construction(GeoKind.ellipse, style: style, a: first, b: first + 1, c: first + 2),
    );
  }

  return SketchOutcome(
    lengths: readLengths,
    angles: readAngles,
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
    if (f == null || f.point || f.kind == GeoKind.graph) continue;
    if (f.line) {
      final unit = f.v / f.v.distance;
      final from = f.lo.isFinite ? f.p + f.v * f.lo : f.p - unit * reach;
      final to = f.hi.isFinite ? f.p + f.v * f.hi : f.p + f.v + unit * reach;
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
    } else if (f.kind == GeoKind.ellipse) {
      outlines.add([...f.outline, f.outline.first]);
    } else if (f.kind != GeoKind.region) {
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
