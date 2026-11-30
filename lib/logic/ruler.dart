// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';
import 'dart:ui';

import '../constants.dart';

/// What part of the rule a figure gets attached to.
enum RulerSnap { edgeTop, edgeBottom, arc, baseline }

/// World units per cm: A4 leaf measures 1191 units of width = 21 cm, so the rule measures in cm
/// "from the leaf" (what's read in the rule matches the page, to any zoom).
const double kWorldUnitsPerCm = 1191 / 21;

/// Pure rule geometry / transporter (without widgets, testable).
///
/// The rule has ** constant size on screen ** (as in Samsung Notes and GoodNotes): its length /
/// width in world units depend on the zoom.[center]) and [angle] they live at world coordinates so
/// that they will be "glued" to the leaf as they move their views.
class RulerGeometry {
  const RulerGeometry({
    required this.type,
    required this.center,
    required this.angle,
    required this.scale,
  });

  /// Screenplay sizes.
  static const double lengthPx = 720;
  static const double widthPx = 76;
  static const double protractorRadiusPx = 230;

  /// A distance (px of screen) to which a strap is attached to an edge.
  static const double snapPx = 26;

  final RulerType type;
  final Offset center;
  final double angle;
  final double scale;

  Offset get dir => Offset(cos(angle), sin(angle));
  Offset get normal => Offset(-sin(angle), cos(angle));

  double get halfLength => lengthPx / 2 / scale;
  double get halfWidth => widthPx / 2 / scale;
  double get radius => protractorRadiusPx / scale;
  double get _snap => snapPx / scale;

  /// Local coordinates (throughout, through) from a place of the world.
  Offset toLocal(Offset p) {
    final d = p - center;
    return Offset(d.dx * dir.dx + d.dy * dir.dy, d.dx * normal.dx + d.dy * normal.dy);
  }

  Offset fromLocal(Offset l) => center + dir * l.dx + normal * l.dy;

  /// True if [p] (world) lt's falling onto the body of the rule.
  bool hitTest(Offset p, {double slopPx = 10}) {
    final l = toLocal(p);
    final slop = slopPx / scale;
    switch (type) {
      case RulerType.straight:
        return l.dx.abs() <= halfLength + slop && l.dy.abs() <= halfWidth + slop;
      case RulerType.protractor:
        // Semicircle "above" from the base (negative side of the normal).
        return l.distance <= radius + slop && l.dy <= slop;
    }
  }

  /// The border / arch to which a step starts with [p]or null if you start far (then you draw
  /// freely).
  RulerSnap? snapFor(Offset p) {
    final l = toLocal(p);
    switch (type) {
      case RulerType.straight:
        if (l.dx.abs() > halfLength + _snap) return null;
        final dTop = (l.dy + halfWidth).abs();
        final dBottom = (l.dy - halfWidth).abs();
        if (dTop <= _snap && dTop <= dBottom) return RulerSnap.edgeTop;
        if (dBottom <= _snap) return RulerSnap.edgeBottom;
        return null;
      case RulerType.protractor:
        final dArc = (l.distance - radius).abs();
        final dBase = l.dy.abs();
        if (dArc <= _snap && l.dy <= _snap && dArc <= dBase) return RulerSnap.arc;
        if (dBase <= _snap && l.dx.abs() <= radius + _snap) return RulerSnap.baseline;
        return null;
    }
  }

  /// Projected [p] onto the edge / arch [snap].
  Offset project(RulerSnap snap, Offset p) {
    final l = toLocal(p);
    switch (snap) {
      case RulerSnap.edgeTop:
        return fromLocal(Offset(l.dx, -halfWidth));
      case RulerSnap.edgeBottom:
        return fromLocal(Offset(l.dx, halfWidth));
      case RulerSnap.baseline:
        return fromLocal(Offset(l.dx, 0));
      case RulerSnap.arc:
        final d = l.distance;
        if (d < 1e-6) return fromLocal(Offset(radius, 0));
        return fromLocal(l / d * radius);
    }
  }

  /// A degree angle, with a (-180, 180).
  static double degrees(double radians) {
    var d = radians * 180 / pi;
    d = d % 360;
    if (d > 180) d -= 360;
    return d;
  }

  /// Angle magnet: if you are less than [toleranceDeg] 45 ° multiples, and lays them (horizontal,
  /// vertical and diagonal).
  static double snapAngle(double radians, {double toleranceDeg = 2}) {
    const step = pi / 4;
    final nearest = (radians / step).round() * step;
    return (radians - nearest).abs() <= toleranceDeg * pi / 180 ? nearest : radians;
  }
}
