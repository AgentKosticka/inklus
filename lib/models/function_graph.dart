// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui';

import 'construction.dart';

/// One curve of a graph: what the user typed, and how it is drawn.
class GraphFunction {
  final String expression;
  final GeoStyle style;
  const GraphFunction(this.expression, {this.style = const GeoStyle()});

  Map<String, dynamic> toJson() => {
    'expr': expression,
    'color': style.color,
    'pattern': style.pattern.name,
  };

  factory GraphFunction.fromJson(Map<String, dynamic> j) => GraphFunction(
    j['expr'] as String? ?? '',
    style: GeoStyle(
      color: j['color'] as int? ?? const GeoStyle().color,
      pattern: GeoPattern.values.firstWhere(
        (p) => p.name == j['pattern'],
        orElse: () => GeoPattern.solid,
      ),
    ),
  );
}

/// What a [GeoKind.graph] shows: a small coordinate system in a box on the page.
///
/// The box sits at [Construction.position] (its top-left corner) and is [size] world units large.
/// Immutable, so what was sampled for one spec stays valid for as long as that spec is on the page.
class GraphSpec {
  /// The smallest box a graph can be squeezed into, and the one a tap creates.
  static const minSize = Size(72, 56);
  static const defaultSize = Size(260, 200);

  /// More curves than this are not readable in a small box.
  static const maxFunctions = 6;

  final Size size;

  /// The part of the plane the box shows.
  final double xMin, xMax, yMin, yMax;
  final bool grid, numbers, legend;
  final List<GraphFunction> functions;

  const GraphSpec({
    this.size = defaultSize,
    this.xMin = -5,
    this.xMax = 5,
    this.yMin = -4,
    this.yMax = 4,
    this.grid = true,
    this.numbers = true,
    this.legend = true,
    this.functions = const [],
  });

  GraphSpec copyWith({
    Size? size,
    double? xMin,
    double? xMax,
    double? yMin,
    double? yMax,
    bool? grid,
    bool? numbers,
    bool? legend,
    List<GraphFunction>? functions,
  }) => GraphSpec(
    size: size ?? this.size,
    xMin: xMin ?? this.xMin,
    xMax: xMax ?? this.xMax,
    yMin: yMin ?? this.yMin,
    yMax: yMax ?? this.yMax,
    grid: grid ?? this.grid,
    numbers: numbers ?? this.numbers,
    legend: legend ?? this.legend,
    functions: functions ?? this.functions,
  );

  /// Whether [lo]..[hi] is a range an axis can show.
  static bool validRange(double lo, double hi) =>
      lo.isFinite && hi.isFinite && hi - lo > 1e-9 && lo.abs() < 1e12 && hi.abs() < 1e12;

  Map<String, dynamic> toJson() => {
    'w': size.width,
    'h': size.height,
    'xMin': xMin,
    'xMax': xMax,
    'yMin': yMin,
    'yMax': yMax,
    if (!grid) 'grid': false,
    if (!numbers) 'numbers': false,
    if (!legend) 'legend': false,
    'functions': [for (final f in functions) f.toJson()],
  };

  factory GraphSpec.fromJson(Map<String, dynamic> j) {
    double number(String key, double fallback) {
      final v = (j[key] as num?)?.toDouble();
      return v == null || !v.isFinite ? fallback : v;
    }

    var xMin = number('xMin', -5), xMax = number('xMax', 5);
    var yMin = number('yMin', -4), yMax = number('yMax', 4);
    if (!validRange(xMin, xMax)) (xMin, xMax) = (-5, 5);
    if (!validRange(yMin, yMax)) (yMin, yMax) = (-4, 4);
    return GraphSpec(
      size: Size(
        math.max(minSize.width, number('w', defaultSize.width)),
        math.max(minSize.height, number('h', defaultSize.height)),
      ),
      xMin: xMin,
      xMax: xMax,
      yMin: yMin,
      yMax: yMax,
      grid: j['grid'] != false,
      numbers: j['numbers'] != false,
      legend: j['legend'] != false,
      functions: [
        for (final f in j['functions'] as List? ?? const [])
          if (f is Map<String, dynamic>) GraphFunction.fromJson(f),
      ].take(maxFunctions).toList(),
    );
  }
}

/// What a tap on the page does while the functions bar is open.
///
/// [edit] moves, resizes and opens graphs; [create] draws the box of a new one.
enum GraphTool { edit, create }

/// Corners of a graph's box.
enum GraphCorner { topLeft, topRight, bottomLeft, bottomRight }

/// The box of the graph at [index], or null when that object is not a graph.
Rect? graphBox(List<Construction> nodes, int index) {
  if (index < 0 || index >= nodes.length) return null;
  final node = nodes[index];
  final spec = node.graph;
  return node.kind == GeoKind.graph && spec != null ? node.position & spec.size : null;
}

/// The topmost graph whose box (grown by [reach]) holds [at].
int? hitGraph(List<Construction> nodes, Offset at, double reach) {
  for (var i = nodes.length - 1; i >= 0; i--) {
    if (graphBox(nodes, i)?.inflate(reach).contains(at) ?? false) return i;
  }
  return null;
}

/// The corner handle of a graph within [reach] of [at]: the nearest one of the topmost graph.
(int, GraphCorner)? graphCornerAt(List<Construction> nodes, Offset at, double reach) {
  for (var i = nodes.length - 1; i >= 0; i--) {
    final box = graphBox(nodes, i);
    if (box == null) continue;
    final corners = [box.topLeft, box.topRight, box.bottomLeft, box.bottomRight];
    GraphCorner? best;
    var nearest = reach;
    for (final corner in GraphCorner.values) {
      final d = (corners[corner.index] - at).distance;
      if (d <= nearest) {
        best = corner;
        nearest = d;
      }
    }
    if (best != null) return (i, best);
  }
  return null;
}

/// The graph at [index] with its [corner] dragged to [to]; the opposite corner stays put and the
/// box never gets smaller than [GraphSpec.minSize].
List<Construction> resizeGraph(
  List<Construction> nodes,
  int index,
  GraphCorner corner,
  Offset to,
) {
  final box = graphBox(nodes, index);
  if (box == null || !to.dx.isFinite || !to.dy.isFinite) return nodes;
  final left = corner == GraphCorner.topLeft || corner == GraphCorner.bottomLeft;
  final top = corner == GraphCorner.topLeft || corner == GraphCorner.topRight;
  const min = GraphSpec.minSize;
  final next = Rect.fromLTRB(
    left ? math.min(to.dx, box.right - min.width) : box.left,
    top ? math.min(to.dy, box.bottom - min.height) : box.top,
    left ? box.right : math.max(to.dx, box.left + min.width),
    top ? box.bottom : math.max(to.dy, box.top + min.height),
  );
  if (next == box) return nodes;
  final node = nodes[index];
  return [...nodes]
    ..[index] = node.edit(
      position: next.topLeft,
      graph: node.graph!.copyWith(size: next.size),
    );
}
