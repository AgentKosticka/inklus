// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui';

import '../models/function_graph.dart';
import 'function_parser.dart';

/// Everything about a graph that has to be worked out before it can be drawn, in the box's own
/// coordinates (its top-left corner is the origin).
class GraphPlot {
  /// For every function of the spec, the unbroken runs of its curve. Empty when the function was
  /// not understood or never enters the box.
  final List<List<List<Offset>>> curves;

  /// Where grid lines and numbers go, in graph units.
  final List<double> xTicks, yTicks;
  const GraphPlot(this.curves, this.xTicks, this.yTicks);
}

final _plots = Expando<GraphPlot>();

/// The plot of [spec], sampled once: a spec never changes, moving a graph keeps its spec.
GraphPlot plotGraph(GraphSpec spec) => _plots[spec] ??= _plot(spec);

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

GraphPlot _plot(GraphSpec spec) {
  final w = spec.size.width, h = spec.size.height;
  final xRange = spec.xMax - spec.xMin, yRange = spec.yMax - spec.yMin;
  final samples = (w * 2).round().clamp(64, 1600);
  // Far enough outside the box that a clipped line still leaves it in the right direction.
  final above = -2 * h, below = 3 * h;
  double toY(double value) => (spec.yMax - value) / yRange * h;

  final curves = <List<List<Offset>>>[];
  for (final function in spec.functions) {
    final f = compileFunction(function.expression);
    final runs = <List<Offset>>[];
    if (f == null) {
      curves.add(runs);
      continue;
    }
    double at(double px) {
      final y = toY(f(spec.xMin + px / w * xRange));
      return y.isFinite ? y : double.nan;
    }

    var run = <Offset>[];
    void close() {
      if (run.length > 1) runs.add(run);
      run = <Offset>[];
    }

    double? lastX, lastY;
    for (var k = 0; k <= samples; k++) {
      final px = w * k / samples;
      final y = at(px);
      if (y.isNaN) {
        close();
        lastX = lastY = null;
        continue;
      }
      if (lastY != null) {
        final outside = (y < 0 && lastY > h) || (y > h && lastY < 0);
        var jump = outside;
        if (!jump && (y - lastY).abs() > h) {
          // A real steep stretch passes between its ends; a pole or a step does not.
          final mid = at((px + lastX!) / 2);
          jump = mid.isNaN || mid < math.min(y, lastY) - 1e-6 || mid > math.max(y, lastY) + 1e-6;
        }
        if (jump) close();
      }
      // Stretches wholly outside the box are not drawn, only the points next to a visible one.
      run.add(Offset(px, y.clamp(above, below)));
      lastX = px;
      lastY = y;
    }
    close();
    curves.add([
      for (final r in runs)
        if (r.any((p) => p.dy >= 0 && p.dy <= h)) r,
    ]);
  }
  return GraphPlot(
    curves,
    _ticks(spec.xMin, spec.xMax, w),
    _ticks(spec.yMin, spec.yMax, h),
  );
}

/// Where the graph value ([x], [y]) lies in the box of [spec].
Offset graphToBox(GraphSpec spec, double x, double y) => Offset(
  (x - spec.xMin) / (spec.xMax - spec.xMin) * spec.size.width,
  (spec.yMax - y) / (spec.yMax - spec.yMin) * spec.size.height,
);

/// The visible part of every curve as points on the page, for turning a graph into ink.
List<List<Offset>> graphCurveOutlines(GraphSpec spec, Offset position, int function) {
  final h = spec.size.height;
  final outlines = <List<Offset>>[];
  for (final run in plotGraph(spec).curves[function]) {
    var part = <Offset>[];
    for (final p in run) {
      if (p.dy >= 0 && p.dy <= h) {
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
