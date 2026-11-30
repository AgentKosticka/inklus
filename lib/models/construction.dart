// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui';

enum GeoKind { point, line, circle, polygon, parallel, intersection, segment }

enum GeoPattern { solid, dotted, dashed }

class GeoStyle {
  final int color;
  final GeoPattern pattern;
  const GeoStyle({this.color = 0xFF3B6FF6, this.pattern = GeoPattern.solid});
}

/// References always point to earlier entries on the same page.
class Construction {
  final GeoStyle style;
  final GeoKind kind;
  final int a, b, sides, branch;
  final Offset position;
  final String label;
  final bool trimStart, trimEnd;
  const Construction(
    this.kind, {
    this.style = const GeoStyle(),
    this.a = -1,
    this.b = -1,
    this.sides = 3,
    this.branch = 1,
    this.position = Offset.zero,
    this.label = '',
    this.trimStart = false,
    this.trimEnd = false,
  });

  Construction edit({
    GeoStyle? style,
    Offset? position,
    String? label,
    int? a,
    int? b,
    bool? trimStart,
    bool? trimEnd,
  }) => Construction(
    kind,
    style: style ?? this.style,
    a: a ?? this.a,
    b: b ?? this.b,
    sides: sides,
    branch: branch,
    position: position ?? this.position,
    label: label ?? this.label,
    trimStart: trimStart ?? this.trimStart,
    trimEnd: trimEnd ?? this.trimEnd,
  );

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'color': style.color,
    'pattern': style.pattern.name,
    'a': a,
    'b': b,
    'sides': sides,
    'branch': branch,
    'x': position.dx,
    'y': position.dy,
    'label': label,
    if (trimStart) 'trimStart': true,
    if (trimEnd) 'trimEnd': true,
  };

  factory Construction.fromJson(Map<String, dynamic> j) => Construction(
    GeoKind.values.byName(j['kind'] as String),
    style: GeoStyle(
      color: j['color'] as int? ?? const GeoStyle().color,
      pattern: GeoPattern.values.firstWhere(
        (p) => p.name == j['pattern'],
        orElse: () => GeoPattern.solid,
      ),
    ),
    a: j['a'] as int,
    b: j['b'] as int,
    sides: (j['sides'] as int).clamp(3, 12),
    branch: j['branch'] as int,
    position: Offset((j['x'] as num).toDouble(), (j['y'] as num).toDouble()),
    label: j['label'] as String,
    trimStart: j['trimStart'] == true,
    trimEnd: j['trimEnd'] == true,
  );
}

double dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;
double cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;

class GeoFigure {
  final GeoKind kind;
  final Offset p, v;
  final bool trimStart, trimEnd;
  const GeoFigure(
    this.kind,
    this.p, [
    this.v = Offset.zero,
    this.trimStart = false,
    this.trimEnd = false,
  ]);
  bool get boundedStart => trimStart || kind == GeoKind.segment;
  bool get boundedEnd => trimEnd || kind == GeoKind.segment;
  double parameter(Offset point) => dot(point - p, v) / v.distanceSquared;
  bool get point => kind == GeoKind.point || kind == GeoKind.intersection;
  bool get line =>
      kind == GeoKind.line ||
      kind == GeoKind.parallel ||
      kind == GeoKind.segment;
  Iterable<Offset> polygonVertices(int sides) sync* {
    var vertex = p;
    yield vertex;
    for (var k = 0; k < sides - 1; k++) {
      vertex += Offset.fromDirection(
        v.direction + 2 * math.pi * k / sides,
        v.distance,
      );
      yield vertex;
    }
  }

  double distance(Offset tap, {int sides = 3}) {
    if (kind == GeoKind.polygon) {
      final vertices = polygonVertices(sides).toList();
      var start = vertices.last;
      var nearest = double.infinity;
      for (final end in vertices) {
        nearest = math.min(
          nearest,
          GeoFigure(GeoKind.segment, start, end - start).distance(tap),
        );
        start = end;
      }
      return nearest;
    }
    return _distance(tap);
  }

  double _distance(Offset tap) {
    if (line) {
      var t = parameter(tap);
      if (boundedStart) t = math.max(0, t);
      if (boundedEnd) t = math.min(1, t);
      return (tap - p - v * t).distance;
    }
    return kind == GeoKind.circle
        ? ((tap - p).distance - v.distance).abs()
        : (tap - p).distance;
  }
}

Offset? intersection(GeoFigure a, GeoFigure b, int branch) {
  final p = _unboundedIntersection(a, b, branch);
  if (p == null) return null;
  for (final f in [a, b]) {
    if (f.line) {
      final t = f.parameter(p);
      if ((f.boundedStart && t < -1e-9) || (f.boundedEnd && t > 1 + 1e-9)) {
        return null;
      }
    }
  }
  return p;
}

Offset? _unboundedIntersection(GeoFigure a, GeoFigure b, int branch) {
  if (a.line && b.line) {
    final den = cross(a.v, b.v);
    if (den.abs() < 1e-10 * a.v.distance * b.v.distance) return null;
    return a.p + a.v * (cross(b.p - a.p, b.v) / den);
  }
  if (b.line) return _unboundedIntersection(b, a, branch);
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
            node.trimStart,
            node.trimEnd,
          );
        }
      }
    }
    result.add(figure);
  }
  return result;
}

/// Copy a subgraph into its own index space, including all defining objects.
List<Construction> copyConstructions(
  List<Construction> nodes,
  Set<int> selected,
) {
  final include = {...selected};
  for (var i = nodes.length - 1; i >= 0; i--) {
    if (include.contains(i)) include.addAll([nodes[i].a, nodes[i].b]);
  }
  return _remapConstructions(nodes, (i, node, indices) => include.contains(i));
}

/// Drop the selection and objects that lose a defining parent.
List<Construction> deleteConstructions(
  List<Construction> nodes,
  Set<int> selected,
) => _remapConstructions(
  nodes,
  (i, node, indices) =>
      !selected.contains(i) &&
      (node.kind == GeoKind.point ||
          (indices.containsKey(node.a) && indices.containsKey(node.b))),
);

List<Construction> _remapConstructions(
  List<Construction> nodes,
  bool Function(int, Construction, Map<int, int>) include,
) {
  final indices = <int, int>{};
  final result = <Construction>[];
  for (var i = 0; i < nodes.length; i++) {
    final node = nodes[i];
    if (!include(i, node, indices)) continue;
    indices[i] = result.length;
    result.add(node.edit(a: indices[node.a] ?? -1, b: indices[node.b] ?? -1));
  }
  return result;
}

String nextPointName(Set<String> used) {
  for (var i = 0; ; i++) {
    final letter = String.fromCharCode(65 + i % 26);
    final name = i < 26 ? letter : '$letter${i ~/ 26}';
    if (!used.contains(name)) return name;
  }
}

/// The finite part between the defining points survives either trim.
Construction? trimExtension(Construction node, GeoFigure figure, Offset at) {
  if (!figure.line) return null;
  final t = figure.parameter(at);
  if (!figure.boundedStart && t < 0) return node.edit(trimStart: true);
  if (!figure.boundedEnd && t > 1) return node.edit(trimEnd: true);
  return null;
}

typedef Crossing = ({int a, int b, int branch, Offset point});

Iterable<Crossing> crossingsOf(
  List<GeoFigure?> figures,
  int first,
  int second,
) sync* {
  // A stable parent order keeps a circle-circle branch independent of tap order.
  final a = math.min(first, second), b = math.max(first, second);
  final left = figures[a], right = figures[b];
  if (left == null || right == null) return;
  Offset? previous;
  for (final branch in [1, -1]) {
    final point = intersection(left, right, branch);
    if (point == null ||
        (previous != null && (point - previous).distance < 1e-8)) {
      continue;
    }
    yield (a: a, b: b, branch: branch, point: point);
    previous = point;
  }
}

Crossing? crossingAt(List<GeoFigure?> figures, Offset at, double tolerance) {
  final nearby = <int>[];
  final candidates = <Crossing>[];
  for (var i = 0; i < figures.length; i++) {
    final f = figures[i];
    if (f == null ||
        !(f.line || f.kind == GeoKind.circle) ||
        f.distance(at) > tolerance) {
      continue;
    }
    for (final j in nearby) {
      candidates.addAll(
        crossingsOf(
          figures,
          j,
          i,
        ).where((c) => (c.point - at).distance <= tolerance),
      );
    }
    nearby.add(i);
  }
  candidates.sort(
    (a, b) => (a.point - at).distanceSquared.compareTo(
      (b.point - at).distanceSquared,
    ),
  );
  if (candidates.isEmpty) return null;
  if (candidates.length > 1 &&
      ((candidates[1].point - at).distance -
                  (candidates[0].point - at).distance)
              .abs() <
          tolerance / 8) {
    return null;
  }
  return candidates.first;
}
