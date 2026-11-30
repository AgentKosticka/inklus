// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui';

import '../models/stroke.dart';

// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = =
//
// Expand from duplicates drawing_canvas.dart, shape_detector.dart, snap_guides.dart and
// world_painter.dart. = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = =

/// Calculates the bounding box from a list of points.
///
/// Returns `Rect.zero` If the list's empty.
Rect boundingBoxFromPoints(List<StrokePoint> points) {
  if (points.isEmpty) return Rect.zero;
  var left = double.infinity;
  var top = double.infinity;
  var right = double.negativeInfinity;
  var bottom = double.negativeInfinity;
  for (final p in points) {
    if (p.x < left) left = p.x;
    if (p.y < top) top = p.y;
    if (p.x > right) right = p.x;
    if (p.y > bottom) bottom = p.y;
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

/// Calculates the bounding box of a list of strokes (all its points, without thickness).
/// [selectionBounds].
Rect boundingBoxFromStrokes(List<Stroke> strokes) => selectionBounds(strokes);

/// A rectangle that wraps the points of several strokes (using the bounding box pitted from each
/// [Stroke]and without thickness).
Rect selectionBounds(Iterable<Stroke> strokes) {
  Rect? result;
  for (final s in strokes) {
    if (s.points.isEmpty) continue;
    final b = s.pointBounds;
    result = result == null ? b : result.expandToInclude(b);
  }
  return result ?? Rect.zero;
}

/// Algimeter ray-casting to determine if a point is inside a polygon.
///
/// A standard O (N) method with a single path. Used by the loop, picket and hyt-photo test.
bool pointInPolygon(Offset point, List<Offset> polygon) {
  var inside = false;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final xi = polygon[i].dx;
    final yi = polygon[i].dy;
    final xj = polygon[j].dx;
    final yj = polygon[j].dy;
    if (((yi > point.dy) != (yj > point.dy)) &&
        (point.dx < (xj - xi) * (point.dy - yi) / (yj - yi) + xi)) {
      inside = !inside;
    }
  }
  return inside;
}

/// The (average) centre of a polygon.
Offset polygonCenter(List<Offset> polygon) {
  if (polygon.isEmpty) return Offset.zero;
  var x = 0.0;
  var y = 0.0;
  for (final p in polygon) {
    x += p.dx;
    y += p.dy;
  }
  return Offset(x / polygon.length, y / polygon.length);
}

/// The total length of the path followed by a list of points.
double pathLength(List<StrokePoint> points) {
  var length = 0.0;
  for (var i = 1; i < points.length; i++) {
    length += (points[i].offset - points[i - 1].offset).distance;
  }
  return length;
}
