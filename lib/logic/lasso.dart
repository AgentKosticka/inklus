// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';
import 'dart:ui';

import '../models/stroke.dart';
import '../models/construction.dart';
import '../utils/geometry_utils.dart';

// Pure geometry of selection with strap (extracted from CanvasController).

/// Calculates the boundaries of the loop's polygon.
Rect polygonBounds(List<Offset> polygon) {
  if (polygon.isEmpty) return Rect.zero;
  var left = double.infinity, top = double.infinity;
  var right = double.negativeInfinity, bottom = double.negativeInfinity;
  for (final p in polygon) {
    if (p.dx < left) left = p.dx;
    if (p.dy < top) top = p.dy;
    if (p.dx > right) right = p.dx;
    if (p.dy > bottom) bottom = p.dy;
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

/// Determines if a pull's "inside" of the loop using 3 strategies.
bool isStrokeInLasso(
  Stroke stroke,
  List<Offset> lassoPolygon,
  Rect lassoBounds,
) {
  if (stroke.points.isEmpty) return false;

  // --- Strategy 1: Bounding box fast --- If the bounding box of the strap does not intersect that
  // of the loop, it cannot be inside.
  final strokeBounds = stroke.pointBounds;
  if (!strokeBounds.overlaps(lassoBounds)) return false;

  // --- Strategy 2: The point inside the polygon --- The most precise: some point of the figure is
  // inside the loop.
  for (final p in stroke.points) {
    if (pointInPolygon(p.offset, lassoPolygon)) return true;
  }

  // --- Strategy 3: Bounding box completely inside --- For large strokes whose points are out but
  // the area of the pull (considering its thickness) is inside the loop.
  final halfSize = stroke.size / 2;
  final inflatedStroke = strokeBounds.inflate(halfSize);
  if (_isRectInsidePolygon(inflatedStroke, lassoPolygon)) return true;

  // --- Strategy 4: Section of edges --- Check if some segment of the strap crosses some segment of
  // the loop.
  if (_strokeIntersectsLasso(stroke, lassoPolygon)) return true;

  return false;
}

/// Check if a rectangle's completely inside a polygon.
bool _isRectInsidePolygon(Rect rect, List<Offset> polygon) {
  // Check the 4 corners and centre and midpoints of the sides.
  final testPoints = [
    rect.topLeft,
    rect.topRight,
    rect.bottomLeft,
    rect.bottomRight,
    rect.center,
    rect.centerLeft,
    rect.centerRight,
    rect.topCenter,
    rect.bottomCenter,
  ];
  for (final p in testPoints) {
    if (!pointInPolygon(p, polygon)) return false;
  }
  return true;
}

/// Check if some segment of the strap crosses some segment of the loop.
bool _strokeIntersectsLasso(
  Stroke stroke,
  List<Offset> lassoPolygon,
) {
  // Sample the strap so as to avoid making O (N * m) with all points.
  final step = max(1, stroke.points.length ~/ 20);
  final strokeSegments = <(Offset, Offset)>[];
  for (var i = 0; i < stroke.points.length - 1; i += step) {
    final next = min(i + step, stroke.points.length - 1);
    strokeSegments.add((
      stroke.points[i].offset,
      stroke.points[next].offset,
    ));
  }

  // Check interSection between each segment of the strap and each segment of the loop.
  for (final (a, b) in strokeSegments) {
    for (var i = 0; i < lassoPolygon.length; i++) {
      final j = (i + 1) % lassoPolygon.length;
      if (segmentsIntersect(
        a, b,
        lassoPolygon[i], lassoPolygon[j],
      )) {
        return true;
      }
    }
  }
  return false;
}

/// Whether the loop picks up the box with the corners [frame] (in order around it): it goes
/// around one of its corners or across one of its sides. The object need not be inside whole. A
/// loop drawn wholly inside the box does not take it: that is how what is written on a graph or
/// a picture is picked up without it.
bool lassoTakesFrame(List<Offset> frame, List<Offset> loop) {
  if (loop.length < 3) return false;
  for (final corner in frame) {
    if (pointInPolygon(corner, loop)) return true;
  }
  for (var i = 0; i < loop.length; i++) {
    final a = loop[i], b = loop[(i + 1) % loop.length];
    for (var k = 0; k < frame.length; k++) {
      if (segmentsIntersect(a, b, frame[k], frame[(k + 1) % frame.length])) return true;
    }
  }
  return false;
}

/// Whether the loop crosses the actual segment or circumference.
bool curveCrossesLasso(GeoFigure f, List<Offset> loop) {
  for (var i = 0, j = loop.length - 1; i < loop.length; j = i++) {
    final a = loop[j], b = loop[i];
    if (f.kind == GeoKind.segment) {
      if (segmentsIntersect(f.p, f.p + f.v, a, b)) return true;
    } else {
      final edge = b - a;
      final t = edge == Offset.zero ? 0.0 : (dot(f.p - a, edge) / edge.distanceSquared).clamp(0.0, 1.0);
      final radius2 = f.v.distanceSquared;
      if ((a + edge * t - f.p).distanceSquared <= radius2 &&
          max((a - f.p).distanceSquared, (b - f.p).distanceSquared) >= radius2) {
        return true;
      }
    }
  }
  return false;
}

/// Check if two line segments cross (proper intersection).
bool segmentsIntersect(Offset a1, Offset a2, Offset b1, Offset b2) {
  final d1 = _direction(b1, b2, a1);
  final d2 = _direction(b1, b2, a2);
  final d3 = _direction(a1, a2, b1);
  final d4 = _direction(a1, a2, b2);

  if (((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
      ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))) {
    return true;
  }

  // Casos especiales: puntos colineales.
  if (d1 == 0 && _onSegment(b1, b2, a1)) return true;
  if (d2 == 0 && _onSegment(b1, b2, a2)) return true;
  if (d3 == 0 && _onSegment(a1, a2, b1)) return true;
  if (d4 == 0 && _onSegment(a1, a2, b2)) return true;

  return false;
}

/// Cross product to determine direction.
double _direction(Offset a, Offset b, Offset c) {
  return (c.dx - a.dx) * (b.dy - a.dy) - (c.dy - a.dy) * (b.dx - a.dx);
}

/// Check if the point [p] He's in the segment. [a]-[b].
bool _onSegment(Offset a, Offset b, Offset p) {
  return p.dx >= min(a.dx, b.dx) &&
      p.dx <= max(a.dx, b.dx) &&
      p.dy >= min(a.dy, b.dy) &&
      p.dy <= max(a.dy, b.dy);
}
