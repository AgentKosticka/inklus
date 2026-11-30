// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui';

import '../models/image_item.dart';
import '../models/stroke.dart';

/// The snapping result: the tipped and the guides to be shown.
class SnapResult {
  /// Stretch (snapped) if there's a close coincidence.
  final Offset snappedPoint;

  /// The vertical guidelines to draw (at world coordinates).
  final List<double> verticalGuides;

  /// Horizontal guidelines to draw (at world coordinates).
  final List<double> horizontalGuides;

  const SnapResult({
    required this.snappedPoint,
    this.verticalGuides = const [],
    this.horizontalGuides = const [],
  });

  /// true if there was an adjustment to some axis. Using this (do not compare with Offset.zero):
  /// the centre of the sheet (0.0) is a valid snap.
  bool get hasSnap => verticalGuides.isNotEmpty || horizontalGuides.isNotEmpty;

  static const none = SnapResult(snappedPoint: Offset.zero);
}

/// Email service / magnetic guides.
///
/// It detects alignment between strokes, images, leaf edges and viewing centre and sets an item's
/// position as soon as a guide is close to them.
class SnapGuides {
  const SnapGuides._();

  static const double _snapThreshold = 8.0;

  /// Analyzes an item's position and returns the result snap.
  static SnapResult compute({
    required Offset candidateCenter,
    required Rect candidateBounds,
    required List<Stroke> strokes,
    required List<ImageItem> images,
    required Size? sheetSize,
    String? excludeImageId,
  }) {
    final candidatesX = <double>[];
    final candidatesY = <double>[];

    // 1. The centre of the leaf (if finite).
    if (sheetSize != null) {
      candidatesX.add(0); // centro en x=0 (origen del mundo)
      candidatesY.add(0); // centro en y=0
      candidatesX.addAll([-sheetSize.width / 2, sheetSize.width / 2]);
      candidatesY.addAll([-sheetSize.height / 2, sheetSize.height / 2]);
    }

    // 2. Existing photo centers and edges (excluding the candidate).
    for (final img in images) {
      // The image that's been dragged up should have been put up with itself.
      if (img.id == excludeImageId) continue;
      final r = img.bounds;
      candidatesX.add(img.x);
      candidatesY.add(img.y);
      candidatesX.addAll([r.left, r.right]);
      candidatesY.addAll([r.top, r.bottom]);
    }

    // 3. Existing pull centers (approach: bounding box). (bounding box pitted by pull: before all
    // points of all strokes were scattering at each drag event).
    for (final s in strokes) {
      if (s.points.isEmpty) continue;
      final b = s.pointBounds;
      candidatesX.addAll([b.center.dx, b.left, b.right]);
      candidatesY.addAll([b.center.dy, b.top, b.bottom]);
    }

    // 4. Find the nearest snap.
    var bestDx = _snapThreshold + 1;
    var bestDy = _snapThreshold + 1;
    var snapX = candidateCenter.dx;
    var snapY = candidateCenter.dy;
    final guidesX = <double>[];
    final guidesY = <double>[];

    for (final cx in candidatesX) {
      final d = (candidateCenter.dx - cx).abs();
      if (d < bestDx) {
        bestDx = d;
        snapX = cx;
      }
    }
    if (bestDx <= _snapThreshold) {
      guidesX.add(snapX);
    } else {
      snapX = candidateCenter.dx;
    }

    for (final cy in candidatesY) {
      final d = (candidateCenter.dy - cy).abs();
      if (d < bestDy) {
        bestDy = d;
        snapY = cy;
      }
    }
    if (bestDy <= _snapThreshold) {
      guidesY.add(snapY);
    } else {
      snapY = candidateCenter.dy;
    }

    if (guidesX.isEmpty && guidesY.isEmpty) {
      return SnapResult.none;
    }

    return SnapResult(
      snappedPoint: Offset(snapX, snapY),
      verticalGuides: guidesX,
      horizontalGuides: guidesY,
    );
  }
}
