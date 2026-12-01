// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../constants.dart';
import '../../logic/function_plot.dart';
import '../../logic/math_expr.dart' show RelationKind;
import '../../models/construction.dart';
import '../../models/function_graph.dart';
import 'dark_canvas.dart';
import 'math_text.dart';
import 'world_painter.dart' show paintConstructionPath;

export '../../logic/function_plot.dart' show graphFunctionNames;

/// A graph as it was last drawn, kept so that repainting the page around it costs one call.
class _Drawn {
  final ui.Picture picture;
  final int color;
  final GeoPattern pattern;
  final bool dark, draft;
  const _Drawn(this.picture, this.color, this.pattern, this.dark, this.draft);
}

final _drawn = Expando<_Drawn>();

/// How often a graph was really drawn rather than replayed; for tests.
int graphPaintCount = 0;

/// Paints the function graph [node] in world coordinates: grid, axes, numbers, curves, legend and
/// frame. The canvas, the live preview and every export draw graphs through here.
///
/// The drawing is recorded once per graph and replayed until the graph changes: moving the page,
/// writing next to a graph or dragging something else does not work it out again.
///
/// A function that cannot be read is simply not drawn; nothing here throws on what was typed.
void paintGraph(Canvas canvas, Construction node, Rect bounds) {
  final spec = node.graph;
  if (spec == null) return;
  final box = node.position & spec.size;
  if (!bounds.overlaps(box.inflate(4))) return;
  final dark = canvas is DarkCanvas;
  var drawn = _drawn[spec];
  if (drawn == null ||
      drawn.color != node.style.color ||
      drawn.pattern != node.style.pattern ||
      drawn.dark != dark ||
      (drawn.draft && !graphDraft)) {
    final recorder = ui.PictureRecorder();
    final raw = Canvas(recorder);
    _paint(dark ? DarkCanvas(raw) : raw, node, spec);
    graphPaintCount++;
    drawn = _Drawn(recorder.endRecording(), node.style.color, node.style.pattern, dark, graphDraft);
    _drawn[spec] = drawn;
  }
  canvas.save();
  canvas.translate(box.left, box.top);
  canvas.drawPicture(drawn.picture);
  canvas.restore();
}

/// One slider of a graph: the parameter it sets and where its track lies in the box.
class GraphSlider {
  final String name;
  final Rect track;
  const GraphSlider(this.name, this.track);
}

/// The sliders drawn in the box of [spec], bottom left, one above the other. None when the box
/// is too small to hold them.
List<GraphSlider> graphSliders(GraphSpec spec) {
  final w = spec.size.width, h = spec.size.height;
  // A locked parameter is a number, not something to slide.
  final names = [
    for (final name in plotGraph(spec).parameters)
      if (!(spec.params[name]?.locked ?? false)) name,
  ];
  if (names.isEmpty || w < 150 || h < 110) return const [];
  final width = math.min(120.0, w * 0.42);
  final shown = names.take(math.max(1, ((h - 60) / 18).floor())).toList();
  return [
    for (var k = 0; k < shown.length; k++)
      GraphSlider(
        shown[k],
        Rect.fromLTWH(30, h - 16 - 18.0 * (shown.length - 1 - k), width, 6),
      ),
  ];
}

/// The slider of [spec] whose track (grown by [reach]) holds the box point [at].
GraphSlider? graphSliderAt(GraphSpec spec, Offset at, double reach) {
  for (final s in graphSliders(spec)) {
    if (s.track.inflate(reach).contains(at)) return s;
  }
  return null;
}

/// [spec] with the parameter of [slider] set from the box position [x] on its track.
GraphSpec slideParameter(GraphSpec spec, GraphSlider slider, double x) {
  final p = spec.params[slider.name] ?? const GraphParam();
  final t = ((x - slider.track.left) / slider.track.width).clamp(0.0, 1.0);
  // To a hundredth of the range, so the number shown is one a person would set.
  final step = (p.max - p.min) / 100;
  final value = (p.min + (t * 100).roundToDouble() * step);
  return carryPins(
    spec,
    spec.copyWith(
      params: {...spec.params, slider.name: p.copyWith(value: value.clamp(p.min, p.max))},
    ),
  );
}

TextPainter _text(Canvas canvas, String value, Color color, {double size = 9, double? maxWidth}) =>
    TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(color: inkOn(canvas, color), fontSize: size, height: 1.1),
      ),
      textDirection: ui.TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth ?? double.infinity);

Path _polygons(List<List<Offset>> outlines) {
  final path = Path();
  for (final o in outlines) {
    path.addPolygon(o, true);
  }
  return path;
}

Path _lines(List<List<Offset>> runs) {
  final path = Path();
  for (final r in runs) {
    path.addPolygon(r, false);
  }
  return path;
}

void _paint(Canvas canvas, Construction node, GraphSpec spec) {
  final plot = plotGraph(spec);
  final ink = Color(node.style.color);
  final frame = RRect.fromRectAndRadius(Offset.zero & spec.size, const Radius.circular(6));
  final paper = spec.background != 0 ? Color(spec.background) : kPaperColorLight;

  canvas.save();
  canvas.clipRRect(frame);
  if (spec.background != 0) canvas.drawRect(Offset.zero & spec.size, Paint()..color = paper);

  if (spec.threeD) {
    _paintSpace(canvas, spec, plot, ink);
  } else {
    _paintPlane(canvas, spec, plot, ink, paper);
  }
  _paintLegend(canvas, spec, plot, paper);
  _paintSliders(canvas, spec, ink, paper);
  canvas.restore();

  paintConstructionPath(
    canvas,
    Path()..addRRect(frame),
    Paint()
      ..color = ink.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2,
    node.style.pattern,
  );
}

void _paintPlane(Canvas canvas, GraphSpec spec, GraphPlot plot, Color ink, Color paper) {
  final w = spec.size.width, h = spec.size.height;
  final origin = graphToBox(spec, 0, 0);
  final xAxis = origin.dy >= 0 && origin.dy <= h, yAxis = origin.dx >= 0 && origin.dx <= w;

  if (spec.grid) {
    final lines = Path();
    for (final x in plot.xTicks) {
      final px = graphToBox(spec, x, 0).dx;
      lines
        ..moveTo(px, 0)
        ..lineTo(px, h);
    }
    for (final y in plot.yTicks) {
      final py = graphToBox(spec, 0, y).dy;
      lines
        ..moveTo(0, py)
        ..lineTo(w, py);
    }
    canvas.drawPath(
      lines,
      Paint()
        ..color = ink.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
  }

  // Where inequalities hold, lightly: two that overlap show darker where both do.
  for (var k = 0; k < spec.functions.length; k++) {
    final f = plot.functions[k];
    final color = Color(spec.functions[k].style.color);
    if (f.region.isNotEmpty) {
      canvas.drawPath(
        _polygons(f.region),
        Paint()
          ..color = color.withValues(alpha: 0.16)
          // Without smoothing, the cells a region is made of leave no seams.
          ..isAntiAlias = false,
      );
    }
    if (f.area.isNotEmpty) {
      canvas.drawPath(_polygons(f.area), Paint()..color = color.withValues(alpha: 0.22));
    }
  }

  final axis = Paint()
    ..color = ink.withValues(alpha: 0.9)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.3;
  final heads = Path();
  if (xAxis) {
    canvas.drawLine(Offset(0, origin.dy), Offset(w, origin.dy), axis);
    heads
      ..moveTo(w - 1, origin.dy)
      ..lineTo(w - 8, origin.dy - 3.2)
      ..lineTo(w - 8, origin.dy + 3.2)
      ..close();
  }
  if (yAxis) {
    canvas.drawLine(Offset(origin.dx, 0), Offset(origin.dx, h), axis);
    heads
      ..moveTo(origin.dx, 1)
      ..lineTo(origin.dx - 3.2, 8)
      ..lineTo(origin.dx + 3.2, 8)
      ..close();
  }
  canvas.drawPath(heads, Paint()..color = axis.color);

  final pen = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  for (var k = 0; k < spec.functions.length; k++) {
    final f = plot.functions[k];
    final style = spec.functions[k].style;
    pen.color = Color(style.color);
    if (f.derivative.isNotEmpty) {
      pen.strokeWidth = 1.3;
      paintConstructionPath(canvas, _lines(f.derivative), pen, GeoPattern.dashed);
    }
    if (f.runs.isEmpty) continue;
    pen.strokeWidth = 2;
    // The edge of a strict inequality does not belong to it: dashed.
    final strict = f.relation?.strict ?? false;
    paintConstructionPath(canvas, _lines(f.runs), pen, strict ? GeoPattern.dashed : style.pattern);
  }

  // Numbers and names only where the box has room for them.
  if (spec.numbers && w >= 120 && h >= 90) {
    final faded = ink.withValues(alpha: 0.75);
    final xStep = plot.xTicks.length > 1 ? plot.xTicks[1] - plot.xTicks[0] : 1.0;
    final yStep = plot.yTicks.length > 1 ? plot.yTicks[1] - plot.yTicks[0] : 1.0;
    for (final x in plot.xTicks) {
      if (yAxis && x.abs() < xStep * 1e-6) continue;
      final label = _text(canvas, formatTick(x, xStep), faded);
      final left = graphToBox(spec, x, 0).dx - label.width / 2;
      final top = (xAxis ? origin.dy + 2 : (origin.dy < 0 ? 2.0 : h - label.height - 2))
          .clamp(2.0, h - label.height - 2);
      if (left >= 2 && left + label.width <= w - 10) label.paint(canvas, Offset(left, top));
      label.dispose();
    }
    for (final y in plot.yTicks) {
      if (xAxis && y.abs() < yStep * 1e-6) continue;
      final label = _text(canvas, formatTick(y, yStep), faded);
      final top = graphToBox(spec, 0, y).dy - label.height / 2;
      final left = (yAxis ? origin.dx - label.width - 3 : (origin.dx < 0 ? 2.0 : w - label.width - 2))
          .clamp(2.0, w - label.width - 2);
      if (top >= 10 && top + label.height <= h - 2) label.paint(canvas, Offset(left, top));
      label.dispose();
    }
  }

  if (spec.axisNames && w >= 100 && h >= 80) {
    final xName = _text(canvas, spec.xName.isEmpty ? plot.xName : spec.xName, ink, size: 11);
    final yName = _text(canvas, spec.yName.isEmpty ? plot.yName : spec.yName, ink, size: 11);
    final xTop = (xAxis ? origin.dy - xName.height - 3 : h - xName.height - 3)
        .clamp(2.0, h - xName.height - 2);
    xName.paint(canvas, Offset(w - xName.width - 11, xTop));
    final yLeft = (yAxis ? origin.dx + 6 : 4.0).clamp(2.0, w - yName.width - 2);
    yName.paint(canvas, Offset(yLeft, 3));
    xName.dispose();
    yName.dispose();
  }

  // Marks on the curves: gaps, places worth reading off, and the coordinates asked for.
  final rim = Paint()..color = paper;
  for (var k = 0; k < spec.functions.length; k++) {
    final f = plot.functions[k];
    final color = Color(spec.functions[k].style.color);
    for (final hole in f.holes) {
      canvas.drawCircle(hole, 3.4, rim);
      canvas.drawCircle(
        hole,
        3.4,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    for (final p in f.points) {
      final at = graphToBox(spec, p.x, p.y);
      final pinned = isPinned(spec, p);
      canvas.drawCircle(at, pinned ? 4.2 : 3.2, rim);
      canvas.drawCircle(at, pinned ? 3.2 : 2.2, Paint()..color = pinned ? color : color.withValues(alpha: 0.55));
      if (!pinned) continue;
      final label = _text(canvas, p.label, color, size: 10);
      var left = at.dx + 6, top = at.dy - label.height - 4;
      if (left + label.width + 6 > w) left = at.dx - label.width - 8;
      if (top < 2) top = at.dy + 6;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left - 3, top - 1.5, label.width + 6, label.height + 3),
          const Radius.circular(3),
        ),
        Paint()..color = paper.withValues(alpha: 0.9),
      );
      label.paint(canvas, Offset(left, top));
      label.dispose();
    }
    final value = f.areaValue;
    if (value != null && f.area.isNotEmpty) {
      final outline = f.area.reduce((a, b) => a.length >= b.length ? a : b);
      var centre = Offset.zero;
      for (final p in outline) {
        centre += p / outline.length.toDouble();
      }
      final label = _text(canvas, '∫ = ${formatValue(value)}', color, size: 10);
      final at = Offset(
        (centre.dx - label.width / 2).clamp(2.0, math.max(2.0, w - label.width - 2)),
        (centre.dy - label.height / 2).clamp(2.0, math.max(2.0, h - label.height - 2)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(at.dx - 3, at.dy - 1.5, label.width + 6, label.height + 3),
          const Radius.circular(3),
        ),
        Paint()..color = paper.withValues(alpha: 0.85),
      );
      label.paint(canvas, at);
      label.dispose();
    }
  }
}

void _paintSpace(Canvas canvas, GraphSpec spec, GraphPlot plot, Color ink) {
  final line = Paint()
    ..color = ink.withValues(alpha: 0.8)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  for (final axis in plot.axes) {
    canvas.drawLine(axis.from, axis.to, line);
  }
  final fill = Paint(), edge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.5;
  for (final face in plot.faces) {
    final base = Color(spec.functions[face.function].style.color);
    final lit = Color.lerp(Color.lerp(base, Colors.black, 0.35), Color.lerp(base, Colors.white, 0.45), face.light)!;
    final path = Path()..addPolygon(face.corners, true);
    canvas.drawPath(path, fill..color = lit.withValues(alpha: 0.9));
    if (spec.grid) canvas.drawPath(path, edge..color = base.withValues(alpha: 0.55));
  }
  if (spec.size.width < 120 || spec.size.height < 90) return;
  for (final axis in plot.axes) {
    final along = axis.to - axis.from;
    if (along.distance < 20) continue;
    final out = Offset(-along.dy, along.dx) / along.distance * 9;
    void write(String value, Offset at, {double size = 9}) {
      final label = _text(canvas, value, ink.withValues(alpha: 0.85), size: size);
      label.paint(canvas, at - Offset(label.width / 2, label.height / 2));
      label.dispose();
    }

    if (spec.numbers) {
      write(axis.low, axis.from + out);
      write(axis.high, axis.to + out);
    }
    write(axis.name, (axis.from + axis.to) / 2 + out * 1.6, size: 11);
  }
}

void _paintLegend(Canvas canvas, GraphSpec spec, GraphPlot plot, Color paper) {
  final w = spec.size.width, h = spec.size.height;
  if (!spec.legend || w < 140 || h < 100) return;
  var top = 5.0;
  final backing = Paint()..color = paper.withValues(alpha: 0.85);
  for (var k = 0; k < spec.functions.length; k++) {
    final function = spec.functions[k];
    if (function.expression.trim().isEmpty) continue;
    final color = Color(function.style.color);
    final plotted = plot.functions[k];
    // What could not be read says so, instead of being drawn as something it is not.
    final relation = plotted.relation;
    final label = relation == null
        ? layoutPlain(canvas, '? ${function.expression.trim()}', color, size: 12)
        : layoutRelation(
            canvas,
            relation,
            plotted.name,
            color,
            size: 13,
            inputs: spec.threeD && relation.kind == RelationKind.explicit ? graphProgram(spec).inputs[k] : null,
          );
    if (top + label.height > h - 4) {
      label.dispose();
      break;
    }
    final width = math.min(label.width, w * 0.7);
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(3, top - 2, width + 9, label.height + 4));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(4, top - 1, width + 7, label.height + 2),
        const Radius.circular(3),
      ),
      backing,
    );
    label.paint(canvas, Offset(7, top));
    canvas.restore();
    top += label.height + 4;
    label.dispose();
  }
}

/// The parameters whose value is locked, along the bottom of the box on the right: `a = 2`
/// with a lock in front, nothing to take hold of.
void _paintLocked(Canvas canvas, GraphSpec spec, Color ink, Color paper) {
  final w = spec.size.width, h = spec.size.height;
  if (w < 150 || h < 110) return;
  final names = [
    for (final name in plotGraph(spec).parameters)
      if (spec.params[name]?.locked ?? false) name,
  ];
  var bottom = h - 6.0;
  for (final name in names.reversed.take(math.max(1, ((h - 60) / 18).floor()))) {
    final value = _text(canvas, '$name = ${formatValue(spec.params[name]!.value)}', ink, size: 10.5);
    final lock = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(Icons.lock.codePoint),
        style: TextStyle(
          color: inkOn(canvas, ink.withValues(alpha: 0.7)),
          fontSize: 10,
          fontFamily: Icons.lock.fontFamily,
          package: Icons.lock.fontPackage,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    final width = lock.width + 3 + value.width, height = math.max(lock.height, value.height);
    final left = w - 8 - width, top = bottom - height;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left - 4, top - 2, width + 8, height + 4),
        const Radius.circular(4),
      ),
      Paint()..color = paper.withValues(alpha: 0.85),
    );
    lock.paint(canvas, Offset(left, top + (height - lock.height) / 2));
    value.paint(canvas, Offset(left + lock.width + 3, top + (height - value.height) / 2));
    lock.dispose();
    value.dispose();
    bottom = top - 5;
  }
}

void _paintSliders(Canvas canvas, GraphSpec spec, Color ink, Color paper) {
  _paintLocked(canvas, spec, ink, paper);
  final sliders = graphSliders(spec);
  if (sliders.isEmpty) return;
  for (final s in sliders) {
    final p = spec.params[s.name] ?? const GraphParam();
    final t = ((p.value - p.min) / (p.max - p.min)).clamp(0.0, 1.0);
    final name = _text(canvas, s.name, ink, size: 11);
    final value = _text(canvas, '= ${formatValue(p.value)}', ink, size: 10);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(4, s.track.top - 6, s.track.right + value.width + 12, s.track.bottom + 6),
        const Radius.circular(4),
      ),
      Paint()..color = paper.withValues(alpha: 0.85),
    );
    name.paint(canvas, Offset(s.track.left - name.width - 8, s.track.center.dy - name.height / 2));
    value.paint(canvas, Offset(s.track.right + 7, s.track.center.dy - value.height / 2));
    final track = RRect.fromRectAndRadius(s.track.deflate(1.5), const Radius.circular(2));
    canvas.drawRRect(track, Paint()..color = ink.withValues(alpha: 0.25));
    final knob = Offset(s.track.left + s.track.width * t, s.track.center.dy);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(s.track.left, s.track.top + 1.5, knob.dx, s.track.bottom - 1.5),
        const Radius.circular(2),
      ),
      Paint()..color = ink.withValues(alpha: 0.7),
    );
    canvas.drawCircle(knob, 5.5, Paint()..color = paper);
    canvas.drawCircle(knob, 4.5, Paint()..color = ink);
    name.dispose();
    value.dispose();
  }
}
