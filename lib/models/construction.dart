// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui';

enum GeoKind {
  point,
  line,
  circle,
  polygon,
  parallel,
  intersection,
  segment,
  // Advanced constructions.
  /// Point halfway between points [Construction.a] and [Construction.b].
  midpoint,

  /// Line through point b at a right angle to line a.
  perpendicular,

  /// Perpendicular bisector of points a and b.
  bisector,

  /// Bisector of the angle a-b-c (vertex b).
  angleBisector,

  /// Tangent from point a to circle b; [Construction.branch] picks which of the two.
  tangent,

  /// Circle through the three points a, b and c.
  circle3,

  /// Half circle over the diameter a-b.
  semicircle,

  /// The measured angle a-b-c (vertex b), drawn as an arc with its size.
  angle,

  /// Mirror image of point a in line b.
  reflect,

  /// Point a turned around centre b by [Construction.turn] degrees, anticlockwise on screen.
  rotate,

  /// Point a moved by the vector from b to c.
  translate,

  /// Point a scaled away from centre b by the factor [Construction.turn].
  dilate,

  /// Circle around c whose radius is the distance from a to b.
  compass,

  /// Arc around centre a from b, anticlockwise on screen, to the direction of c.
  arc,

  /// Arc from a through b to c.
  arc3,

  /// Segment from a to b with an arrowhead at b.
  vector,
}

enum GeoPattern { solid, dotted, dashed }

/// What a tap on the page does while the geometry toolbox is open.
///
/// [edit] is the single tool for existing objects: drag a free point to move it, tap any object to
/// rename, restyle or delete it.
enum GeoTool {
  edit,
  point,
  segment,
  line,
  parallel,
  circle,
  polygon,
  intersection,
  // Advanced tools, offered behind "More tools".
  midpoint,
  perpendicular,
  bisector,
  angleBisector,
  tangent,
  ray,
  segmentLength,
  circle3,
  semicircle,
  angle,
  angleSize,
  measure,
  reflect,
  rotate,
  dilate,
  translate,
  compass,
  arc,
  arc3,
  vector,
  polygonPoints,
  polyline;

  /// Advanced tools live behind "More tools" so the everyday bar stays short.
  bool get advanced => index > GeoTool.intersection.index;

  static final List<GeoTool> basic = [
    for (final t in GeoTool.values)
      if (!t.advanced) t,
  ];
  static final List<GeoTool> advancedTools = [
    for (final t in GeoTool.values)
      if (t.advanced) t,
  ];
}

class GeoStyle {
  final int color;
  final GeoPattern pattern;
  const GeoStyle({this.color = 0xFF3B6FF6, this.pattern = GeoPattern.solid});
}

/// References always point to earlier entries on the same page.
class Construction {
  final GeoStyle style;
  final GeoKind kind;
  final int a, b, c, sides, branch;

  bool get hasFixedRadius => kind == GeoKind.circle && radius > 0;

  /// A point of any origin: free, or derived from other objects.
  bool get isPoint => const {
    GeoKind.point,
    GeoKind.intersection,
    GeoKind.midpoint,
    GeoKind.reflect,
    GeoKind.rotate,
    GeoKind.translate,
    GeoKind.dilate,
  }.contains(kind);

  /// The objects this one is built from. It disappears with any of them.
  List<int> get parents => switch (kind) {
    GeoKind.point => const [],
    GeoKind.circle when radius > 0 => [a],
    GeoKind.angleBisector ||
    GeoKind.circle3 ||
    GeoKind.angle ||
    GeoKind.translate ||
    GeoKind.compass ||
    GeoKind.arc ||
    GeoKind.arc3 => [a, b, c],
    _ => [a, b],
  };

  /// Fixed radius of a circle in world units. Zero means the circle passes through [b] instead.
  final double radius;

  /// Degrees of a [GeoKind.rotate] point, or the factor of a [GeoKind.dilate] point.
  final double turn;

  /// Show the object's size next to its name: a segment's length or a circle's radius.
  final bool measure;
  final Offset position;
  final String label;
  final bool trimStart, trimEnd;
  const Construction(
    this.kind, {
    this.style = const GeoStyle(),
    this.a = -1,
    this.b = -1,
    this.c = -1,
    this.sides = 3,
    this.branch = 1,
    this.radius = 0,
    this.turn = 0,
    this.measure = false,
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
    int? c,
    double? radius,
    bool? measure,
    bool? trimStart,
    bool? trimEnd,
  }) => Construction(
    kind,
    style: style ?? this.style,
    a: a ?? this.a,
    b: b ?? this.b,
    c: c ?? this.c,
    sides: sides,
    branch: branch,
    radius: radius ?? this.radius,
    turn: turn,
    measure: measure ?? this.measure,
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
    if (c >= 0) 'c': c,
    if (radius > 0) 'radius': radius,
    if (turn != 0) 'turn': turn,
    if (measure) 'measure': true,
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
    c: j['c'] as int? ?? -1,
    turn: (j['turn'] as num?)?.toDouble() ?? 0,
    measure: j['measure'] == true,
    sides: (j['sides'] as int).clamp(3, 12),
    branch: j['branch'] as int,
    position: Offset((j['x'] as num).toDouble(), (j['y'] as num).toDouble()),
    label: j['label'] as String,
    radius: math.max(0.0, (j['radius'] as num?)?.toDouble() ?? 0),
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

  /// Arc figures (semicircle, angle) start at direction [v] and turn by this many radians,
  /// positive = clockwise on screen.
  final double sweep;
  const GeoFigure(
    this.kind,
    this.p, [
    this.v = Offset.zero,
    this.trimStart = false,
    this.trimEnd = false,
    this.sweep = 0,
  ]);
  bool get arc => kind == GeoKind.semicircle || kind == GeoKind.angle;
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
    if (arc) {
      // Distance to the arc itself: to the rim inside the swept sector, else to the nearer end.
      final turned = _wrap((tap - p).direction - v.direction);
      final inside = sweep >= 0
          ? turned >= 0 && turned <= sweep
          : turned <= 0 && turned >= sweep;
      if (inside || (sweep.abs() < 1e-9)) {
        return ((tap - p).distance - v.distance).abs();
      }
      final end = p + Offset.fromDirection(v.direction + sweep, v.distance);
      return math.min((tap - p - v).distance, (tap - end).distance);
    }
    return kind == GeoKind.circle
        ? ((tap - p).distance - v.distance).abs()
        : (tap - p).distance;
  }
}

/// Wraps an angle into (-pi, pi].
double _wrap(double angle) {
  while (angle > math.pi) {
    angle -= 2 * math.pi;
  }
  while (angle <= -math.pi) {
    angle += 2 * math.pi;
  }
  return angle;
}

Offset _perp(Offset v) => Offset(-v.dy, v.dx);

/// Angle to turn anticlockwise on screen from direction [from] to [to], in (0, 2 pi].
double _turnsBack(double from, double to) {
  var d = (from - to) % (2 * math.pi);
  if (d <= 1e-12) d = 2 * math.pi;
  return d;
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

/// Radius of the arc that marks a measured angle, in world units.
const double angleMarkRadius = 26;

/// Centre of the circle through three points, or null when they lie on one line.
Offset? circumcentre(Offset a, Offset b, Offset c) {
  final d = 2 * (a.dx * (b.dy - c.dy) + b.dx * (c.dy - a.dy) + c.dx * (a.dy - b.dy));
  final scale = math.max(
    (b - a).distance * (c - a).distance,
    1e-12,
  );
  if (d.abs() < 1e-9 * scale) return null;
  final a2 = a.distanceSquared, b2 = b.distanceSquared, c2 = c.distanceSquared;
  return Offset(
    (a2 * (b.dy - c.dy) + b2 * (c.dy - a.dy) + c2 * (a.dy - b.dy)) / d,
    (a2 * (c.dx - b.dx) + b2 * (a.dx - c.dx) + c2 * (b.dx - a.dx)) / d,
  );
}

/// Size of the angle figure in degrees (0 to 180).
double angleDegrees(GeoFigure f) => f.sweep.abs() * 180 / math.pi;

List<GeoFigure?> resolveGeometry(List<Construction> nodes) {
  final result = <GeoFigure?>[];
  for (final node in nodes) {
    GeoFigure? parent(int index) =>
        index >= 0 && index < result.length ? result[index] : null;
    final a = parent(node.a), b = parent(node.b), c = parent(node.c);
    GeoFigure? figure;
    GeoFigure line(Offset p, Offset v) =>
        GeoFigure(GeoKind.line, p, v, node.trimStart, node.trimEnd);
    if (node.kind == GeoKind.point) {
      figure = GeoFigure(node.kind, node.position);
    } else if (node.hasFixedRadius) {
      if (a != null) figure = GeoFigure(node.kind, a.p, Offset(node.radius, 0));
    } else if (a != null && b != null) {
      switch (node.kind) {
        case GeoKind.intersection:
          final p = intersection(a, b, node.branch);
          if (p != null) figure = GeoFigure(node.kind, p);
        case GeoKind.midpoint:
          figure = GeoFigure(GeoKind.intersection, (a.p + b.p) / 2);
        case GeoKind.perpendicular:
          if (a.v.distance > 1e-9) figure = line(b.p, _perp(a.v));
        case GeoKind.bisector:
          final v = b.p - a.p;
          if (v.distance > 1e-9) figure = line((a.p + b.p) / 2, _perp(v));
        case GeoKind.angleBisector:
          if (c != null) {
            final u = a.p - b.p, w = c.p - b.p;
            if (u.distance > 1e-9 && w.distance > 1e-9) {
              var d = u / u.distance + w / w.distance;
              if (d.distance < 1e-9) d = _perp(u / u.distance);
              figure = line(b.p, d / d.distance * math.max(u.distance, w.distance));
            }
          }
        case GeoKind.tangent:
          if (b.kind == GeoKind.circle) {
            final out = a.p - b.p, d = out.distance, r = b.v.distance;
            if (d > r * (1 + 1e-9) && r > 1e-9) {
              final touch = b.p +
                  Offset.fromDirection(
                    out.direction + node.branch * math.acos(r / d),
                    r,
                  );
              figure = line(a.p, touch - a.p);
            } else if ((d - r).abs() <= r * 1e-6 && r > 1e-9) {
              figure = line(a.p, _perp(out));
            }
          }
        case GeoKind.circle3:
          if (c != null) {
            final centre = circumcentre(a.p, b.p, c.p);
            if (centre != null) {
              figure = GeoFigure(
                GeoKind.circle,
                centre,
                Offset((a.p - centre).distance, 0),
              );
            }
          }
        case GeoKind.semicircle:
          final centre = (a.p + b.p) / 2;
          if ((a.p - centre).distance > 1e-9) {
            figure = GeoFigure(
              node.kind,
              centre,
              a.p - centre,
              false,
              false,
              math.pi,
            );
          }
        case GeoKind.angle:
          if (c != null) {
            final u = a.p - b.p, w = c.p - b.p;
            if (u.distance > 1e-9 && w.distance > 1e-9) {
              final size = math.min(angleMarkRadius, math.min(u.distance, w.distance) * 0.45);
              figure = GeoFigure(
                node.kind,
                b.p,
                u / u.distance * size,
                false,
                false,
                _wrap(w.direction - u.direction),
              );
            }
          }
        case GeoKind.reflect:
          if (b.line) {
            final unit = b.v / b.v.distance;
            final foot = b.p + unit * dot(a.p - b.p, unit);
            figure = GeoFigure(GeoKind.intersection, foot * 2 - a.p);
          } else if (b.kind == GeoKind.circle) {
            // Inversion: the image lies on the same ray from the centre.
            final out = a.p - b.p;
            if (out.distanceSquared > 1e-12) {
              figure = GeoFigure(
                GeoKind.intersection,
                b.p + out * (b.v.distanceSquared / out.distanceSquared),
              );
            }
          } else {
            figure = GeoFigure(GeoKind.intersection, b.p * 2 - a.p);
          }
        case GeoKind.rotate:
          final arm = a.p - b.p;
          figure = GeoFigure(
            GeoKind.intersection,
            b.p +
                Offset.fromDirection(
                  arm.direction - node.turn * math.pi / 180,
                  arm.distance,
                ),
          );
        case GeoKind.translate:
          if (c != null) figure = GeoFigure(GeoKind.intersection, a.p + c.p - b.p);
        case GeoKind.dilate:
          figure = GeoFigure(GeoKind.intersection, b.p + (a.p - b.p) * node.turn);
        case GeoKind.compass:
          if (c != null && (a.p - b.p).distance > 1e-9) {
            figure = GeoFigure(GeoKind.circle, c.p, Offset((a.p - b.p).distance, 0));
          }
        case GeoKind.arc:
          if (c != null) {
            final from = b.p - a.p, to = c.p - a.p;
            if (from.distance > 1e-9 && to.distance > 1e-9) {
              figure = GeoFigure(
                GeoKind.semicircle,
                a.p,
                from,
                false,
                false,
                -_turnsBack(from.direction, to.direction),
              );
            }
          }
        case GeoKind.arc3:
          if (c != null) {
            final centre = circumcentre(a.p, b.p, c.p);
            if (centre != null) {
              final from = a.p - centre;
              final whole = _turnsBack(from.direction, (c.p - centre).direction);
              final part = _turnsBack(from.direction, (b.p - centre).direction);
              // Whichever way round passes through b.
              figure = GeoFigure(
                GeoKind.semicircle,
                centre,
                from,
                false,
                false,
                part <= whole ? -whole : 2 * math.pi - whole,
              );
            }
          }
        case GeoKind.vector:
          final v = b.p - a.p;
          if (v.distance > 1e-9) figure = GeoFigure(GeoKind.segment, a.p, v);
        default:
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
    if (include.contains(i)) include.addAll(nodes[i].parents);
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
      !selected.contains(i) && node.parents.every(indices.containsKey),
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
    result.add(
      node.edit(
        a: indices[node.a] ?? -1,
        b: indices[node.b] ?? -1,
        c: indices[node.c] ?? -1,
      ),
    );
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
