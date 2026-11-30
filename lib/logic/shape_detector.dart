// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';
import 'dart:ui';

import '../models/stroke.dart';
import '../utils/geometry_utils.dart';

/// Retirement result of a form detection in a figure.
class DetectedShape {
  final ShapeType type;
  final List<StrokePoint> normalizedPoints;

  const DetectedShape(this.type, this.normalizedPoints);
}

enum ShapeType { line, rectangle, circle, arrow, triangle }

/// Detects if a figure approaches a simple geometric form.
///
/// It's called after a post-processing step. If the step looks like a form, it returns the standard
/// points that way; if it doesn't, it returns null (the step remains as it is).
class ShapeDetector {
  const ShapeDetector._();

  static const double _minPoints = 10;
  static const double _lineTolerance = 0.12; // 12% de la longitud
  static const double _highlighterLineTolerance = 0.2;
  static const double _axisSnap = 4 * pi / 180; // ±4° a horizontal/vertical
  static const double _highlighterAxisSnap = 8 * pi / 180;
  static const double _circleTolerance = 0.09;
  static const double _rectAngleThreshold = pi / 8; // ~22.5°

  /// Analyzes a figure and returns the found form or null.
  ///
  /// with [lineOnly] (Highlights) only straight are recognised: the marker is used to highlight /
  /// highlight lines, and does not draw figures and more shivering (broad), so tolerance is
  /// greater.
  static DetectedShape? detect(List<StrokePoint> points, {bool lineOnly = false}) {
    if (points.length < _minPoints) return null;

    final first = points.first.offset;
    final last = points.last.offset;
    final totalLength = pathLength(points);

    // Is that a straight line or an arrow?
    final lineResult = _detectLine(points, first, last, totalLength, lineOnly: lineOnly);
    if (lineResult != null || lineOnly) return lineResult;

    // That's a rectangle?
    final rectResult = _detectRectangle(points, totalLength);
    if (rectResult != null) return rectResult;

    // That's a triangle?
    final triangleResult = _detectTriangle(points, totalLength);
    if (triangleResult != null) return triangleResult;

    // Is that a circle / an oand?
    final circleResult = _detectCircle(points);
    if (circleResult != null) return circleResult;

    return null;
  }

  /// Closed polygon with densified sides: [perfect_freehand] It needs several points per side to
  /// have clear corners and a thickness (with only vertices, round and deform) come up.
  static List<StrokePoint> _closedPolygon(List<Offset> vertices, {int perSide = 12}) {
    final out = <StrokePoint>[];
    for (var i = 0; i < vertices.length; i++) {
      final a = vertices[i];
      final b = vertices[(i + 1) % vertices.length];
      for (var k = 0; k < perSide; k++) {
        out.add(StrokePoint.fromOffset(Offset.lerp(a, b, k / perSide)!, 0.5));
      }
    }
    out.add(StrokePoint.fromOffset(vertices.first, 0.5)); // cierra la figura
    return out;
  }

  /// true if the figure ends close to where it started (closed figure).
  static bool _isClosed(List<StrokePoint> points, double totalLength) =>
      (points.first.offset - points.last.offset).distance < totalLength * 0.15;

  /// Detects a triangle: closed with exactly 3 corners.
  static DetectedShape? _detectTriangle(List<StrokePoint> points, double totalLength) {
    if (points.length < 15 || !_isClosed(points, totalLength)) return null;
    final rect = boundingBoxFromPoints(points);
    if (rect.shortestSide < 30) return null;
    // The start / end of the strap is usually a vertex that _findCorners Do not see (remains at the
    // edge of the window): it is added and merged close.
    final candidates = [points.first.offset, ..._findCorners(points)];
    final merged = <Offset>[];
    final minGap = rect.shortestSide * 0.25;
    for (final c in candidates) {
      if (merged.every((m) => (m - c).distance > minGap)) merged.add(c);
    }
    if (merged.length != 3) return null;
    // The sides have to be straight: the drawn length) perimeter.
    final perimeter = (merged[0] - merged[1]).distance +
        (merged[1] - merged[2]).distance +
        (merged[2] - merged[0]).distance;
    if (totalLength > perimeter * 1.25) return null;
    return DetectedShape(ShapeType.triangle, _closedPolygon(merged));
  }

  /// Detects if the pull is a straight line or an arrow.
  static DetectedShape? _detectLine(
    List<StrokePoint> points,
    Offset first,
    Offset last,
    double totalLength, {
    bool lineOnly = false,
  }) {
    final lineLength = (last - first).distance;
    if (lineLength < 30) return null;

    final tolerance = lineOnly ? _highlighterLineTolerance : _lineTolerance;

    // The distance travelled should be far more than the straight-line distance (indicates curves).
    if (totalLength > lineLength * (1 + tolerance)) return null;

    // All points should be close to the straight line.
    final dir = (last - first) / lineLength;
    final normal = Offset(-dir.dy, dir.dx);
    final maxDeviation = lineLength * tolerance;
    for (final p in points) {
      final d = p.offset - first;
      final dev = (normal * (normal.dx * d.dx + normal.dy * d.dy)).distance;
      if (dev > maxDeviation) return null;
    }

    // Detects if an arrow: if the last points form a tipple.
    final isArrow = !lineOnly && _detectArrowHead(points, first, last);
    final type = isArrow ? ShapeType.arrow : ShapeType.line;

    // Almost horizontal / vertical → exactly horizontal / vertical (highlight a line without being
    // twisted). The arrow is leave as it is.
    var end = last;
    if (!isArrow) {
      final snap = lineOnly ? _highlighterAxisSnap : _axisSnap;
      final angle = dir.direction; // -π..π
      final toHorizontal = min((angle).abs(), (pi - angle.abs()).abs());
      final toVertical = (angle.abs() - pi / 2).abs();
      if (toHorizontal < snap) {
        end = Offset(last.dx, first.dy);
      } else if (toVertical < snap) {
        end = Offset(first.dx, last.dy);
      }
    }

    return DetectedShape(
      type,
      [StrokePoint.fromOffset(first, 0.5), StrokePoint.fromOffset(end, 0.5)],
    );
  }

  /// Detects if an arrow head at the end of the figure.
  static bool _detectArrowHead(
    List<StrokePoint> points,
    Offset first,
    Offset last,
  ) {
    if (points.length < 15) return false;

    // Take the last 20% of the points and check if they form an acute angle with the main
    // direction.
    final tailStart = (points.length * 0.8).round();
    final dir = (last - first);
    if (dir.distance < 30) return false;

    var deviatingPoints = 0;
    for (var i = tailStart; i < points.length; i++) {
      final d = points[i].offset - points[tailStart].offset;
      if (d.distance < 5) continue;
      final angle = d.direction - dir.direction;
      if (angle.abs() > pi / 4) deviatingPoints++;
    }

    return deviatingPoints >= 3;
  }

  /// Detects if the strap's a rectangle.
  static DetectedShape? _detectRectangle(
    List<StrokePoint> points,
    double totalLength,
  ) {
    if (points.length < 20) return null;

    // Find the 4 corners (maximum curvature points).
    final corners = _findCorners(points);
    if (corners.length < 3 || corners.length > 5) return null;

    // Check that the sides are straight and angles close to 90 °.
    final rect = boundingBoxFromPoints(points);
    if (rect.width < 30 || rect.height < 30) return null;

    // Are the corners close to the corners of the delimiting rectangle?
    final cornersExpected = [
      rect.topLeft,
      rect.topRight,
      rect.bottomRight,
      rect.bottomLeft,
    ];
    // Each corner of the rectangle should have a detected corner (or the start of the step, that
    // _findCorners Do not see): with 3 of 4 a rectangle triangle was confused with a rectangle.
    final candidates = [points.first.offset, ...corners];
    final matched = cornersExpected.where((expected) => candidates
        .any((c) => (c - expected).distance < rect.shortestSide * 0.2)).length;

    if (matched == 4) {
      // Closed and with densified sides (earlier missing the fourth side).
      return DetectedShape(
        ShapeType.rectangle,
        _closedPolygon([rect.topLeft, rect.topRight, rect.bottomRight, rect.bottomLeft]),
      );
    }
    return null;
  }

  /// Detects if the figure is a circle or an oat.
  static DetectedShape? _detectCircle(List<StrokePoint> points) {
    if (points.length < 20) return null;

    final rect = boundingBoxFromPoints(points);
    if (rect.shortestSide < 30) return null;

    final center = rect.center;
    final rx = rect.width / 2;
    final ry = rect.height / 2;

    // Elepse (do not force to circle): each point should meet (dx / rx) ² + (dy / ry) ² .1 The mean
    // deviation of that "normalised distance" with respect to 1 is measured.
    var deviation = 0.0;
    for (final p in points) {
      final d = p.offset - center;
      final n = sqrt((d.dx / rx) * (d.dx / rx) + (d.dy / ry) * (d.dy / ry));
      deviation += (n - 1).abs();
    }
    deviation /= points.length;

    if (deviation < _circleTolerance) {
      // Almost round → perfect circle, if not ellipse with drawn size.
      final round = (rx - ry).abs() < max(rx, ry) * 0.12;
      final r = (rx + ry) / 2;
      final ellipsePoints = <StrokePoint>[];
      for (var i = 0; i <= 72; i++) {
        final angle = (i / 72) * 2 * pi;
        final p = center +
            Offset(cos(angle) * (round ? r : rx), sin(angle) * (round ? r : ry));
        ellipsePoints.add(StrokePoint.fromOffset(p, 0.5));
      }
      return DetectedShape(ShapeType.circle, ellipsePoints);
    }
    return null;
  }

  /// Find the corners (high curvature points) at the back of the face.
  ///
  /// Around a real corner there are several points followed with big turn: they are grouped and
  /// taken from the ** bigger ** turn from each group (first each point counted as corner and a
  /// rectangle gave 8-12 corners).
  static List<Offset> _findCorners(List<StrokePoint> points) {
    if (points.length < 10) return [];

    final corners = <Offset>[];
    final windowSize = max(3, points.length ~/ 12);
    Offset? best;
    var bestTurn = 0.0;

    void flush() {
      final b = best;
      if (b != null && (corners.isEmpty || (b - corners.last).distance > 20)) {
        corners.add(b);
      }
      best = null;
      bestTurn = 0;
    }

    for (var i = windowSize; i < points.length - windowSize; i++) {
      final prev = points[i - windowSize].offset;
      final curr = points[i].offset;
      final next = points[i + windowSize].offset;

      final d1 = (curr - prev).direction;
      final d2 = (next - curr).direction;
      final angleDiff = (d2 - d1).abs();
      final turn = angleDiff > pi ? 2 * pi - angleDiff : angleDiff;

      if (turn > _rectAngleThreshold) {
        if (turn > bestTurn) {
          bestTurn = turn;
          best = curr;
        }
      } else {
        flush();
      }
    }
    flush();
    return corners;
  }
}
