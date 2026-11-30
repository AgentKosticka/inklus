// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui';

import 'package:perfect_freehand/perfect_freehand.dart'
    hide StrokePoint; // Avoid a collision with the local StrokePoint model.

import '../models/stroke.dart';

/// Filling engine: uses `perfect_freehand` To convert the raw points of a step into a smooth
/// polygon with a variable thickness as a result of pressure.
///
/// Each tool has its own "personality": - pen: uniform (thinking 0), defined edge. - pencil:
/// variable thickness with pressure (thinking high) and sharp points. - highlight: broad, with no
/// thickness variation, very "streamlined."
class StrokeEngine {
  const StrokeEngine._();

  // A Stroke's an immutable (move / transform / erase creates another instance), so the cache's
  // never obsolete and the GC's release with the strap: you have to have no hand and no power to
  // get old and tipsy.
  static final Expando<List<Offset>> _outlineCache = Expando('outline');
  static final Expando<Path> _pathCache = Expando('path');

  /// Options `perfect_freehand` for a given tool.
  ///
  /// If provided [thinning], [smoothing] or [streamline], are used as an override of the default
  /// values of each tool.
  static StrokeOptions optionsFor(
    ToolType tool,
    double size, {
    double? thinning,
    double? smoothing,
    double? streamline,
  }) {
    switch (tool) {
      case ToolType.pen:
        return StrokeOptions(
          size: size,
          thinning: thinning ?? 0,
          smoothing: smoothing ?? 0.5,
          streamline: streamline ?? 0.45,
          simulatePressure: false,
        );
      case ToolType.pencil:
        return StrokeOptions(
          size: size,
          thinning: thinning ?? 0.55,
          smoothing: smoothing ?? 0.5,
          streamline: streamline ?? 0.5,
          simulatePressure: false,
          // Fingered tips-- graphite pencil style.
          start: StrokeEndOptions.start(taperEnabled: true, customTaper: 0.35),
          end: StrokeEndOptions.end(taperEnabled: true, customTaper: 0.35),
        );
      case ToolType.highlighter:
        return StrokeOptions(
          size: size,
          thinning: thinning ?? 0,
          smoothing: smoothing ?? 0.6,
          streamline: streamline ?? 0.75,
          simulatePressure: false,
          isComplete: true,
        );
      case ToolType.calligraphy:
        return StrokeOptions(
          size: size,
          thinning: thinning ?? 0.3,
          smoothing: smoothing ?? 0.4,
          streamline: streamline ?? 0.35,
          simulatePressure: true,
          start: StrokeEndOptions.start(taperEnabled: true, customTaper: 0.2),
          end: StrokeEndOptions.end(taperEnabled: true, customTaper: 0.15),
        );
      case ToolType.marker:
        return StrokeOptions(
          size: size,
          thinning: thinning ?? 0,
          smoothing: smoothing ?? 0.65,
          streamline: streamline ?? 0.7,
          simulatePressure: false,
        );
      case ToolType.spray:
        return StrokeOptions(
          size: size * 1.8,
          thinning: thinning ?? 0,
          smoothing: smoothing ?? 0.4,
          streamline: streamline ?? 0.3,
          simulatePressure: false,
          isComplete: true,
        );
      case ToolType.brush:
        return StrokeOptions(
          size: size,
          thinning: thinning ?? 0.4,
          smoothing: smoothing ?? 0.55,
          streamline: streamline ?? 0.6,
          simulatePressure: true,
          start: StrokeEndOptions.start(taperEnabled: true, customTaper: 0.3),
          end: StrokeEndOptions.end(taperEnabled: true, customTaper: 0.25),
        );
      case ToolType.tape:
      case ToolType.eraser:
      case ToolType.select:
      case ToolType.lasso:
      case ToolType.bucket:
      case ToolType.text:
        // Tools that do not generate strokes with getStroke.
        return StrokeOptions(size: size, thinning: 0, simulatePressure: false);
    }
  }

  /// Options for a confirmed figure (respects your saved settings).
  static StrokeOptions optionsForStroke(Stroke stroke) => optionsFor(
        stroke.tool,
        stroke.size,
        thinning: stroke.thinning,
        smoothing: stroke.smoothing,
        streamline: stroke.streamline,
      );

  /// Polygon (list of points) that wraps the figure, ready to fill. [Stroke].
  static List<Offset> outlineFor(Stroke stroke) {
    final cached = _outlineCache[stroke];
    if (cached != null) return cached;
    final outline = stroke.tool == ToolType.tape
        ? tapeOutline(stroke.points, stroke.size)
        : getStroke(
      _vectors(stroke.points),
      options: optionsForStroke(stroke),
    );
    _outlineCache[stroke] = outline;
    return outline;
  }

  /// [Path] Filling of the strap, pitted by instance (prevents Rebuilding the Path at every frame).
  static Path pathFor(Stroke stroke) {
    final cached = _pathCache[stroke];
    if (cached != null) return cached;
    final path = Path()..addPolygon(outlineFor(stroke), true);
    _pathCache[stroke] = path;
    return path;
  }

  /// Polygon of the figure in progress (still unconfirmed).
  static List<Offset> outlineForPoints(
    List<StrokePoint> points,
    ToolType tool,
    double size, {
    double? thinning,
    double? smoothing,
    double? streamline,
  }) {
    if (tool == ToolType.tape) return tapeOutline(points, size);
    return getStroke(
      _vectors(points),
      options: optionsFor(
        tool,
        size,
        thinning: thinning,
        smoothing: smoothing,
        streamline: streamline,
      ),
    );
  }

  /// Tape: straight rectangle with thickness [size] from first to last point.
  static List<Offset> tapeOutline(List<StrokePoint> points, double size) {
    if (points.isEmpty) return const [];
    final a = points.first.offset, b = points.last.offset;
    final d = b - a;
    final len = d.distance;
    final dir = len < 1e-6 ? const Offset(1, 0) : d / len;
    final n = Offset(-dir.dy, dir.dx) * (size / 2);
    final cap = dir * 2;
    return [a - cap + n, b + cap + n, b + cap - n, a - cap - n];
  }

  /// Unfilled tape (you can see the bottom).
  static bool isTapeOpen(Stroke s) => s.tool == ToolType.tape && s.shapeType == 'tapeOpen';

  static List<PointVector> _vectors(List<StrokePoint> points) => [
        for (final p in points) PointVector(p.x, p.y, p.pressure),
      ];

  /// Color with which each tool is painted. The highlight is drawn translucent so that text / lines
  /// of the template are seen under.
  static Color paintColor(Stroke stroke) {
    if (stroke.tool == ToolType.highlighter) {
      return stroke.color.withValues(alpha: 0.38);
    }
    if (stroke.tool == ToolType.marker) {
      return stroke.color.withValues(alpha: 0.55);
    }
    if (stroke.tool == ToolType.spray) {
      return stroke.color.withValues(alpha: 0.25);
    }
    if (stroke.tool == ToolType.tape) {
      return stroke.color.withValues(alpha: isTapeOpen(stroke) ? 0.15 : 1);
    }
    return stroke.color;
  }

  // ------------------------------------------------------------------ Hit-Test of strokes (select
  // tool)
  // --------------------------------------------------------------------------------------------------

  /// Minimum distance from [worldPoint] up to his back [stroke].
  ///
  /// It intersects the segments between consecutive points and calculates the distance
  /// perpendicular to the segment (or the distance to the ends). The result is used as hyt-test: if
  /// the distance is less than `stroke.size / 2`The point's about the figure.
  static double distanceToStroke(Offset worldPoint, Stroke stroke) {
    if (stroke.points.isEmpty) return double.infinity;
    var minDist = double.infinity;
    for (var i = 0; i < stroke.points.length - 1; i++) {
      final a = stroke.points[i].offset;
      final b = stroke.points[i + 1].offset;
      final dist = _pointToSegmentDistance(worldPoint, a, b);
      if (dist < minDist) minDist = dist;
    }
    // Also check first and last points.
    final first = stroke.points.first.offset;
    final last = stroke.points.last.offset;
    final dFirst = (worldPoint - first).distance;
    final dLast = (worldPoint - last).distance;
    if (dFirst < minDist) minDist = dFirst;
    if (dLast < minDist) minDist = dLast;
    return minDist;
  }

  /// Find the most close to [worldPoint] in [strokes].
  ///
  /// Returns the figure with its border closer to the point, or null if no figure is inside
  /// [maxDistance].
  static Stroke? findStrokeAt(
    Offset worldPoint,
    List<Stroke> strokes, {
    double maxDistance = 20.0,
  }) {
    Stroke? closest;
    var closestDist = double.infinity;
    for (final stroke in strokes) {
      // Fast tipple tipstick before segment calculation.
      if (!stroke.pointBounds.inflate(maxDistance).contains(worldPoint)) {
        continue;
      }
      final dist = distanceToStroke(worldPoint, stroke);
      if (dist < closestDist) {
        closestDist = dist;
        closest = stroke;
      }
    }
    if (closestDist <= maxDistance) return closest;
    return null;
  }

  /// Distance from a point [p] to segment [a]-[b].
  static double _pointToSegmentDistance(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final ap = p - a;
    final abLenSq = ab.distanceSquared;
    if (abLenSq < 1e-10) return (p - a).distance;
    final t = (ap.dx * ab.dx + ap.dy * ab.dy) / abLenSq;
    final tClamped = t.clamp(0.0, 1.0);
    final closest = a + ab * tClamped;
    return (p - closest).distance;
  }
}
