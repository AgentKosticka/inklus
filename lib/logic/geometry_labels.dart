// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui';

import '../models/construction.dart';
import 'ruler.dart';

String _trim(double value, int digits) =>
    value.toStringAsFixed(digits).replaceFirst(RegExp(r'\.?0+$'), '');

/// Length in the ruler's centimetres, as short as it can be written ("3", "2.5", "4.25").
String formatCm(double world) => '${_trim(world / kWorldUnitsPerCm, 2)} cm';

/// An angle figure of 90° (to within a twentieth of a degree).
bool isRightAngle(GeoFigure figure) =>
    figure.kind == GeoKind.angle && (angleDegrees(figure) - 90).abs() < 0.05;

/// What is written next to an object: its name, its size when it is measured, or both.
String geometryLabelText(Construction node, GeoFigure figure) {
  String? size;
  if (node.kind == GeoKind.angle) {
    // A right angle is shown by its mark (a dot in the arc), not by a number.
    size = isRightAngle(figure) ? null : '${_trim(angleDegrees(figure), 1)}°';
  } else if (node.measure) {
    if (figure.kind == GeoKind.circle) {
      size = 'r = ${formatCm(figure.v.distance)}';
    } else if (figure.kind == GeoKind.segment) {
      size = formatCm(figure.v.distance);
    }
  }
  if (size == null) return node.label;
  return node.label.isEmpty ? size : '${node.label} = $size';
}

/// Clearance between an object and its label, in world units.
const double _gap = 6;

/// Above this much work the layout falls back to the first candidate of every label.
const int _budget = 60000;

/// Picks, for every named object, the spot next to it that collides least with the rest of the
/// construction. Returns the top-left corner of each label in world coordinates (null = no label).
///
/// The result only depends on the geometry, so it follows a point while it is dragged and moves
/// out of the way when a new line would run through the name.
List<Offset?> layoutGeometryLabels(
  List<Construction> nodes,
  List<GeoFigure?> figures,
  List<Size?> sizes,
) {
  final result = List<Offset?>.filled(nodes.length, null);
  final placed = <Rect>[];
  var labelled = 0;
  for (var i = 0; i < nodes.length; i++) {
    if (figures[i] != null && sizes[i] != null) labelled++;
  }
  final cheap = labelled * nodes.length * 8 > _budget;

  // Points first: their names have the least freedom, so they get the first pick.
  final order = [
    for (var i = 0; i < nodes.length; i++)
      if (figures[i] != null && sizes[i] != null && figures[i]!.point) i,
    for (var i = 0; i < nodes.length; i++)
      if (figures[i] != null && sizes[i] != null && !figures[i]!.point) i,
  ];
  for (final i in order) {
    final candidates = _candidates(nodes[i], figures[i]!, sizes[i]!);
    var best = candidates.first;
    if (!cheap) {
      var bestScore = double.infinity;
      for (var k = 0; k < candidates.length; k++) {
        final score =
            _score(candidates[k], i, nodes, figures, placed) + k * 0.5;
        if (score < bestScore) {
          bestScore = score;
          best = candidates[k];
        }
      }
    }
    placed.add(best);
    result[i] = best.topLeft;
  }
  return result;
}

List<Rect> _candidates(Construction node, GeoFigure f, Size size) {
  Rect around(Offset center) =>
      Rect.fromCenter(center: center, width: size.width, height: size.height);
  // Half extent of the label box along a unit direction.
  double reach(Offset unit) =>
      unit.dx.abs() * size.width / 2 + unit.dy.abs() * size.height / 2;

  if (f.point) {
    const sides = [
      Offset(1, -1), Offset(-1, -1), Offset(1, 1), Offset(-1, 1), //
      Offset(0, -1), Offset(0, 1), Offset(1, 0), Offset(-1, 0),
    ];
    return [
      for (final s in sides)
        around(
          f.p +
              Offset(
                s.dx * (size.width / 2 + (s.dy == 0 ? _gap + 2 : _gap * 0.7)),
                s.dy * (size.height / 2 + (s.dx == 0 ? _gap + 2 : _gap * 0.7)),
              ),
        ),
    ];
  }
  if (f.line) {
    final unit = f.v / f.v.distance;
    final normal = Offset(unit.dy, -unit.dx);
    final offset = normal * (reach(normal) + _gap);
    return [
      for (final t in const [0.5, 0.25, 0.75, 0.1, 0.9])
        for (final side in const [1.0, -1.0])
          around(f.p + f.v * t + offset * side),
    ];
  }
  if (f.kind == GeoKind.angle) {
    // Along the bisector first, then fanned out to either side of it.
    final mid = f.v.direction + f.sweep / 2;
    return [
      for (final turn in const [0.0, 0.5, -0.5, 1.0, -1.0, math.pi])
        () {
          final unit = Offset.fromDirection(mid + turn * f.sweep.abs().clamp(0.4, 1.2));
          return around(f.p + unit * (f.v.distance + reach(unit) + 3));
        }(),
    ];
  }
  if (f.kind == GeoKind.semicircle) {
    final r = f.v.distance;
    return [
      for (final part in const [0.5, 0.25, 0.75, 0.1, 0.9])
        () {
          final unit = Offset.fromDirection(f.v.direction + f.sweep * part);
          return around(f.p + unit * (r + reach(unit) + _gap));
        }(),
    ];
  }
  if (f.kind == GeoKind.circle) {
    final r = f.v.distance;
    return [
      for (final turn in const [-1, -3, 1, 3, -2, 0, 2, 4])
        () {
          final unit = Offset.fromDirection(turn * math.pi / 4);
          return around(f.p + unit * (r + reach(unit) + _gap));
        }(),
    ];
  }
  final vertices = f.kind == GeoKind.ellipse
      ? [for (var k = 0; k < f.outline.length; k += 12) f.outline[k]]
      : f.polygonVertices(node.sides).toList();
  final centroid =
      vertices.reduce((a, b) => a + b) / vertices.length.toDouble();
  return [
    for (var k = 0; k < vertices.length; k++)
      () {
        final mid = (vertices[k] + vertices[(k + 1) % vertices.length]) / 2;
        final out = mid - centroid;
        final unit = out.distance < 1e-9 ? const Offset(0, -1) : out / out.distance;
        return around(mid + unit * (reach(unit) + _gap));
      }(),
    around(centroid),
  ];
}

double _score(
  Rect label,
  int self,
  List<Construction> nodes,
  List<GeoFigure?> figures,
  List<Rect> placed,
) {
  var score = 0.0;
  final box = label.inflate(2);
  for (var j = 0; j < figures.length; j++) {
    final f = figures[j];
    if (f == null || j == self) continue;
    if (f.point) {
      if (label.inflate(5).contains(f.p)) score += 60;
      continue;
    }
    if (_crosses(f, nodes[j].sides, box)) {
      score += 100;
    } else if (_crosses(f, nodes[j].sides, label.inflate(8))) {
      score += 12;
    }
  }
  for (final other in placed) {
    if (other.overlaps(label.inflate(2))) score += 80;
  }
  return score;
}

bool _crosses(GeoFigure f, int sides, Rect box) {
  if (f.kind == GeoKind.region) return false;
  if (f.kind == GeoKind.graph) return f.box.overlaps(box);
  if (f.kind == GeoKind.ellipse) {
    return f.outline.any(box.contains);
  }
  if (f.arc) {
    // Sampled: an arc is short and a label box small.
    for (var k = 0; k <= 16; k++) {
      final at = f.p + Offset.fromDirection(f.v.direction + f.sweep * k / 16, f.v.distance);
      if (box.contains(at)) return true;
    }
    return false;
  }
  if (f.line) {
    return _lineHits(
      f.p,
      f.v,
      f.lo,
      f.hi,
      box,
    );
  }
  if (f.kind == GeoKind.circle) {
    final r = f.v.distance;
    final nearest = Offset(
      f.p.dx.clamp(box.left, box.right),
      f.p.dy.clamp(box.top, box.bottom),
    );
    final farthest = [
      box.topLeft,
      box.topRight,
      box.bottomLeft,
      box.bottomRight,
    ].map((c) => (c - f.p).distance).reduce(math.max);
    return (nearest - f.p).distance <= r && r <= farthest;
  }
  final vertices = f.polygonVertices(sides).toList();
  var start = vertices.last;
  for (final end in vertices) {
    if (_lineHits(start, end - start, 0, 1, box)) return true;
    start = end;
  }
  return false;
}

/// Liang-Barsky: does `p + v * t` for t in [lo, hi] pass through [box]?
bool _lineHits(Offset p, Offset v, double lo, double hi, Rect box) {
  bool clip(double direction, double distance) {
    if (direction.abs() < 1e-12) return distance >= 0;
    final t = distance / direction;
    if (direction < 0) {
      if (t > hi) return false;
      if (t > lo) lo = t;
    } else {
      if (t < lo) return false;
      if (t < hi) hi = t;
    }
    return true;
  }

  return clip(-v.dx, p.dx - box.left) &&
      clip(v.dx, box.right - p.dx) &&
      clip(-v.dy, p.dy - box.top) &&
      clip(v.dy, box.bottom - p.dy) &&
      lo <= hi;
}
