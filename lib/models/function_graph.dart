// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui';

import 'construction.dart';

/// One statement of a graph: what the user typed, and how it is drawn.
class GraphFunction {
  final String expression;
  final GeoStyle style;

  /// Its derivative is drawn with it, thinner and dashed.
  final bool derivative;

  /// The area between the curve and the x axis from [areaFrom] to [areaTo] is shaded, with its
  /// value (the integral) written in it.
  final bool area;
  final double areaFrom, areaTo;
  const GraphFunction(
    this.expression, {
    this.style = const GeoStyle(),
    this.derivative = false,
    this.area = false,
    this.areaFrom = 0,
    this.areaTo = 1,
  });

  GraphFunction copyWith({
    String? expression,
    GeoStyle? style,
    bool? derivative,
    bool? area,
    double? areaFrom,
    double? areaTo,
  }) => GraphFunction(
    expression ?? this.expression,
    style: style ?? this.style,
    derivative: derivative ?? this.derivative,
    area: area ?? this.area,
    areaFrom: areaFrom ?? this.areaFrom,
    areaTo: areaTo ?? this.areaTo,
  );

  Map<String, dynamic> toJson() => {
    'expr': expression,
    'color': style.color,
    'pattern': style.pattern.name,
    if (derivative) 'derivative': true,
    if (area) 'area': true,
    if (area || areaFrom != 0) 'areaFrom': areaFrom,
    if (area || areaTo != 1) 'areaTo': areaTo,
  };

  factory GraphFunction.fromJson(Map<String, dynamic> j) {
    double number(String key, double fallback) {
      final v = j[key];
      return v is num && v.isFinite && v.abs() < 1e12 ? v.toDouble() : fallback;
    }

    final text = j['expr'] is String ? j['expr'] as String : '';
    return GraphFunction(
      text.length > 160 ? text.substring(0, 160) : text,
      style: GeoStyle(
        color: j['color'] as int? ?? const GeoStyle().color,
        pattern: GeoPattern.values.firstWhere(
          (p) => p.name == j['pattern'],
          orElse: () => GeoPattern.solid,
        ),
      ),
      derivative: j['derivative'] == true,
      area: j['area'] == true,
      areaFrom: number('areaFrom', 0),
      areaTo: number('areaTo', 1),
    );
  }
}

/// A letter of a statement that is not its variable: a number the user sets with a slider.
class GraphParam {
  final double value, min, max;

  /// The value is settled: the graph shows it as `a = 2` with a lock instead of a slider.
  final bool locked;
  const GraphParam({this.value = 1, this.min = -5, this.max = 5, this.locked = false});

  GraphParam copyWith({double? value, double? min, double? max, bool? locked}) => GraphParam(
    value: value ?? this.value,
    min: min ?? this.min,
    max: max ?? this.max,
    locked: locked ?? this.locked,
  );

  Map<String, dynamic> toJson() => {'value': value, 'min': min, 'max': max, if (locked) 'locked': true};

  factory GraphParam.fromJson(Map<String, dynamic> j) {
    double number(String key, double fallback) {
      final v = j[key];
      return v is num && v.isFinite && v.abs() < 1e9 ? v.toDouble() : fallback;
    }

    var lo = number('min', -5), hi = number('max', 5);
    if (!(hi > lo)) (lo, hi) = (-5, 5);
    return GraphParam(value: number('value', 1).clamp(lo, hi), min: lo, max: hi, locked: j['locked'] == true);
  }
}

/// What a [GeoKind.graph] shows: a small coordinate system in a box on the page.
///
/// The box sits at [Construction.position] (its top-left corner) and is [size] world units large.
/// Immutable, so what was sampled for one spec stays valid for as long as that spec is on the page.
class GraphSpec {
  /// The smallest box a graph can be squeezed into, and the one a tap creates.
  static const minSize = Size(72, 56);
  static const defaultSize = Size(260, 200);

  /// More statements than this are not readable in a small box.
  static const maxFunctions = 8;
  static const maxParams = 8;
  static const maxPins = 24;

  final Size size;

  /// The part of the plane the box shows.
  final double xMin, xMax, yMin, yMax;
  final bool grid, numbers, legend;
  final List<GraphFunction> functions;

  /// Values and slider ranges of the parameters, by letter. A parameter that is not listed is 1.
  final Map<String, GraphParam> params;

  /// The letters put on the axes by hand: one on a plane, two in space. Empty leaves it to the
  /// statements (`f(t) = …` is drawn along t, anything else along x). Every other letter is a
  /// parameter with a slider.
  final List<String> axes;

  /// The axes carry their names ([xName], [yName]; empty means what the first statement says).
  final bool axisNames;
  final String xName, yName;

  /// Zeros, extremes and crossings are marked with a small dot, and a touch near one writes its
  /// coordinates next to it ([pins], in graph units).
  final bool points;
  final List<Offset> pins;

  /// Places where a function has a gap of one point are marked with an empty circle.
  final bool holes;

  /// Fill of the box (ARGB), or 0 for none: the page shows through.
  final int background;

  /// The graph is a view of space: functions of two variables are surfaces over the x-y plane,
  /// seen from [yaw] around the vertical axis and [pitch] above the plane. [zMin]..[zMax] is the
  /// part of the vertical axis shown.
  final bool threeD;
  final double yaw, pitch, zMin, zMax;

  /// What the box shows stays as it is: two fingers inside it move the page, not its view.
  final bool locked;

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
    this.params = const {},
    this.axes = const [],
    this.axisNames = false,
    this.xName = '',
    this.yName = '',
    this.points = true,
    this.pins = const [],
    this.holes = true,
    this.background = 0,
    this.threeD = false,
    this.yaw = 0.6,
    this.pitch = 0.45,
    this.zMin = -4,
    this.zMax = 4,
    this.locked = false,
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
    Map<String, GraphParam>? params,
    List<String>? axes,
    bool? axisNames,
    String? xName,
    String? yName,
    bool? points,
    List<Offset>? pins,
    bool? holes,
    int? background,
    bool? threeD,
    double? yaw,
    double? pitch,
    double? zMin,
    double? zMax,
    bool? locked,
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
    params: params ?? this.params,
    axes: axes ?? this.axes,
    axisNames: axisNames ?? this.axisNames,
    xName: xName ?? this.xName,
    yName: yName ?? this.yName,
    points: points ?? this.points,
    pins: pins ?? this.pins,
    holes: holes ?? this.holes,
    background: background ?? this.background,
    threeD: threeD ?? this.threeD,
    yaw: yaw ?? this.yaw,
    pitch: pitch ?? this.pitch,
    zMin: zMin ?? this.zMin,
    zMax: zMax ?? this.zMax,
    locked: locked ?? this.locked,
  );

  /// Whether [lo]..[hi] is a range an axis can show.
  static bool validRange(double lo, double hi) =>
      lo.isFinite &&
      hi.isFinite &&
      hi - lo > 1e-9 &&
      lo.abs() < 1e12 &&
      hi.abs() < 1e12 &&
      // Narrower than the numbers can tell apart is not a range either.
      hi - lo > 1e-12 * math.max(lo.abs(), hi.abs());

  /// The window moved by ([dx], [dy]) graph units and zoomed by [zoomX] and [zoomY] around the
  /// graph point ([fx], [fy]). Unchanged where the result would not be a range.
  GraphSpec windowed({
    double dx = 0,
    double dy = 0,
    double zoomX = 1,
    double zoomY = 1,
    double? fx,
    double? fy,
  }) {
    final cx = fx ?? (xMin + xMax) / 2, cy = fy ?? (yMin + yMax) / 2;
    var a = cx + (xMin - cx) / zoomX + dx, b = cx + (xMax - cx) / zoomX + dx;
    var c = cy + (yMin - cy) / zoomY + dy, d = cy + (yMax - cy) / zoomY + dy;
    if (!validRange(a, b) || b - a > 1e9 || b - a < 1e-6) (a, b) = (xMin, xMax);
    if (!validRange(c, d) || d - c > 1e9 || d - c < 1e-6) (c, d) = (yMin, yMax);
    return copyWith(xMin: a, xMax: b, yMin: c, yMax: d);
  }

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
    if (params.isNotEmpty) 'params': {for (final e in params.entries) e.key: e.value.toJson()},
    if (axes.isNotEmpty) 'axes': axes,
    if (axisNames) 'axisNames': true,
    if (xName.isNotEmpty) 'xName': xName,
    if (yName.isNotEmpty) 'yName': yName,
    if (!points) 'points': false,
    if (pins.isNotEmpty)
      'pins': [
        for (final p in pins) [p.dx, p.dy],
      ],
    if (!holes) 'holes': false,
    if (background != 0) 'background': background,
    if (threeD) 'threeD': true,
    if (threeD) 'yaw': yaw,
    if (threeD) 'pitch': pitch,
    if (threeD || zMin != -4) 'zMin': zMin,
    if (threeD || zMax != 4) 'zMax': zMax,
    if (locked) 'locked': true,
  };

  factory GraphSpec.fromJson(Map<String, dynamic> j) {
    double number(String key, double fallback) {
      final v = j[key];
      return v is num && v.isFinite ? v.toDouble() : fallback;
    }

    String text(String key) {
      final v = j[key];
      return v is String ? (v.length > 16 ? v.substring(0, 16) : v) : '';
    }

    var xMin = number('xMin', -5), xMax = number('xMax', 5);
    var yMin = number('yMin', -4), yMax = number('yMax', 4);
    var zMin = number('zMin', -4), zMax = number('zMax', 4);
    if (!validRange(xMin, xMax)) (xMin, xMax) = (-5, 5);
    if (!validRange(yMin, yMax)) (yMin, yMax) = (-4, 4);
    if (!validRange(zMin, zMax)) (zMin, zMax) = (-4, 4);
    final params = <String, GraphParam>{};
    if (j['params'] case final Map<String, dynamic> stored) {
      for (final e in stored.entries.take(maxParams)) {
        if (e.key.isNotEmpty && e.key.length <= 3 && e.value is Map<String, dynamic>) {
          params[e.key] = GraphParam.fromJson(e.value as Map<String, dynamic>);
        }
      }
    }
    final pins = <Offset>[];
    if (j['pins'] case final List<dynamic> stored) {
      for (final p in stored.take(maxPins)) {
        if (p is List && p.length == 2 && p[0] is num && p[1] is num) {
          final at = Offset((p[0] as num).toDouble(), (p[1] as num).toDouble());
          if (at.isFinite) pins.add(at);
        }
      }
    }
    return GraphSpec(
      size: Size(
        math.max(minSize.width, math.min(20000, number('w', defaultSize.width))),
        math.max(minSize.height, math.min(20000, number('h', defaultSize.height))),
      ),
      xMin: xMin,
      xMax: xMax,
      yMin: yMin,
      yMax: yMax,
      grid: j['grid'] != false,
      numbers: j['numbers'] != false,
      legend: j['legend'] != false,
      functions: [
        for (final f in j['functions'] is List ? j['functions'] as List : const [])
          if (f is Map<String, dynamic>) GraphFunction.fromJson(f),
      ].take(maxFunctions).toList(),
      params: params,
      axes: [
        for (final a in j['axes'] is List ? j['axes'] as List<dynamic> : const <dynamic>[])
          if (a is String && a.isNotEmpty && a.length <= 3) a,
      ].take(2).toList(),
      axisNames: j['axisNames'] == true,
      xName: text('xName'),
      yName: text('yName'),
      points: j['points'] != false,
      pins: pins,
      holes: j['holes'] != false,
      background: j['background'] is int ? j['background'] as int : 0,
      threeD: j['threeD'] == true,
      yaw: number('yaw', 0.6),
      pitch: number('pitch', 0.45).clamp(-1.5, 1.5),
      zMin: zMin,
      zMax: zMax,
      locked: j['locked'] == true,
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
