// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui';

import 'function_graph.dart';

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

  /// The filled area enclosed by the points of [Construction.ring], in order.
  region,

  /// Ellipse with foci a and b through point c.
  ellipse,

  /// A box at [Construction.position] that plots functions ([Construction.graph]).
  graph,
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
  reflect,
  rotate,
  dilate,
  translate,
  compass,
  arc,
  arc3,
  vector,
  polygonPoints,
  polyline,
  ellipse;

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

  /// A shared vertex can belong to more than one proportion-locked figure.
  final List<String> locks;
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

  /// The same object with every parent index passed through [map] (-1 stays -1).
  Construction reindex(int Function(int) map) => edit(
    a: a < 0 ? -1 : map(a),
    b: b < 0 ? -1 : map(b),
    c: c < 0 ? -1 : map(c),
    ring: ring.isEmpty ? ring : [for (final i in ring) map(i)],
  );

  /// The objects this one is built from. It disappears with any of them.
  List<int> get parents => switch (kind) {
    GeoKind.point || GeoKind.graph => const [],
    GeoKind.region => ring,
    GeoKind.circle when radius > 0 => [a],
    GeoKind.angleBisector ||
    GeoKind.circle3 ||
    GeoKind.angle ||
    GeoKind.translate ||
    GeoKind.compass ||
    GeoKind.arc ||
    GeoKind.arc3 ||
    GeoKind.ellipse => [a, b, c],
    _ => [a, b],
  };

  /// Fixed radius of a circle in world units. Zero means the circle passes through [b] instead.
  final double radius;

  /// Degrees of a [GeoKind.rotate] point, or the factor of a [GeoKind.dilate] point.
  final double turn;

  /// Show the object's size next to its name: a segment's length or a circle's radius.
  final bool measure;

  /// Fill colour (ARGB) of a closed figure or a [GeoKind.region]; 0 = not filled.
  final int fill;

  /// Corner points of a [GeoKind.region].
  final List<int> ring;
  final Offset position;
  final String label;
  final bool trimStart, trimEnd;

  /// Where a trimmed line stops, as a position along it: 0 is its first defining point and 1 its
  /// second. [cutStart] (at most 0) applies with [trimStart], [cutEnd] (at least 1) with
  /// [trimEnd]. The part between the defining points always stays.
  final double cutStart, cutEnd;

  /// What a [GeoKind.graph] plots, and how large its box is.
  final GraphSpec? graph;
  const Construction(
    this.kind, {
    this.style = const GeoStyle(),
    this.locks = const [],
    this.a = -1,
    this.b = -1,
    this.c = -1,
    this.sides = 3,
    this.branch = 1,
    this.radius = 0,
    this.turn = 0,
    this.measure = false,
    this.fill = 0,
    this.ring = const [],
    this.position = Offset.zero,
    this.label = '',
    this.trimStart = false,
    this.trimEnd = false,
    this.cutStart = 0,
    this.cutEnd = 1,
    this.graph,
  });

  Construction edit({
    GeoStyle? style,
    List<String>? locks,
    Offset? position,
    String? label,
    int? a,
    int? b,
    int? c,
    double? radius,
    bool? measure,
    int? fill,
    List<int>? ring,
    bool? trimStart,
    bool? trimEnd,
    double? cutStart,
    double? cutEnd,
    GraphSpec? graph,
  }) => Construction(
    kind,
    style: style ?? this.style,
    locks: locks ?? this.locks,
    a: a ?? this.a,
    b: b ?? this.b,
    c: c ?? this.c,
    sides: sides,
    branch: branch,
    radius: radius ?? this.radius,
    turn: turn,
    measure: measure ?? this.measure,
    fill: fill ?? this.fill,
    ring: ring ?? this.ring,
    position: position ?? this.position,
    label: label ?? this.label,
    trimStart: trimStart ?? this.trimStart,
    trimEnd: trimEnd ?? this.trimEnd,
    cutStart: cutStart ?? this.cutStart,
    cutEnd: cutEnd ?? this.cutEnd,
    graph: graph ?? this.graph,
  );

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    if (locks.isNotEmpty) 'locks': locks,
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
    if (fill != 0) 'fill': fill,
    if (ring.isNotEmpty) 'ring': ring,
    if (trimStart) 'trimStart': true,
    if (trimEnd) 'trimEnd': true,
    if (cutStart != 0) 'cutStart': cutStart,
    if (cutEnd != 1) 'cutEnd': cutEnd,
    if (graph != null) 'graph': graph!.toJson(),
  };

  factory Construction.fromJson(Map<String, dynamic> j) => Construction(
    GeoKind.values.byName(j['kind'] as String),
    graph: j['kind'] == GeoKind.graph.name
        ? (j['graph'] is Map<String, dynamic>
              ? GraphSpec.fromJson(j['graph'] as Map<String, dynamic>)
              : const GraphSpec())
        : null,
    locks: (j['locks'] as List?)?.whereType<String>().toSet().toList() ?? const [],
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
    fill: j['fill'] as int? ?? 0,
    ring: [for (final i in j['ring'] as List? ?? const []) i as int],
    sides: (j['sides'] as int).clamp(3, 12),
    branch: j['branch'] as int,
    position: Offset((j['x'] as num).toDouble(), (j['y'] as num).toDouble()),
    label: j['label'] as String,
    radius: math.max(0.0, (j['radius'] as num?)?.toDouble() ?? 0),
    trimStart: j['trimStart'] == true,
    trimEnd: j['trimEnd'] == true,
    cutStart: math.min(0.0, (j['cutStart'] as num?)?.toDouble() ?? 0),
    cutEnd: math.max(1.0, (j['cutEnd'] as num?)?.toDouble() ?? 1),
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

  /// Corners of a [GeoKind.region].
  final List<Offset> outline;
  const GeoFigure(
    this.kind,
    this.p, [
    this.v = Offset.zero,
    this.trimStart = false,
    this.trimEnd = false,
    this.sweep = 0,
    this.outline = const [],
    this.cutStart = 0,
    this.cutEnd = 1,
  ]);
  final double cutStart, cutEnd;

  /// The stretch of a line that exists, as positions along it (see [Construction.cutStart]).
  double get lo => kind == GeoKind.segment
      ? 0
      : trimStart
      ? cutStart
      : double.negativeInfinity;
  double get hi => kind == GeoKind.segment
      ? 1
      : trimEnd
      ? cutEnd
      : double.infinity;

  /// A figure that encloses an area and can therefore be filled.
  bool get closed =>
      kind == GeoKind.circle ||
      kind == GeoKind.polygon ||
      kind == GeoKind.region ||
      kind == GeoKind.ellipse;

  /// The box of a [GeoKind.graph]: [p] is its top-left corner and [v] its size.
  Rect get box => p & Size(v.dx, v.dy);

  /// Whether [at] lies inside a [closed] figure or the box of a graph.
  bool contains(Offset at, {int sides = 3}) {
    if (kind == GeoKind.graph) return box.contains(at);
    if (kind == GeoKind.circle) return (at - p).distance <= v.distance;
    final corners = kind == GeoKind.region || kind == GeoKind.ellipse
        ? outline
        : kind == GeoKind.polygon
        ? polygonVertices(sides).toList()
        : const <Offset>[];
    var inside = false;
    for (var i = 0, j = corners.length - 1; i < corners.length; j = i++) {
      final a = corners[i], b = corners[j];
      if ((a.dy > at.dy) != (b.dy > at.dy) &&
          at.dx < (b.dx - a.dx) * (at.dy - a.dy) / (b.dy - a.dy) + a.dx) {
        inside = !inside;
      }
    }
    return inside;
  }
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
    // A filled area is not something to grab: its corners and sides are.
    if (kind == GeoKind.region) return double.infinity;
    if (kind == GeoKind.graph) {
      // The frame is what a pen takes hold of; the inside stays free to write on.
      final r = box;
      final out = Offset(
        math.max(math.max(r.left - tap.dx, tap.dx - r.right), 0),
        math.max(math.max(r.top - tap.dy, tap.dy - r.bottom), 0),
      ).distance;
      if (out > 0) return out;
      return [tap.dx - r.left, r.right - tap.dx, tap.dy - r.top, r.bottom - tap.dy].reduce(math.min);
    }
    if (kind == GeoKind.polygon || kind == GeoKind.ellipse) {
      final vertices = kind == GeoKind.ellipse ? outline : polygonVertices(sides).toList();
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
      final t = parameter(tap).clamp(lo, hi);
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
      if (t < f.lo - 1e-9 || t > f.hi + 1e-9) {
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
    GeoFigure trimmed(GeoKind kind, Offset p, Offset v) => GeoFigure(
      kind,
      p,
      v,
      node.trimStart,
      node.trimEnd,
      0,
      const [],
      node.cutStart,
      node.cutEnd,
    );
    GeoFigure line(Offset p, Offset v) => trimmed(GeoKind.line, p, v);
    if (node.kind == GeoKind.point) {
      figure = GeoFigure(node.kind, node.position);
    } else if (node.kind == GeoKind.graph) {
      final size = node.graph?.size;
      if (size != null) figure = GeoFigure(node.kind, node.position, Offset(size.width, size.height));
    } else if (node.kind == GeoKind.region) {
      final corners = [for (final i in node.ring) parent(i)?.p];
      if (corners.length >= 3 && !corners.contains(null)) {
        figure = GeoFigure(
          node.kind,
          corners.first!,
          Offset.zero,
          false,
          false,
          0,
          [for (final c in corners) c!],
        );
      }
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
        case GeoKind.ellipse:
          if (c != null) {
            // Sum of the distances to the foci is the long axis; drawn as a fine polygon.
            final major = ((c.p - a.p).distance + (c.p - b.p).distance) / 2;
            final focal = (b.p - a.p).distance / 2;
            if (major > focal + 1e-9) {
              final minor = math.sqrt(major * major - focal * focal);
              final centre = (a.p + b.p) / 2;
              final tilt = focal < 1e-9 ? 0.0 : (b.p - a.p).direction;
              final cosT = math.cos(tilt), sinT = math.sin(tilt);
              figure = GeoFigure(
                node.kind,
                centre,
                Offset(major * cosT, major * sinT),
                false,
                false,
                0,
                [
                  for (var k = 0; k < 96; k++)
                    () {
                      final x = major * math.cos(k * math.pi / 48);
                      final y = minor * math.sin(k * math.pi / 48);
                      return centre + Offset(x * cosT - y * sinT, x * sinT + y * cosT);
                    }(),
                ],
              );
            }
          }
        case GeoKind.vector:
          final v = b.p - a.p;
          if (v.distance > 1e-9) figure = GeoFigure(GeoKind.segment, a.p, v);
        default:
          final v = node.kind == GeoKind.parallel ? a.v : b.p - a.p;
          if (v.distance > 1e-9) {
            figure = trimmed(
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

/// Pick a point before a coincident edge. Only visible linework (or a locked
/// fill) captures a press while using a pen, so blank paper still accepts ink.
///
/// Where two points lie on top of each other (a crossing that has run into the point it was
/// built from), the one that can be moved is picked: the other only follows.
///
/// [graphBodies]: the whole box of a graph counts even with [inline], for a finger that came to
/// move things rather than to write.
int? hitConstruction(List<Construction> nodes, Offset at, double reach,
    {bool pointsOnly = false, bool inline = false, bool graphBodies = false}) {
  final figures = resolveGeometry(nodes);
  int? point, body, fill;
  var pointReach = reach, bodyReach = reach;
  var pointFree = false;
  final tie = reach * 0.12;
  for (var i = 0; i < figures.length; i++) {
    final f = figures[i];
    if (f == null) continue;
    final n = nodes[i];
    final graph = f.kind == GeoKind.graph;
    if (!f.point &&
        (pointsOnly || (inline && !f.line && f.kind != GeoKind.circle && !graph && n.locks.isEmpty))) {
      continue;
    }
    final distance = f.distance(at, sides: n.sides);
    if (f.point) {
      if (distance > reach) continue;
      final free = n.kind == GeoKind.point;
      final take = point == null ||
          distance < pointReach - tie ||
          (distance <= pointReach + tie &&
              (free != pointFree ? free : distance <= pointReach));
      if (take) {
        point = i;
        pointReach = distance;
        pointFree = free;
      }
    } else if (distance <= bodyReach) {
      body = i;
      bodyReach = distance;
    } else if (n.locks.isNotEmpty && n.fill != 0 && f.contains(at, sides: n.sides)) {
      fill = i;
    } else if (graph && (!inline || graphBodies) && f.contains(at)) {
      // With a tool for objects in hand the whole box is the graph; while writing only its frame.
      fill = i;
    }
  }
  return point ?? body ?? fill;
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
  final incompleteLocks = {
    for (var i = 0; i < nodes.length; i++)
      if (!include.contains(i)) ...nodes[i].locks,
  };
  final copy = _remapConstructions(nodes, (i, node, indices) => include.contains(i));
  if (incompleteLocks.isEmpty) return copy;
  return [
    for (final n in copy)
      if (n.locks.any(incompleteLocks.contains))
        n.edit(locks: n.locks.where((id) => !incompleteLocks.contains(id)).toList())
      else n,
  ];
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
    result.add(node.reindex((i) => indices[i] ?? -1));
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

/// Cuts a line at [at]: everything from there outwards, away from its two defining points, goes.
/// [reach] widens the cut towards the points (an eraser removes what its whole tip covers).
/// The part between the defining points always survives; null when nothing would change.
Construction? trimExtension(
  Construction node,
  GeoFigure figure,
  Offset at, {
  double reach = 0,
}) {
  if (node.locks.isNotEmpty || !figure.line || figure.kind == GeoKind.segment) return null;
  final t = figure.parameter(at);
  final margin = reach / figure.v.distance;
  final start = math.min(0.0, t + margin), end = math.max(1.0, t - margin);
  if (t < 0 && start > figure.lo) return node.edit(trimStart: true, cutStart: start);
  if (t > 1 && end < figure.hi) return node.edit(trimEnd: true, cutEnd: end);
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

/// Area of a polygon (always positive).
double polygonArea(List<Offset> corners) {
  var twice = 0.0;
  for (var i = 0; i < corners.length; i++) {
    final a = corners[i], b = corners[(i + 1) % corners.length];
    twice += a.dx * b.dy - b.dx * a.dy;
  }
  return twice.abs() / 2;
}

/// The smallest loop of segments around [at]: the corner points of the area a fill should cover.
/// Null when [at] is not enclosed by segments.
List<int>? enclosingRing(
  List<Construction> nodes,
  List<GeoFigure?> figures,
  Offset at,
) {
  final links = <int, Set<int>>{};
  for (var i = 0; i < nodes.length; i++) {
    final n = nodes[i];
    if (figures[i]?.kind != GeoKind.segment || n.a < 0 || n.b < 0) continue;
    if (figures[n.a] == null || figures[n.b] == null) continue;
    links.putIfAbsent(n.a, () => {}).add(n.b);
    links.putIfAbsent(n.b, () => {}).add(n.a);
  }
  List<int>? best;
  var bestArea = double.infinity;
  var budget = 20000;
  void walk(List<int> path) {
    if (budget-- <= 0 || path.length > 12) return;
    for (final next in links[path.last] ?? const <int>{}) {
      if (next == path.first && path.length >= 3) {
        // Each loop is found from every corner and in both directions: keep one of them.
        if (path.first != path.reduce((a, b) => a < b ? a : b) || path[1] > path.last) {
          continue;
        }
        final corners = [for (final i in path) figures[i]!.p];
        final area = polygonArea(corners);
        if (area < bestArea &&
            area > 1e-6 &&
            GeoFigure(GeoKind.region, corners.first, Offset.zero, false, false, 0, corners)
                .contains(at)) {
          best = [...path];
          bestArea = area;
        }
      } else if (!path.contains(next)) {
        path.add(next);
        walk(path);
        path.removeLast();
      }
    }
  }

  for (final start in links.keys) {
    walk([start]);
  }
  return best;
}
