// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../constants.dart';
import '../../logic/function_parser.dart';
import '../../logic/function_plot.dart';
import '../../models/construction.dart';
import 'dark_canvas.dart';
import 'world_painter.dart' show paintConstructionPath;

/// Names of the curves in the legend, in the order they were entered.
const graphFunctionNames = ['f', 'g', 'h', 'p', 'q', 'r'];

/// Paints the function graph [node] in world coordinates: grid, axes, numbers, curves, legend and
/// frame. The canvas, the live preview and every export draw graphs through here.
///
/// A function that cannot be read is simply not drawn; nothing here throws on what was typed.
void paintGraph(Canvas canvas, Construction node, Rect bounds) {
  final spec = node.graph;
  if (spec == null) return;
  final box = node.position & spec.size;
  if (!bounds.overlaps(box.inflate(4))) return;
  final plot = plotGraph(spec);
  final w = spec.size.width, h = spec.size.height;
  final ink = Color(node.style.color);
  final frame = RRect.fromRectAndRadius(Offset.zero & spec.size, const Radius.circular(6));
  final origin = graphToBox(spec, 0, 0);
  final xAxis = origin.dy >= 0 && origin.dy <= h, yAxis = origin.dx >= 0 && origin.dx <= w;

  canvas.save();
  canvas.translate(box.left, box.top);
  canvas.save();
  canvas.clipRRect(frame);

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
    ..strokeWidth = 2
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  for (var k = 0; k < spec.functions.length; k++) {
    final runs = plot.curves[k];
    if (runs.isEmpty) continue;
    final path = Path();
    for (final run in runs) {
      path.addPolygon(run, false);
    }
    pen.color = Color(spec.functions[k].style.color);
    paintConstructionPath(canvas, path, pen, spec.functions[k].style.pattern);
  }

  TextPainter text(String value, Color color, {double size = 9, double? maxWidth}) => TextPainter(
    text: TextSpan(
      text: value,
      style: TextStyle(color: inkOn(canvas, color), fontSize: size, height: 1.1),
    ),
    textDirection: ui.TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth ?? double.infinity);

  // Numbers and names only where the box has room for them.
  if (spec.numbers && w >= 120 && h >= 90) {
    final faded = ink.withValues(alpha: 0.75);
    final xStep = plot.xTicks.length > 1 ? plot.xTicks[1] - plot.xTicks[0] : 1.0;
    final yStep = plot.yTicks.length > 1 ? plot.yTicks[1] - plot.yTicks[0] : 1.0;
    for (final x in plot.xTicks) {
      if (yAxis && x.abs() < xStep * 1e-6) continue;
      final label = text(formatTick(x, xStep), faded);
      final left = graphToBox(spec, x, 0).dx - label.width / 2;
      final top = (xAxis ? origin.dy + 2 : (origin.dy < 0 ? 2.0 : h - label.height - 2))
          .clamp(2.0, h - label.height - 2);
      if (left >= 2 && left + label.width <= w - 10) label.paint(canvas, Offset(left, top));
      label.dispose();
    }
    for (final y in plot.yTicks) {
      if (xAxis && y.abs() < yStep * 1e-6) continue;
      final label = text(formatTick(y, yStep), faded);
      final top = graphToBox(spec, 0, y).dy - label.height / 2;
      final left = (yAxis ? origin.dx - label.width - 3 : (origin.dx < 0 ? 2.0 : w - label.width - 2))
          .clamp(2.0, w - label.width - 2);
      if (top >= 10 && top + label.height <= h - 2) label.paint(canvas, Offset(left, top));
      label.dispose();
    }
  }

  if (spec.legend && w >= 140 && h >= 100) {
    var top = 5.0;
    final paper = Paint()..color = kPaperColorLight.withValues(alpha: 0.82);
    for (var k = 0; k < spec.functions.length; k++) {
      final function = spec.functions[k];
      if (function.expression.trim().isEmpty) continue;
      // What could not be read says so, instead of being drawn as something it is not.
      final understood = compileFunction(function.expression) != null;
      final name = graphFunctionNames[k % graphFunctionNames.length];
      final label = text(
        '${understood ? '' : '? '}$name(x) = ${function.expression.trim()}',
        Color(function.style.color),
        size: 10,
        maxWidth: w * 0.62,
      );
      if (top + label.height > h - 4) {
        label.dispose();
        break;
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(4, top - 1, label.width + 6, label.height + 2),
          const Radius.circular(3),
        ),
        paper,
      );
      label.paint(canvas, Offset(7, top));
      top += label.height + 3;
      label.dispose();
    }
  }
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
  canvas.restore();
}
