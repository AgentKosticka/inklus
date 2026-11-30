// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui';

enum GeoKind { point, line, circle, polygon, parallel, intersection }

/// References always point to earlier entries on the same page.
class Construction {
  final GeoKind kind;
  final int a, b, sides, branch;
  final Offset position;
  final String label;
  const Construction(
    this.kind, {
    this.a = -1,
    this.b = -1,
    this.sides = 3,
    this.branch = 1,
    this.position = Offset.zero,
    this.label = '',
  });

  Construction edit({Offset? position, String? label}) => Construction(
    kind,
    a: a,
    b: b,
    sides: sides,
    branch: branch,
    position: position ?? this.position,
    label: label ?? this.label,
  );

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'a': a,
    'b': b,
    'sides': sides,
    'branch': branch,
    'x': position.dx,
    'y': position.dy,
    'label': label,
  };

  factory Construction.fromJson(Map<String, dynamic> j) => Construction(
    GeoKind.values.byName(j['kind'] as String),
    a: j['a'] as int,
    b: j['b'] as int,
    sides: (j['sides'] as int).clamp(3, 12),
    branch: j['branch'] as int,
    position: Offset((j['x'] as num).toDouble(), (j['y'] as num).toDouble()),
    label: j['label'] as String,
  );
}

double dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;
double cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;

class GeoFigure {
  final GeoKind kind;
  final Offset p, v;
  const GeoFigure(this.kind, this.p, [this.v = Offset.zero]);
  bool get point => kind == GeoKind.point || kind == GeoKind.intersection;
  bool get line => kind == GeoKind.line || kind == GeoKind.parallel;
  double distance(Offset tap) => line
      ? cross(tap - p, v).abs() / v.distance
      : kind == GeoKind.circle
      ? ((tap - p).distance - v.distance).abs()
      : (tap - p).distance;
}

Offset? intersection(GeoFigure a, GeoFigure b, int branch) {
  if (a.line && b.line) {
    final den = cross(a.v, b.v);
    if (den.abs() < 1e-10 * a.v.distance * b.v.distance) return null;
    return a.p + a.v * (cross(b.p - a.p, b.v) / den);
  }
  if (b.line) return intersection(b, a, branch);
  final delta = b.p - a.p;
  late Offset base, direction;
  late double h2;
  if (a.line) {
    direction = a.v / a.v.distance;
    base = a.p + direction * dot(delta, direction);
    h2 = b.v.distanceSquared - (base - b.p).distanceSquared;
  } else {
    final d = delta.distance;
    if (d < 1e-9) return null;
    final axis = delta / d;
    final along = (a.v.distanceSquared - b.v.distanceSquared + d * d) / (2 * d);
    base = a.p + axis * along;
    direction = Offset(-axis.dy, axis.dx);
    h2 = a.v.distanceSquared - along * along;
  }
  return h2 < -1e-8
      ? null
      : base + direction * (branch * math.sqrt(math.max(0, h2)));
}

List<GeoFigure?> resolveGeometry(List<Construction> nodes) {
  final result = <GeoFigure?>[];
  for (final node in nodes) {
    GeoFigure? parent(int index) =>
        index >= 0 && index < result.length ? result[index] : null;
    final a = parent(node.a), b = parent(node.b);
    GeoFigure? figure;
    if (node.kind == GeoKind.point) {
      figure = GeoFigure(node.kind, node.position);
    } else if (a != null && b != null) {
      if (node.kind == GeoKind.intersection) {
        final p = intersection(a, b, node.branch);
        if (p != null) figure = GeoFigure(node.kind, p);
      } else {
        final v = node.kind == GeoKind.parallel ? a.v : b.p - a.p;
        if (v.distance > 1e-9) {
          figure = GeoFigure(
            node.kind,
            node.kind == GeoKind.parallel ? b.p : a.p,
            v,
          );
        }
      }
    }
    result.add(figure);
  }
  return result;
}
