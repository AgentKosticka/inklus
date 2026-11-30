// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui';

import '../models/id.dart';
import '../models/stroke.dart';

/// Retirement at the level of the figure.
///
/// Instead of purting whole strokes, remove the points from the pull that fall into the circle of
/// the draft and share the strap into contiguous fragments (each fragment retains tool, color,
/// thickness, layer and adjustments). That gives a fine pursuit, real purify gum type.
class StrokeEraser {
  const StrokeEraser._();

  /// Returns surviving strokes after applying the draft, in the ** same order ** that the
  /// entrance (fragments hold place of the original strokes). Intangibles are returned as they are.
  static List<Stroke> erase(
    List<Stroke> strokes,
    List<Offset> eraserPath,
    double radius,
  ) {
    if (eraserPath.isEmpty) return strokes;
    final pathBounds = bounds(eraserPath);
    final result = <Stroke>[];
    for (final stroke in strokes) {
      final fragments = eraseStroke(stroke, eraserPath, radius, pathBounds: pathBounds);
      if (fragments == null) {
        result.add(stroke);
      } else {
        result.addAll(fragments);
      }
    }
    return result;
  }

  /// Apply the draft to a single figure.
  ///
  /// It returns null if the figure did not touch, or the list (possibly empty) of fragments that
  /// replace it.
  static List<Stroke>? eraseStroke(
    Stroke stroke,
    List<Offset> eraserPath,
    double radius, {
    Rect? pathBounds,
  }) {
    if (eraserPath.isEmpty || stroke.points.isEmpty) return null;
    // Effective radio: The circle of the draft more half-strand, so that clear "above" from the
    // line cut them tiply.
    final effectiveRadius = radius + stroke.size / 2;
    // If rectangles are not touched, there's nothing to do.
    final pb = pathBounds ?? bounds(eraserPath);
    if (!stroke.pointBounds.overlaps(pb.inflate(effectiveRadius))) return null;

    final r2 = effectiveRadius * effectiveRadius;
    final kept = <int>[];
    for (var i = 0; i < stroke.points.length; i++) {
      final p = stroke.points[i];
      var erased = false;
      for (final e in eraserPath) {
        final dx = p.x - e.dx;
        final dy = p.y - e.dy;
        if (dx * dx + dy * dy <= r2) {
          erased = true;
          break;
        }
      }
      if (!erased) kept.add(i);
    }
    if (kept.length == stroke.points.length) return null; // intacto

    // It cuts the spots preserved into contiguous fragments.
    final fragments = <Stroke>[];
    var runStart = 0;
    while (runStart < kept.length) {
      var runEnd = runStart + 1;
      while (runEnd < kept.length && kept[runEnd] == kept[runEnd - 1] + 1) {
        runEnd++;
      }
      // A fragment of < 2 points is a loose point: it's tipped.
      if (runEnd - runStart >= 2) {
        fragments.add(
          stroke.copyWith(
            id: newId('st'),
            points: [
              for (var k = runStart; k < runEnd; k++) stroke.points[kept[k]],
            ],
            clearShapeType: true, // un fragmento ya no es la figura completa
          ),
        );
      }
      runStart = runEnd;
    }
    return fragments;
  }

  static Rect bounds(List<Offset> pts) {
    var left = double.infinity, top = double.infinity;
    var right = double.negativeInfinity, bottom = double.negativeInfinity;
    for (final p in pts) {
      if (p.dx < left) left = p.dx;
      if (p.dy < top) top = p.dy;
      if (p.dx > right) right = p.dx;
      if (p.dy > bottom) bottom = p.dy;
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }
}
