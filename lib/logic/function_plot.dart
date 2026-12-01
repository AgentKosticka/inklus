// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui';

import '../models/function_graph.dart';
import 'math_expr.dart';

/// Names of the statements that do not name themselves, in the order they were entered.
const graphFunctionNames = ['f', 'g', 'h', 'p', 'q', 'r', 's', 't'];

/// What kind of place a marked point of a curve is.
enum PointKind { zero, maximum, minimum, intercept, crossing }

/// A place on a curve worth reading off: where it crosses an axis or another curve, or turns.
class PointOfInterest {
  /// In graph units.
  final double x, y;
  final PointKind kind;

  /// How its coordinates are written: `(π/2 + 2kπ, 1)` for a function that repeats.
  final String label;
  const PointOfInterest(this.x, this.y, this.kind, this.label);
}

/// One face of a surface, already projected into the box.
class SurfaceFace {
  /// Four, or what is left of them where the surface is cut off: three or more.
  final List<Offset> corners;

  /// Larger is further from the eye.
  final double depth;

  /// 0 (dark) to 1 (light): how the face is turned towards the light.
  final double light;
  final int function;
  const SurfaceFace(this.corners, this.depth, this.light, this.function);
}

/// A line of the frame of a 3D graph, with what is written at its end.
class SpaceAxis {
  final Offset from, to;
  final String name, low, high;
  const SpaceAxis(this.from, this.to, this.name, this.low, this.high);
}

/// One statement of a graph, worked out.
class PlottedFunction {
  /// What was understood, or null: then nothing of it is drawn.
  final Relation? relation;

  /// The name it goes by: its own (`f1`) or the next free one of [graphFunctionNames].
  final String name;

  /// The unbroken runs of its curve, in the box's coordinates.
  final List<List<Offset>> runs;

  /// The curve of its derivative, when asked for.
  final List<List<Offset>> derivative;

  /// For an inequality: the outlines of where it holds.
  final List<List<Offset>> region;

  /// The shaded area under the curve and its value, when asked for.
  final List<List<Offset>> area;
  final double? areaValue;

  /// Gaps of a single point, in the box's coordinates.
  final List<Offset> holes;
  final List<PointOfInterest> points;
  const PlottedFunction({
    this.relation,
    this.name = '',
    this.runs = const [],
    this.derivative = const [],
    this.region = const [],
    this.area = const [],
    this.areaValue,
    this.holes = const [],
    this.points = const [],
  });
}

/// Everything about a graph that has to be worked out before it can be drawn, in the box's own
/// coordinates (its top-left corner is the origin).
class GraphPlot {
  /// For every function of the spec, the unbroken runs of its curve. Empty when the function was
  /// not understood or never enters the box.
  final List<List<List<Offset>>> curves;

  /// Where grid lines and numbers go, in graph units.
  final List<double> xTicks, yTicks;
  final List<PlottedFunction> functions;

  /// The parameters the statements use, in the order sliders show them.
  final List<String> parameters;

  /// What the axes are called when the spec does not say.
  final String xName, yName;

  /// 3D: every face back to front, and the frame.
  final List<SurfaceFace> faces;
  final List<SpaceAxis> axes;

  /// Sampled coarsely while a gesture changes the graph on every frame.
  final bool draft;
  const GraphPlot(
    this.curves,
    this.xTicks,
    this.yTicks, {
    this.functions = const [],
    this.parameters = const [],
    this.xName = 'x',
    this.yName = 'y',
    this.faces = const [],
    this.axes = const [],
    this.draft = false,
  });
}

/// While true, graphs are sampled coarsely and without their marked points: a gesture is changing
/// one on every frame. The settled graph is worked out in full once this is false again.
bool graphDraft = false;

/// How often a graph was worked out; for tests that check nothing is redone needlessly.
int graphPlotCount = 0;

final _plots = Expando<GraphPlot>();

/// The curve of one statement as it was worked out for one window and one set of values.
class _Curve {
  const _Curve(this.runs, this.region, this.derivative, this.area, this.areaValue, this.holes, this.draft);
  final List<List<Offset>> runs, region, derivative, area;
  final double? areaValue;
  final List<Offset> holes;
  final bool draft;
}

/// Curves by what they were made from (see `curveKey`), the most recently used last. Kept in
/// memory only: nothing of it is stored with the note.
final _curves = <String, _Curve>{};

/// The plot of [spec], sampled once: a spec never changes, moving a graph keeps its spec.
GraphPlot plotGraph(GraphSpec spec) {
  final known = _plots[spec];
  if (known != null && (!known.draft || graphDraft)) return known;
  graphPlotCount++;
  return _plots[spec] = _plot(spec);
}

/// A step of 1, 2 or 5 times a power of ten that puts ticks about [spacing] world units apart.
double tickStep(double range, double length, {double spacing = 44}) {
  final raw = range / math.max(1.0, length / spacing);
  if (!(raw > 0) || !raw.isFinite) return 1;
  final power = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final lead = raw / power;
  return power * (lead <= 1 ? 1 : (lead <= 2 ? 2 : (lead <= 5 ? 5 : 10)));
}

List<double> _ticks(double lo, double hi, double length) {
  final step = tickStep(hi - lo, length);
  final ticks = <double>[];
  for (var k = (lo / step).ceil(); k * step <= hi + step * 1e-9 && ticks.length < 200; k++) {
    ticks.add(k * step);
  }
  return ticks;
}

/// A tick as a person writes it: no trailing zeros, no `-0`, no rounding noise.
String formatTick(double value, double step) {
  if (value.abs() < step * 1e-6) return '0';
  final decimals = step >= 1 ? 0 : math.min(8, (-math.log(step) / math.ln10).ceil());
  var text = value.toStringAsFixed(decimals);
  if (text.contains('.')) text = text.replaceFirst(RegExp(r'\.?0+$'), '');
  return text.replaceFirst('-', '−');
}

/// A number as it is read off a graph: three decimals at most, no noise.
String formatValue(double v) {
  if (!v.isFinite) return v.isNaN ? '?' : (v > 0 ? '∞' : '−∞');
  if (v.abs() < 5e-7) return '0';
  final magnitude = v.abs();
  var text = magnitude >= 1e6 || magnitude < 1e-3
      ? v.toStringAsExponential(2)
      : v.toStringAsFixed(magnitude >= 100 ? 1 : 3);
  if (text.contains('.') && !text.contains('e')) text = text.replaceFirst(RegExp(r'\.?0+$'), '');
  return text.replaceFirst('-', '−');
}

/// [v] as a multiple of π (`3π/4`), or null when it is not a simple one.
String? piMultiple(double v) {
  final ratio = v / math.pi;
  for (var q = 1; q <= 12; q++) {
    final p = (ratio * q).roundToDouble();
    if ((ratio * q - p).abs() > 1e-7 * math.max(1.0, p.abs()) || p.abs() > 96) continue;
    if (p == 0) return '0';
    final n = p.abs().toInt();
    return '${p < 0 ? '−' : ''}${n == 1 ? '' : n}π${q == 1 ? '' : '/$q'}';
  }
  return null;
}

/// "+ 2kπ" for a period of 2π, "+ kπ/2" for π/2, "+ 3k" for 3.
String _periodSuffix(double period) {
  final ratio = period / math.pi;
  for (var q = 1; q <= 12; q++) {
    final p = (ratio * q).roundToDouble();
    if (p < 1 || (ratio * q - p).abs() > 1e-7 * p) continue;
    final n = p.toInt();
    return ' + ${n == 1 ? '' : n}kπ${q == 1 ? '' : '/$q'}';
  }
  final text = formatValue(period);
  return ' + ${text == '1' ? '' : text}k';
}

// ---------------------------------------------------------------- programs

class _Compiled {
  final Relation relation;
  final Compiled value;
  final int slot;

  /// The second variable: of an implicit statement, or of a surface.
  final int other;
  const _Compiled(this.relation, this.value, this.slot, this.other);
}

/// The statements of a graph compiled together, shared by every window onto them.
class GraphProgram {
  final Program program;
  final List<Relation?> relations;
  final List<String> names;
  final List<_Compiled?> _compiled;
  final List<String> parameters;

  /// For every statement, the letters it is drawn along: one on a plane, two in space.
  final List<List<String>> inputs;

  /// Every letter the functions depend on: each is either an axis or a slider.
  final List<String> variables;
  GraphProgram._(
    this.program,
    this.relations,
    this.names,
    this._compiled,
    this.parameters,
    this.inputs,
    this.variables,
  );

  /// The letters on the axes: those of the first function, which the others share.
  List<String> get axes {
    for (var k = 0; k < relations.length; k++) {
      if (relations[k]?.kind == RelationKind.explicit) return inputs[k];
    }
    return const ['x'];
  }

  /// The letters [r] is drawn along. [chosen] is what the user put on the axes; without it the
  /// statement says (`f(t) = …`), and in space the second axis is the next letter it uses that is
  /// not what it gives: `y = 3x + z` lies over x and z.
  static List<String> _axesOf(Relation r, bool threeD, List<String> chosen) {
    if (r.kind != RelationKind.explicit) return r.inputs;
    final free = freeVariables(r.expr, const {});
    String second(String first) {
      for (final letter in ['y', 'z', ...free.toList()..sort()]) {
        if (letter != first && letter != r.output && free.contains(letter)) return letter;
      }
      return r.output == 'y' ? 'z' : 'y';
    }

    if (chosen.isNotEmpty) {
      if (!threeD) return [chosen.first];
      return [chosen.first, chosen.length > 1 ? chosen[1] : second(chosen.first)];
    }
    if (!threeD) return [r.inputs.first];
    return r.inputs.length > 1 ? r.inputs : [r.inputs.first, second(r.inputs.first)];
  }

  /// [r] as a relation between the letters [h] (across) and [v] (up).
  static Relation _onPlane(Relation r, String h, String v) {
    final left = r.left;
    // `f(x) = …` and a bare expression: its value goes up the vertical axis.
    if (left == null) return r;
    if (r.kind == RelationKind.explicit && r.output == v && !freeVariables(r.expr, const {}).contains(v)) {
      return r;
    }
    if (r.kind == RelationKind.inverse && h == 'x' && v == 'y') return r;
    return Relation(
      name: r.name,
      inputs: [h, v],
      comparison: r.comparison,
      kind: RelationKind.implicit,
      expr: Expr(Op.sub, args: [left, r.right]),
      left: left,
      right: r.right,
    );
  }

  /// The letter that goes up a plane when nothing was chosen: what the first statement gives.
  String get vertical {
    for (final r in relations) {
      if (r == null) continue;
      if (r.kind == RelationKind.implicit) return r.inputs.length > 1 ? r.inputs[1] : 'y';
      return r.output ?? 'y';
    }
    return 'y';
  }

  static final _cache = <String, GraphProgram>{};

  factory GraphProgram.of(
    List<String> expressions, {
    bool threeD = false,
    List<String> axes = const [],
  }) {
    // The count is part of the key: no statements and one empty statement join to the same text.
    final key =
        '${threeD ? 3 : 2}\u0000${axes.join(',')}\u0000${expressions.length}\u0000${expressions.join('\u0000')}';
    final known = _cache.remove(key);
    if (known != null) return _cache[key] = known;
    final built = GraphProgram._build(expressions, threeD, axes);
    if (_cache.length >= 48) _cache.remove(_cache.keys.first);
    return _cache[key] = built;
  }

  factory GraphProgram._build(List<String> expressions, bool threeD, List<String> chosen) {
    // Names first: a statement may call one that comes after it.
    final first = [for (final e in expressions) parseRelation(e)];
    final names = List<String>.filled(expressions.length, '');
    final taken = <String>{for (final r in first) ?r?.name};
    var next = 0;
    for (var k = 0; k < first.length; k++) {
      final own = first[k]?.name;
      if (own != null && !names.contains(own)) {
        names[k] = own;
        continue;
      }
      while (next < graphFunctionNames.length && taken.contains(graphFunctionNames[next])) {
        next++;
      }
      names[k] = next < graphFunctionNames.length ? graphFunctionNames[next] : 'f${k + 1}';
      taken.add(names[k]);
    }
    final callable = <String>{
      for (var k = 0; k < first.length; k++)
        if (first[k]?.kind == RelationKind.explicit) names[k],
    };
    final relations = [for (final e in expressions) parseRelation(e, functions: callable)];
    // Both axes of a plane were chosen: every statement is read as a relation between those two
    // letters, whatever it calls them. `x² − y² = a` over x and y is a curve with a to slide,
    // not a function a of x.
    final plane = !threeD && chosen.length >= 2;
    if (plane) {
      for (var k = 0; k < relations.length; k++) {
        final r = relations[k];
        if (r != null) relations[k] = _onPlane(r, chosen[0], chosen[1]);
      }
    }
    final inputs = [for (final r in relations) r == null ? const <String>[] : _axesOf(r, threeD, chosen)];
    final definitions = <String, FunctionDef>{
      for (var k = 0; k < relations.length; k++)
        if (relations[k] case final r? when r.kind == RelationKind.explicit)
          names[k]: FunctionDef(inputs[k], r.expr),
    };
    final program = Program(definitions);
    final compiled = <_Compiled?>[];
    final parameters = <String>{}, variables = <String>{};
    for (var k = 0; k < relations.length; k++) {
      final r = relations[k];
      if (r == null) {
        compiled.add(null);
        continue;
      }
      try {
        final explicit = r.kind == RelationKind.explicit;
        final onPlane = plane && r.kind == RelationKind.implicit;
        final variable = r.kind == RelationKind.implicit ? (onPlane ? chosen[0] : 'x') : inputs[k].first;
        final other = explicit && inputs[k].length > 1 ? inputs[k][1] : (onPlane ? chosen[1] : 'y');
        final f = r.usesComplex
            ? program.compileComplex(r.expr, variable: variable)
            : program.compile(r.expr, variable: variable);
        compiled.add(_Compiled(r, f, program.slot(variable), program.slot(other)));
        if (explicit) {
          final free = freeVariables(r.expr, const {});
          parameters.addAll(free.difference(inputs[k].toSet()));
          variables
            ..addAll(free)
            ..addAll(inputs[k]);
        } else {
          final free = freeVariables(r.expr, const {});
          parameters.addAll(onPlane ? free.difference({chosen[0], chosen[1]}) : r.parameters());
          variables.addAll(free);
        }
        // What a statement gives is a letter that can go on an axis too.
        if (r.output case final output? when !threeD) variables.add(output);
      } on FormatException {
        // Calls itself, or something that is not there: not understood.
        relations[k] = null;
        compiled.add(null);
      }
    }
    return GraphProgram._(
      program,
      relations,
      names,
      compiled,
      (parameters.toList()..sort()).take(GraphSpec.maxParams).toList(),
      inputs,
      (variables.where((v) => v != placeholder).toList()..sort()),
    );
  }

  void apply(Map<String, GraphParam> params) {
    for (final name in parameters) {
      program.set(name, params[name]?.value ?? 1);
    }
  }
}

/// The program of [spec], with its parameters set to the spec's values.
GraphProgram graphProgram(GraphSpec spec) => GraphProgram.of(
  [for (final f in spec.functions) f.expression],
  threeD: spec.threeD,
  axes: spec.axes,
)..apply(spec.params);

/// Whether [text] can be a statement of a graph that already has [others].
bool validStatement(String text, {List<String> others = const [], bool threeD = false}) {
  final program = GraphProgram.of([...others, text], threeD: threeD);
  return program.relations.last != null;
}

// ---------------------------------------------------------------- sampling

/// Samples `value = f(t)` where t runs along an axis of [length] box units and the value is
/// mapped to the other axis of [across] units by [toBox]. Returns runs of (t, value) pairs.
List<List<Offset>> _sample(double Function(double t) at, double length, double across, int samples) {
  // Far enough outside the box that a clipped line still leaves it in the right direction.
  final above = -2 * across, below = 3 * across;
  final runs = <List<Offset>>[];
  var run = <Offset>[];
  void close() {
    if (run.length > 1) runs.add(run);
    run = <Offset>[];
  }

  double? lastT, lastV;
  for (var k = 0; k <= samples; k++) {
    final t = length * k / samples;
    var v = at(t);
    if (!v.isFinite) v = double.nan;
    if (v.isNaN) {
      close();
      lastT = lastV = null;
      continue;
    }
    if (lastV != null) {
      final outside = (v < 0 && lastV > across) || (v > across && lastV < 0);
      var jump = outside;
      if (!jump && (v - lastV).abs() > across) {
        // A real steep stretch passes between its ends; a pole or a step does not.
        final mid = at((t + lastT!) / 2);
        jump = !mid.isFinite || mid < math.min(v, lastV) - 1e-6 || mid > math.max(v, lastV) + 1e-6;
      }
      if (jump) close();
    }
    // Stretches wholly outside the box are not drawn, only the points next to a visible one.
    run.add(Offset(t, v.clamp(above, below)));
    lastT = t;
    lastV = v;
  }
  close();
  return [
    for (final r in runs)
      if (r.any((p) => p.dy >= 0 && p.dy <= across)) r,
  ];
}

List<List<Offset>> _swapped(List<List<Offset>> runs) => [
  for (final run in runs) [for (final p in run) Offset(p.dy, p.dx)],
];

/// A zero of [f] between [a] and [b], where it has opposite signs.
double _bisect(double Function(double) f, double a, double b) {
  var fa = f(a);
  for (var k = 0; k < 60; k++) {
    final m = (a + b) / 2, fm = f(m);
    if (fm == 0 || !fm.isFinite) return m;
    if ((fm < 0) == (fa < 0)) {
      a = m;
      fa = fm;
    } else {
      b = m;
    }
  }
  return (a + b) / 2;
}

/// Where [f] is largest between [a] and [b] (smallest with [sign] -1).
double _turn(double Function(double) f, double a, double b, double sign) {
  const ratio = 0.6180339887498949;
  var c = b - ratio * (b - a), d = a + ratio * (b - a);
  var fc = sign * f(c), fd = sign * f(d);
  for (var k = 0; k < 48; k++) {
    if (fc > fd) {
      b = d;
      d = c;
      fd = fc;
      c = b - ratio * (b - a);
      fc = sign * f(c);
    } else {
      a = c;
      c = d;
      fc = fd;
      d = a + ratio * (b - a);
      fd = sign * f(d);
    }
  }
  return (a + b) / 2;
}

/// Zeros of [f] in [lo]..[hi], found on [steps] samples and refined. Poles are not zeros.
List<double> _zeros(double Function(double) f, double lo, double hi, int steps) {
  final found = <double>[];
  final dx = (hi - lo) / steps;
  var px = lo, py = f(lo);
  for (var k = 1; k <= steps && found.length < 40; k++) {
    final x = lo + dx * k, y = f(x);
    if (py == 0 && py.isFinite) {
      if (found.isEmpty || (found.last - px).abs() > dx / 2) found.add(px);
    } else if (y.isFinite && py.isFinite && (y < 0) != (py < 0) && y != 0) {
      final root = _bisect(f, px, x);
      final value = f(root);
      // Across a pole the sign changes too, but the value there is anything but small.
      if (value.isFinite && value.abs() <= 1e-6 * math.max(1.0, math.max(y.abs(), py.abs()))) {
        found.add(root);
      }
    }
    px = x;
    py = y;
  }
  return found;
}

/// The period of [e] in [variable], 0 when it does not depend on it, null when it does not repeat.
double? _period(Expr e, String variable, Program program) {
  switch (e.op) {
    case Op.number || Op.constant:
      return 0;
    case Op.variable:
      return e.name == variable ? null : 0;
    case Op.integral || Op.limit || Op.series || Op.derivative:
      return freeVariables(e, const {}).contains(variable) ? null : 0;
    default:
      break;
  }
  const full = {'sin', 'sen', 'cos', 'sec', 'csc', 'cosec'};
  const half = {'tan', 'tg', 'cot', 'cotg', 'ctg'};
  if (e.op == Op.call && e.args.length == 1 && (full.contains(e.name) || half.contains(e.name))) {
    final inner = _period(e.args.single, variable, program);
    if (inner != null) return inner;
    // A straight line inside: the period follows from its slope.
    try {
      final g = program.compile(e.args.single, variable: variable);
      final slot = program.slot(variable);
      final kept = program.env[slot];
      double at(double x) {
        program.env[slot] = x;
        return g(program.env);
      }

      final slope = at(1) - at(0);
      final straight =
          (at(2) - at(1) - slope).abs() < 1e-9 && (at(-3.5) - at(0) + 3.5 * slope).abs() < 1e-9;
      program.env[slot] = kept;
      if (!straight || !slope.isFinite || slope.abs() < 1e-9) return null;
      return (full.contains(e.name) ? 2 * math.pi : math.pi) / slope.abs();
    } on FormatException {
      return null;
    }
  }
  double? total = 0;
  for (final a in e.args) {
    final p = _period(a, variable, program);
    if (p == null) return null;
    if (p == 0) continue;
    if (total == 0) {
      total = p;
      continue;
    }
    // The shortest stretch both fit into a whole number of times.
    double? common;
    for (var m = 1; m <= 12 && common == null; m++) {
      final n = total! * m / p;
      if ((n - n.roundToDouble()).abs() < 1e-9 && n.round() >= 1) common = total * m;
    }
    if (common == null) return null;
    total = common;
  }
  return total;
}

GraphPlot _plot(GraphSpec spec) {
  final draft = graphDraft;
  final w = spec.size.width, h = spec.size.height;
  final xRange = spec.xMax - spec.xMin, yRange = spec.yMax - spec.yMin;
  final program = graphProgram(spec);
  final env = program.program;
  final xTicks = _ticks(spec.xMin, spec.xMax, w), yTicks = _ticks(spec.yMin, spec.yMax, h);

  final first = program.relations.whereType<Relation>().firstOrNull;
  final firstIndex = first == null ? 0 : program.relations.indexOf(first);
  final along = first == null ? const ['x'] : program.inputs[firstIndex];
  final alongName = first == null || first.kind != RelationKind.explicit ? 'x' : along.first;
  final onPlane = !spec.threeD && spec.axes.length >= 2;
  final xName = onPlane ? spec.axes[0] : alongName;
  final yName = onPlane
      ? spec.axes[1]
      : first == null || first.kind != RelationKind.explicit
      ? 'y'
      : (first.output ?? '${program.names[firstIndex]}(${along.join(', ')})');

  if (spec.threeD) {
    final (faces, axes) = _space(spec, program, draft);
    return GraphPlot(
      [for (final _ in spec.functions) const []],
      xTicks,
      yTicks,
      functions: [
        for (var k = 0; k < spec.functions.length; k++)
          PlottedFunction(relation: program.relations[k], name: program.names[k]),
      ],
      parameters: program.parameters,
      xName: xName,
      yName: along.length > 1 ? along[1] : 'y',
      faces: faces,
      axes: axes,
      draft: draft,
    );
  }

  // Four samples to a unit of the page when at rest: the page is zoomed into, and a curve drawn
  // from fewer shows its corners.
  final samples = ((draft ? w * 1.5 : w * 4).round()).clamp(draft ? 64 : 256, draft ? 800 : 3200);
  double toY(double value) => (spec.yMax - value) / yRange * h;
  double toX(double value) => (value - spec.xMin) / xRange * w;

  /// The statement [k] as a function of the graph's x, when it is one.
  double Function(double)? plain(int k) {
    final c = program._compiled[k];
    if (c == null || c.relation.kind != RelationKind.explicit) return null;
    return (x) {
      env.env[c.slot] = x;
      return c.value(env.env);
    };
  }

  /// The statement [k] solved for y, when y stands in it only as a multiple of itself (2y = 4x,
  /// 4x² − 3x = 2y): it is a function of x like any other, with points worth marking.
  double Function(double)? solved(int k) {
    final c = program._compiled[k];
    if (c == null || c.relation.kind != RelationKind.implicit) return null;
    double side(double x, double y) {
      env.env[c.slot] = x;
      env.env[c.other] = y;
      return c.value(env.env);
    }

    var checked = false;
    for (final t in const [0.13, 0.41, 0.77]) {
      final x = spec.xMin + t * xRange;
      final at0 = side(x, 0), at1 = side(x, 1), at2 = side(x, 2), far = side(x, -3.5);
      if (!at0.isFinite || !at1.isFinite || !at2.isFinite || !far.isFinite) continue;
      final slope = at1 - at0;
      final tolerance = 1e-9 * math.max(1.0, at0.abs() + slope.abs());
      if (slope.abs() <= tolerance) return null;
      if ((at2 - at0 - 2 * slope).abs() > tolerance || (far - at0 + 3.5 * slope).abs() > 4 * tolerance) {
        return null;
      }
      checked = true;
    }
    if (!checked) return null;
    return (x) {
      final at0 = side(x, 0), slope = side(x, 1) - at0;
      return slope == 0 ? double.nan : -at0 / slope;
    };
  }

  /// Every other statement that is a function of x, for where [k] crosses it.
  List<double Function(double)?> others(int k) => [
    for (var j = 0; j < spec.functions.length; j++)
      if (j != k) plain(j) ?? solved(j),
  ];

  /// Every letter the statement [k] depends on, through the functions it calls too.
  Set<String> uses(int k, Set<int> seen) {
    final r = program.relations[k];
    if (r == null || !seen.add(k)) return const {};
    final letters = {...freeVariables(r.expr, const {})};
    for (final n in r.expr.nodes) {
      if (n.op != Op.user) continue;
      final called = program.names.indexOf(n.name);
      if (called >= 0) letters.addAll(uses(called, seen));
    }
    return letters;
  }

  final window =
      '$w,$h,${spec.xMin},${spec.xMax},${spec.yMin},${spec.yMax},${spec.holes},${spec.axes.join()},'
      '${[for (final f in spec.functions) f.expression].join('\u0000')}';

  /// Everything the curve of statement [k] is made from: the window, the statements, how it is
  /// shown, and the values of the parameters it depends on (and of no others).
  String curveKey(int k) {
    final f = spec.functions[k];
    final letters = uses(k, {});
    return '$window\u0000$k,${f.derivative},${f.area},${f.areaFrom},${f.areaTo},'
        '${[for (final name in program.parameters)
          if (letters.contains(name)) '$name=${spec.params[name]?.value ?? 1}'].join(',')}';
  }

  final plotted = <PlottedFunction>[];
  for (var k = 0; k < spec.functions.length; k++) {
    final c = program._compiled[k];
    final settings = spec.functions[k];
    // Every statement gets the same share of work, however heavy the one before it was.
    env.refuel();
    if (c == null) {
      plotted.add(PlottedFunction(name: program.names[k]));
      continue;
    }
    final r = c.relation;
    var runs = const <List<Offset>>[], region = const <List<Offset>>[];
    var derivative = const <List<Offset>>[], area = const <List<Offset>>[];
    var holes = const <Offset>[];
    var points = const <PointOfInterest>[];
    double? areaValue;
    // A curve that was worked out for this window and these values is not worked out again:
    // while one parameter is slid, only the statements it is in are sampled anew, and the
    // others keep the full detail they had at rest.
    final key = curveKey(k);
    final kept = _curves.remove('0$key') ?? (draft ? _curves.remove('1$key') : null);
    if (kept != null) {
      _curves[kept.draft ? '1$key' : '0$key'] = kept;
      runs = kept.runs;
      region = kept.region;
      derivative = kept.derivative;
      area = kept.area;
      areaValue = kept.areaValue;
      holes = kept.holes;
    }
    if (kept == null) {
      switch (r.kind) {
        case RelationKind.explicit:
          final f = plain(k)!;
          runs = _sample((px) => toY(f(spec.xMin + px / w * xRange)), w, h, samples);
          if (r.isInequality) {
            final edge = r.comparison.startsWith('<') ? 3 * h : -2 * h;
            region = [
              for (final run in runs) [...run, Offset(run.last.dx, edge), Offset(run.first.dx, edge)],
            ];
          }
          if (settings.derivative && !r.isInequality) {
            final d = env.derivativeOf(c.value, c.slot);
            derivative = _sample(
              (px) {
                env.env[c.slot] = spec.xMin + px / w * xRange;
                return toY(d(env.env));
              },
              w,
              h,
              samples ~/ 2,
            );
          }
          if (settings.area && !r.isInequality) {
            final from = math.min(settings.areaFrom, settings.areaTo);
            final to = math.max(settings.areaFrom, settings.areaTo);
            areaValue = env.integrate(c.value, c.slot, settings.areaFrom, settings.areaTo);
            final zero = toY(0).clamp(-2 * h, 3 * h);
            final lo = toX(from).clamp(0.0, w), hi = toX(to).clamp(0.0, w);
            if (hi - lo > 0.5) {
              final inside = _sample(
                (t) => toY(f(spec.xMin + (lo + t) / w * xRange)),
                hi - lo,
                h,
                ((hi - lo) / 2).round().clamp(8, 400),
              );
              area = [
                for (final run in inside)
                  [
                    Offset(lo + run.first.dx, zero),
                    for (final p in run) Offset(lo + p.dx, p.dy),
                    Offset(lo + run.last.dx, zero),
                  ],
              ];
            }
          }
          if (spec.holes && !r.isInequality && !draft) holes = _holes(r.expr, f, spec, program, c.slot);
        case RelationKind.inverse:
          double g(double y) {
            env.env[c.slot] = y;
            return c.value(env.env);
          }
          final sideways = _sample(
            (py) => toX(g(spec.yMax - py / h * yRange)),
            h,
            w,
            (samples * h / w).round().clamp(64, 1600),
          );
          runs = _swapped(sideways);
          if (r.isInequality) {
            final edge = r.comparison.startsWith('<') ? -2 * w : 3 * w;
            region = [
              for (final run in runs) [...run, Offset(edge, run.last.dy), Offset(edge, run.first.dy)],
            ];
          }
        case RelationKind.implicit:
          (runs, region) = _implicit(c, spec, env, draft);
      }
      if (_curves.length >= 160) _curves.remove(_curves.keys.first);
      _curves[draft ? '1$key' : '0$key'] = _Curve(runs, region, derivative, area, areaValue, holes, draft);
    }
    // What is worth reading off depends on the other curves too, and is quick to find. The edge
    // of an inequality has its turning points and crossings like any curve. They are found while
    // the graph is being changed as well, so that they move with it instead of going away
    // until it rests.
    if (spec.points) {
      switch (r.kind) {
        case RelationKind.explicit:
          points = _points(k, r, plain(k)!, spec, program, others(k));
        case RelationKind.implicit:
          final f = solved(k);
          points = f != null ? _points(k, r, f, spec, program, others(k)) : _curvePoints(c, spec, env, others(k));
        case RelationKind.inverse:
          break;
      }
    }
    plotted.add(
      PlottedFunction(
        relation: r,
        name: program.names[k],
        runs: runs,
        derivative: derivative,
        region: region,
        area: area,
        areaValue: areaValue,
        holes: holes,
        points: points,
      ),
    );
  }
  return GraphPlot(
    [for (final p in plotted) p.runs],
    xTicks,
    yTicks,
    functions: plotted,
    parameters: program.parameters,
    xName: xName,
    yName: yName,
    draft: draft,
  );
}

/// The points worth reading off a curve that is not a function of x (a circle, x² − y² = a):
/// where it crosses the two axes, and where it crosses the functions in [others].
List<PointOfInterest> _curvePoints(_Compiled c, GraphSpec spec, Program env, List<double Function(double)?> others) {
  double side(double x, double y) {
    env.env[c.slot] = x;
    env.env[c.other] = y;
    return c.value(env.env);
  }

  const steps = 360;
  final dx = (spec.xMax - spec.xMin) / steps, dy = (spec.yMax - spec.yMin) / steps;
  final found = <PointOfInterest>[];
  void add(double x, double y, PointKind kind) {
    if (!x.isFinite || !y.isFinite || found.length >= 60) return;
    if (y < spec.yMin || y > spec.yMax || x < spec.xMin || x > spec.xMax) return;
    if (found.any((p) => (p.x - x).abs() < dx / 4 && (p.y - y).abs() < dy / 4)) return;
    // A zero that is only nearly one reads as zero.
    double tidy(double v, double step) => v.abs() < step * 1e-6 ? 0 : v;
    final px = tidy(x, dx), py = tidy(y, dy);
    found.add(PointOfInterest(px, py, kind, '(${formatValue(px)}, ${formatValue(py)})'));
  }

  // Slightly off the axis counts as on it: a curve that only touches an axis has no change of
  // sign to find, and is looked for where its side is smallest.
  List<double> crossings(double Function(double) f, double lo, double hi) {
    final step = (hi - lo) / steps;
    final roots = _zeros(f, lo, hi, steps);
    for (var k = 1; k < steps; k++) {
      final t = lo + step * k;
      final a = f(t - step).abs(), b = f(t).abs(), d = f(t + step).abs();
      if (!(b <= a && b <= d && (b < a || b < d))) continue;
      final low = _turn((v) => f(v).abs(), t - step, t + step, -1);
      final value = f(low).abs();
      if (value.isFinite && value <= 1e-7 * math.max(1.0, math.max(a, d))) roots.add(low);
    }
    return roots;
  }

  for (final x in crossings((x) => side(x, 0), spec.xMin, spec.xMax)) {
    add(x, 0, PointKind.zero);
  }
  for (final y in crossings((y) => side(0, y), spec.yMin, spec.yMax)) {
    add(0, y, PointKind.intercept);
  }
  for (final g in others) {
    if (g == null) continue;
    double along(double x) {
      final y = g(x);
      return y.isFinite ? side(x, y) : double.nan;
    }

    for (final x in _zeros(along, spec.xMin, spec.xMax, steps)) {
      add(x, g(x), PointKind.crossing);
    }
  }
  return found;
}

/// Where the denominators of [e] vanish but the function has one value from both sides.
List<Offset> _holes(
  Expr e,
  double Function(double) f,
  GraphSpec spec,
  GraphProgram program,
  int slot,
) {
  final env = program.program;
  final candidates = <double>[];
  final denominators = [
    for (final n in e.nodes)
      if (n.op == Op.div)
        n.args[1]
      else if (n.op == Op.pow && n.args[1].op == Op.neg)
        n.args[0],
  ];
  final variable = program.program;
  for (final d in denominators.take(6)) {
    final Compiled g;
    try {
      g = variable.compile(d);
    } on FormatException {
      continue;
    }
    double at(double x) {
      env.env[slot] = x;
      return g(env.env);
    }

    const steps = 240;
    candidates.addAll(_zeros(at, spec.xMin, spec.xMax, steps));
    // A denominator may touch zero without crossing it: (x - 1)^2.
    final dx = (spec.xMax - spec.xMin) / steps;
    for (var k = 1; k < steps; k++) {
      final x = spec.xMin + dx * k;
      final a = at(x - dx).abs(), b = at(x).abs(), c = at(x + dx).abs();
      if (b <= a && b <= c && (b < a || b < c)) {
        final low = _turn((t) => at(t).abs(), x - dx, x + dx, -1);
        if (at(low).abs() < 1e-9) candidates.add(low);
      }
    }
  }
  final holes = <Offset>[];
  final step = (spec.xMax - spec.xMin) * 1e-6;
  for (final x in candidates) {
    final here = f(x), l = f(x - step), r = f(x + step);
    if (!l.isFinite || !r.isFinite) continue;
    if ((l - r).abs() > 1e-3 * math.max(1.0, l.abs())) continue;
    final y = (l + r) / 2;
    if (here.isFinite && (here - y).abs() < 1e-3 * math.max(1.0, y.abs())) continue;
    final at = graphToBox(spec, x, y);
    if (at.dy < 0 || at.dy > spec.size.height) continue;
    if (holes.every((o) => (o - at).distance > 2)) holes.add(at);
  }
  return holes;
}

List<PointOfInterest> _points(
  int index,
  Relation r,
  double Function(double) f,
  GraphSpec spec,
  GraphProgram program,
  List<double Function(double)?> others,
) {
  final lo = spec.xMin, hi = spec.xMax;
  const steps = 480;
  final dx = (hi - lo) / steps;
  final variable = r.inputs.first;
  var period = _period(r.expr, variable, program.program);
  if (period != null && period > 0) {
    // Only believed once the function really repeats.
    for (final x in [lo + 0.137 * (hi - lo), lo + 0.611 * (hi - lo), 0.3]) {
      final a = f(x), b = f(x + period!);
      if (a.isFinite != b.isFinite || (a.isFinite && (a - b).abs() > 1e-7 * math.max(1.0, a.abs()))) {
        period = null;
        break;
      }
    }
  }
  final repeats = period != null && period > 0;
  final inPi = repeats && piMultiple(period) != null;

  String place(double x, double y, {bool repeating = true}) {
    String number(double v) => (inPi ? piMultiple(v) : null) ?? formatValue(v);
    if (!repeats || !repeating) return '(${number(x)}, ${formatValue(y)})';
    // The one in the first period stands for all of them.
    var base = x - (x / period!).floorToDouble() * period;
    if ((base - period).abs() < 1e-9 * period) base = 0;
    return '(${number(base)}${_periodSuffix(period)}, ${formatValue(y)})';
  }

  final found = <PointOfInterest>[];
  void add(double x, double y, PointKind kind, {bool repeating = true}) {
    if (!x.isFinite || !y.isFinite || found.length >= 60) return;
    if (found.any((p) => (p.x - x).abs() < dx / 4 && (p.y - y).abs() < 1e-6 * math.max(1.0, y.abs()))) {
      return;
    }
    found.add(PointOfInterest(x, y, kind, place(x, y, repeating: repeating)));
  }

  for (final x in _zeros(f, lo, hi, steps)) {
    add(x, 0, PointKind.zero);
  }
  var a = f(lo), b = f(lo + dx);
  for (var k = 2; k <= steps; k++) {
    final c = f(lo + dx * k);
    if (a.isFinite && b.isFinite && c.isFinite) {
      final scale = 1e-12 * math.max(1.0, b.abs());
      final up = b - a > scale && b - c > scale, down = a - b > scale && c - b > scale;
      if (up || down) {
        final x = _turn(f, lo + dx * (k - 2), lo + dx * k, up ? 1 : -1);
        final y = f(x);
        // A corner of a jump is not a turning point: the function has to be near on both sides.
        if ((y - b).abs() <= (b - a).abs() + (b - c).abs() + scale) {
          add(x, y, up ? PointKind.maximum : PointKind.minimum);
        }
      }
    }
    a = b;
    b = c;
  }
  for (final g in others) {
    if (g == null) continue;
    for (final x in _zeros((x) => f(x) - g(x), lo, hi, steps)) {
      add(x, f(x), PointKind.crossing, repeating: false);
    }
  }
  // Last, so that a zero or a turning point on the axis is named as what it is.
  if (lo <= 0 && hi >= 0) add(0, f(0), PointKind.intercept, repeating: false);
  return [
    for (final p in found)
      if (p.y >= spec.yMin && p.y <= spec.yMax) p,
  ];
}

/// The curve and the region of `F(x, y) ⋚ 0`, from the signs of F on a grid over the box.
(List<List<Offset>>, List<List<Offset>>) _implicit(
  _Compiled c,
  GraphSpec spec,
  Program env,
  bool draft,
) {
  final w = spec.size.width, h = spec.size.height;
  final cell = draft ? 7.0 : 2.0;
  final nx = (w / cell).ceil().clamp(8, draft ? 110 : 420);
  final ny = (h / cell).ceil().clamp(8, draft ? 110 : 420);
  final values = List<double>.filled((nx + 1) * (ny + 1), 0);
  for (var j = 0; j <= ny; j++) {
    env.env[c.other] = spec.yMax - (spec.yMax - spec.yMin) * j / ny;
    for (var i = 0; i <= nx; i++) {
      env.env[c.slot] = spec.xMin + (spec.xMax - spec.xMin) * i / nx;
      values[j * (nx + 1) + i] = c.value(env.env);
    }
  }
  final r = c.relation;
  // Inside is where the statement holds; for an equation, where F is negative.
  final below = !r.comparison.startsWith('>');
  bool inside(double v) => below ? v < 0 : v > 0;
  Offset corner(int i, int j) => Offset(w * i / nx, h * j / ny);
  // Always from the lower grid index to the higher, so neighbouring cells get the same point.
  Offset cross(int i0, int j0, int i1, int j1) {
    if (i0 > i1 || j0 > j1) return cross(i1, j1, i0, j0);
    final a = values[j0 * (nx + 1) + i0], b = values[j1 * (nx + 1) + i1];
    final t = (a / (a - b)).clamp(0.0, 1.0);
    return Offset.lerp(corner(i0, j0), corner(i1, j1), t)!;
  }

  final segments = <(Offset, Offset)>[];
  final region = <List<Offset>>[];
  for (var j = 0; j < ny; j++) {
    int? fullFrom;
    void flush(int to) {
      if (fullFrom == null) return;
      region.add([corner(fullFrom!, j), corner(to, j), corner(to, j + 1), corner(fullFrom!, j + 1)]);
      fullFrom = null;
    }

    for (var i = 0; i < nx; i++) {
      const di = [0, 1, 1, 0], dj = [0, 0, 1, 1];
      final v = [for (var n = 0; n < 4; n++) values[(j + dj[n]) * (nx + 1) + i + di[n]]];
      if (v.any((x) => !x.isFinite)) {
        flush(i);
        continue;
      }
      final ins = [for (final x in v) inside(x)];
      if (ins.every((x) => x)) {
        fullFrom ??= i;
        continue;
      }
      flush(i);
      if (!ins.contains(true)) continue;
      final outline = <Offset>[], crossings = <Offset>[];
      for (var n = 0; n < 4; n++) {
        final m = (n + 1) % 4;
        if (ins[n]) outline.add(corner(i + di[n], j + dj[n]));
        if (ins[n] != ins[m]) {
          final p = cross(i + di[n], j + dj[n], i + di[m], j + dj[m]);
          outline.add(p);
          crossings.add(p);
        }
      }
      if (r.isInequality) region.add(outline);
      for (var n = 0; n + 1 < crossings.length; n += 2) {
        // Touching a corner of the grid gives a segment of no length.
        if (crossings[n] != crossings[n + 1]) segments.add((crossings[n], crossings[n + 1]));
      }
    }
    flush(nx);
  }
  return (_chain(segments), r.isInequality ? region : const []);
}

/// Loose segments joined end to end into lines, so a dashed pattern runs along the curve.
List<List<Offset>> _chain(List<(Offset, Offset)> segments) {
  final at = <Offset, List<int>>{};
  for (var k = 0; k < segments.length; k++) {
    at.putIfAbsent(segments[k].$1, () => []).add(k);
    at.putIfAbsent(segments[k].$2, () => []).add(k);
  }
  final used = List<bool>.filled(segments.length, false);
  final lines = <List<Offset>>[];
  for (var k = 0; k < segments.length; k++) {
    if (used[k]) continue;
    used[k] = true;
    final line = [segments[k].$1, segments[k].$2];
    for (final forward in [true, false]) {
      while (true) {
        final tip = forward ? line.last : line.first;
        final next = at[tip]!.where((n) => !used[n]).firstOrNull;
        if (next == null) break;
        used[next] = true;
        final other = segments[next].$1 == tip ? segments[next].$2 : segments[next].$1;
        forward ? line.add(other) : line.insert(0, other);
      }
    }
    lines.add(line);
  }
  return lines;
}

// ---------------------------------------------------------------- space

/// Where the point ([x], [y], [z]), each from -1 to 1 across its axis, lies in the box of [spec],
/// and how far from the eye.
(Offset, double) _project(GraphSpec spec, double x, double y, double z) {
  final cy = math.cos(spec.yaw), sy = math.sin(spec.yaw);
  final cp = math.cos(spec.pitch), sp = math.sin(spec.pitch);
  final rx = x * cy - y * sy, ry = x * sy + y * cy;
  final size = math.min(spec.size.width, spec.size.height) * 0.3;
  return (Offset(spec.size.width / 2 + rx * size, spec.size.height / 2 - (z * cp + ry * sp) * size), ry * cp - z * sp);
}

/// A point of a surface, in graph units.
typedef _SpacePoint = (double, double, double);

/// The part of [shape] at or below [level] ([side] 1) or at or above it ([side] -1). Where an
/// edge crosses the level is searched on the surface itself, [height], in [steps] halvings: a
/// steep surface does not cross where a straight line between the two ends would.
List<_SpacePoint> _cutAt(
  List<_SpacePoint> shape,
  double level,
  int side,
  double Function(double x, double y) height,
  int steps,
) {
  final kept = <_SpacePoint>[];
  for (var m = 0; m < shape.length; m++) {
    final a = shape[m], b = shape[(m + 1) % shape.length];
    final aIn = (a.$3 - level) * side <= 0, bIn = (b.$3 - level) * side <= 0;
    if (aIn) kept.add(a);
    if (aIn == bIn) continue;
    // Always from the end that is kept, so both cells of an edge find one place.
    var lo = aIn ? a : b, hi = aIn ? b : a;
    for (var step = steps; step > 0; step--) {
      final x = (lo.$1 + hi.$1) / 2, y = (lo.$2 + hi.$2) / 2;
      final v = height(x, y);
      if (v.isFinite && (v - level) * side <= 0) {
        lo = (x, y, v);
      } else {
        hi = (x, y, v.isFinite ? v : hi.$3);
      }
    }
    final t = ((level - lo.$3) / (hi.$3 - lo.$3)).clamp(0.0, 1.0);
    kept.add((lo.$1 + (hi.$1 - lo.$1) * t, lo.$2 + (hi.$2 - lo.$2) * t, level));
  }
  return kept;
}

(List<SurfaceFace>, List<SpaceAxis>) _space(GraphSpec spec, GraphProgram program, bool draft) {
  final env = program.program;
  final n = draft ? 20 : 56;
  final faces = <SurfaceFace>[];
  final zRange = spec.zMax - spec.zMin;
  for (var k = 0; k < program._compiled.length; k++) {
    final c = program._compiled[k];
    if (c == null || c.relation.kind != RelationKind.explicit || c.relation.isInequality) continue;
    env.refuel();
    final heights = List<double>.filled((n + 1) * (n + 1), double.nan);
    for (var j = 0; j <= n; j++) {
      env.env[c.other] = spec.yMin + (spec.yMax - spec.yMin) * j / n;
      for (var i = 0; i <= n; i++) {
        env.env[c.slot] = spec.xMin + (spec.xMax - spec.xMin) * i / n;
        heights[j * (n + 1) + i] = c.value(env.env);
      }
    }
    double height(double x, double y) {
      env.env[c.slot] = x;
      env.env[c.other] = y;
      return c.value(env.env);
    }

    final xRange = spec.xMax - spec.xMin, yRange = spec.yMax - spec.yMin;
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < n; i++) {
        final z = [
          heights[j * (n + 1) + i],
          heights[j * (n + 1) + i + 1],
          heights[(j + 1) * (n + 1) + i + 1],
          heights[(j + 1) * (n + 1) + i],
        ];
        final defined = z.where((v) => v.isFinite).length;
        if (defined == 0) continue;
        const di = [0, 1, 1, 0], dj = [0, 0, 1, 1];
        final x = [for (var m = 0; m < 4; m++) spec.xMin + xRange * (i + di[m]) / n];
        final y = [for (var m = 0; m < 4; m++) spec.yMin + yRange * (j + dj[m]) / n];

        // The part of the cell where the function has a value: where it stops having one between
        // two corners, the edge is followed up to that place rather than dropping the whole cell.
        // Always searched from the corner with a value, so both cells of an edge find one place.
        _SpacePoint last(int from, int to) {
          var lo = (x[from], y[from], z[from]);
          var hx = x[to], hy = y[to];
          // Towards a pole the surface leaves the box first: followed to there, so that it ends
          // where it really does and not in a wall at the pole.
          final inside = z[from] >= spec.zMin && z[from] <= spec.zMax;
          // The side of the box it left through, when that is what stopped the search.
          double? through;
          for (var step = draft ? 4 : 10; step > 0; step--) {
            final mx = (lo.$1 + hx) / 2, my = (lo.$2 + hy) / 2;
            final v = height(mx, my);
            if (v.isFinite && (!inside || (v >= spec.zMin && v <= spec.zMax))) {
              lo = (mx, my, v);
            } else {
              hx = mx;
              hy = my;
              through = v.isNaN ? null : (v > spec.zMax ? spec.zMax : spec.zMin);
            }
          }
          // That close to a pole the height found is still far from the side: the side it is.
          return through == null ? lo : (lo.$1, lo.$2, through);
        }

        var shape = <_SpacePoint>[];
        for (var m = 0; m < 4; m++) {
          final next = (m + 1) % 4;
          if (z[m].isFinite) shape.add((x[m], y[m], z[m]));
          if (defined < 4 && z[m].isFinite != z[next].isFinite) {
            shape.add(z[m].isFinite ? last(m, next) : last(next, m));
          }
        }

        var low = double.infinity, high = double.negativeInfinity;
        for (final p in shape) {
          low = math.min(low, p.$3);
          high = math.max(high, p.$3);
        }
        // Faces wholly above or below what the vertical axis shows are left out.
        if (low > spec.zMax || high < spec.zMin) continue;
        // From above the box to below it within one cell, and the middle is not in between: the
        // function jumps there (1/x), and a wall would join what does not belong together.
        if (defined == 4 && high > spec.zMax && low < spec.zMin) {
          final middle = height((x[0] + x[2]) / 2, (y[0] + y[2]) / 2);
          if (!(middle >= low && middle <= high)) continue;
        }
        // Cut where the surface leaves the box, straight along the top and the bottom.
        if (high > spec.zMax) shape = _cutAt(shape, spec.zMax, 1, height, draft ? 2 : 6);
        if (low < spec.zMin) shape = _cutAt(shape, spec.zMin, -1, height, draft ? 2 : 6);
        if (shape.length < 3) continue;

        final corners = <Offset>[];
        var depth = 0.0;
        // The way the face is turned, from all of its corners.
        var nx = 0.0, ny = 0.0, nz = 0.0;
        final scaled = [
          for (final p in shape)
            (
              (p.$1 - spec.xMin) / xRange * 2 - 1,
              (p.$2 - spec.yMin) / yRange * 2 - 1,
              (p.$3 - spec.zMin) / zRange * 2 - 1,
            ),
        ];
        for (var m = 0; m < scaled.length; m++) {
          final p = scaled[m], q = scaled[(m + 1) % scaled.length];
          final (at, far) = _project(spec, p.$1, p.$2, p.$3);
          corners.add(at);
          depth += far / scaled.length;
          nx += (p.$2 - q.$2) * (p.$3 + q.$3);
          ny += (p.$3 - q.$3) * (p.$1 + q.$1);
          nz += (p.$1 - q.$1) * (p.$2 + q.$2);
        }
        final length = math.sqrt(nx * nx + ny * ny + nz * nz);
        if (!(length > 0) || !length.isFinite) continue;
        // Lit from above and a little from the side, by the slope of the face.
        final light = (nz + 0.35 * nx - 0.2 * ny) / length;
        faces.add(SurfaceFace(corners, depth, light.clamp(0.0, 1.4) / 1.4, k));
      }
    }
  }
  faces.sort((a, b) => b.depth.compareTo(a.depth));

  // The three edges of the box that meet at its far bottom corner.
  final corner = [
    for (final x in const [-1.0, 1.0])
      for (final y in const [-1.0, 1.0]) (x, y, _project(spec, x, y, -1).$2),
  ].reduce((a, b) => a.$3 > b.$3 ? a : b);
  Offset at(double x, double y, double z) => _project(spec, x, y, z).$1;
  final first = program.relations.whereType<Relation>().firstOrNull;
  final along = program.axes;
  final names = first != null && first.kind == RelationKind.explicit
      ? [along.first, along.length > 1 ? along[1] : 'y', first.output ?? 'z']
      : const ['x', 'y', 'z'];
  final axes = [
    SpaceAxis(
      at(-corner.$1, corner.$2, -1),
      at(corner.$1, corner.$2, -1),
      names[0],
      formatValue(corner.$1 > 0 ? spec.xMin : spec.xMax),
      formatValue(corner.$1 > 0 ? spec.xMax : spec.xMin),
    ),
    SpaceAxis(
      at(corner.$1, -corner.$2, -1),
      at(corner.$1, corner.$2, -1),
      names[1],
      formatValue(corner.$2 > 0 ? spec.yMin : spec.yMax),
      formatValue(corner.$2 > 0 ? spec.yMax : spec.yMin),
    ),
    SpaceAxis(
      at(corner.$1, corner.$2, -1),
      at(corner.$1, corner.$2, 1),
      names[2],
      formatValue(spec.zMin),
      formatValue(spec.zMax),
    ),
  ];
  return (faces, axes);
}

/// Where the graph value ([x], [y]) lies in the box of [spec].
Offset graphToBox(GraphSpec spec, double x, double y) => Offset(
  (x - spec.xMin) / (spec.xMax - spec.xMin) * spec.size.width,
  (spec.yMax - y) / (spec.yMax - spec.yMin) * spec.size.height,
);

/// The graph value at [at], a point of the box of [spec].
Offset boxToGraph(GraphSpec spec, Offset at) => Offset(
  spec.xMin + at.dx / spec.size.width * (spec.xMax - spec.xMin),
  spec.yMax - at.dy / spec.size.height * (spec.yMax - spec.yMin),
);

/// The marked point of [spec] nearest to [at] (in the box), within [reach].
PointOfInterest? pointOfInterestAt(GraphSpec spec, Offset at, double reach) {
  if (spec.threeD || !spec.points) return null;
  PointOfInterest? best;
  var nearest = reach;
  for (final f in plotGraph(spec).functions) {
    for (final p in f.points) {
      final d = (graphToBox(spec, p.x, p.y) - at).distance;
      if (d <= nearest) {
        best = p;
        nearest = d;
      }
    }
  }
  return best;
}

/// [spec] with the coordinates of [point] shown if they were hidden, and hidden if shown.
GraphSpec togglePin(GraphSpec spec, PointOfInterest point) {
  final at = Offset(point.x, point.y);
  final tolerance = (spec.xMax - spec.xMin) * 1e-3;
  final kept = [
    for (final p in spec.pins)
      if ((p - at).distance > tolerance) p,
  ];
  if (kept.length == spec.pins.length && kept.length < GraphSpec.maxPins) kept.add(at);
  return spec.copyWith(pins: kept);
}

/// Whether the coordinates of [point] are shown.
/// [after] with the coordinates that were shown in [before] moved to where their points now
/// are. A point is taken for the same one when it is the same kind of point of the same
/// statement, counted from the left: the minimum of a parabola stays its minimum while a
/// parameter is slid. A point that is gone for now keeps its place and shows again there.
GraphSpec carryPins(GraphSpec before, GraphSpec after) {
  if (before.pins.isEmpty || after.threeD || before.threeD) return after;
  final was = plotGraph(before).functions, now = plotGraph(after).functions;
  final tolerance = (before.xMax - before.xMin) * 1e-3;
  final pins = <Offset>[];
  for (final pin in before.pins) {
    Offset? moved;
    for (var k = 0; k < was.length && k < now.length && moved == null; k++) {
      for (final kind in PointKind.values) {
        final old = [
          for (final p in was[k].points)
            if (p.kind == kind) p,
        ]..sort((a, b) => a.x.compareTo(b.x));
        final at = old.indexWhere((p) => (Offset(p.x, p.y) - pin).distance <= tolerance);
        if (at < 0) continue;
        final next = [
          for (final p in now[k].points)
            if (p.kind == kind) p,
        ]..sort((a, b) => a.x.compareTo(b.x));
        // Only when the points can be told apart by their order: as many now as before.
        if (next.length == old.length) moved = Offset(next[at].x, next[at].y);
        break;
      }
    }
    pins.add(moved ?? pin);
  }
  return after.copyWith(pins: pins);
}

bool isPinned(GraphSpec spec, PointOfInterest point) {
  final tolerance = (spec.xMax - spec.xMin) * 1e-3;
  return spec.pins.any((p) => (p - Offset(point.x, point.y)).distance <= tolerance);
}

/// A window on [spec] that shows its curves whole: the same x range, and the y range they cover.
GraphSpec fitGraph(GraphSpec spec) {
  final program = graphProgram(spec);
  var lo = double.infinity, hi = double.negativeInfinity;
  for (final c in program._compiled) {
    if (c == null || c.relation.kind != RelationKind.explicit) continue;
    program.program.refuel(500000);
    final values = <double>[];
    for (var k = 0; k <= 200; k++) {
      program.program.env[c.slot] = spec.xMin + (spec.xMax - spec.xMin) * k / 200;
      final v = c.value(program.program.env);
      if (v.isFinite) values.add(v);
    }
    if (values.length < 8) continue;
    // Poles would stretch the window to nothing: the outermost twentieth is left out.
    values.sort();
    lo = math.min(lo, values[values.length ~/ 20]);
    hi = math.max(hi, values[values.length - 1 - values.length ~/ 20]);
  }
  if (!lo.isFinite || !hi.isFinite) return spec;
  if (hi - lo < 1e-9) (lo, hi) = (lo - 1, hi + 1);
  final margin = (hi - lo) * 0.12;
  if (!GraphSpec.validRange(lo - margin, hi + margin)) return spec;
  return spec.copyWith(yMin: lo - margin, yMax: hi + margin);
}

/// The visible part of every curve as points on the page, for turning a graph into ink.
List<List<Offset>> graphCurveOutlines(GraphSpec spec, Offset position, int function) {
  final w = spec.size.width, h = spec.size.height;
  final outlines = <List<Offset>>[];
  for (final run in plotGraph(spec).curves[function]) {
    var part = <Offset>[];
    for (final p in run) {
      if (p.dy >= 0 && p.dy <= h && p.dx >= 0 && p.dx <= w) {
        part.add(position + p);
      } else {
        if (part.length > 1) outlines.add(part);
        part = <Offset>[];
      }
    }
    if (part.length > 1) outlines.add(part);
  }
  return outlines;
}
