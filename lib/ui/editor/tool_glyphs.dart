// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../models/stroke.dart';
import 'tool_visuals.dart';

/// Tool icon as a widget. The lasso, the eraser and the highlighter are drawn by hand, because
/// the stock icons (a squiggle, a broom, a pen over a bar) do not say what the tools are; every
/// other tool uses its Material icon.
class ToolGlyph extends StatelessWidget {
  const ToolGlyph(this.tool, {super.key, this.size, this.color});

  final ToolType tool;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final side = size ?? theme.size ?? 24;
    final tint = color ?? theme.color ?? Theme.of(context).colorScheme.onSurface;
    final painter = switch (tool) {
      ToolType.lasso => _LassoGlyph(tint),
      ToolType.eraser => _EraserGlyph(tint),
      ToolType.highlighter => _HighlighterGlyph(tint),
      _ => null,
    };
    if (painter == null) return Icon(ToolVisuals.icon(tool), size: side, color: tint);
    return CustomPaint(size: Size.square(side), painter: painter);
  }
}

/// A thrown rope: a dashed loop, with the free end hanging from a knot.
class _LassoGlyph extends CustomPainter {
  const _LassoGlyph(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final rope = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round;
    // The loop, tilted a little, as dashes.
    canvas.save();
    canvas.translate(12.5, 9.5);
    canvas.rotate(-0.22);
    const dashes = 9;
    for (var i = 0; i < dashes; i++) {
      final start = i * 2 * pi / dashes + 0.9;
      canvas.drawArc(
        Rect.fromCenter(center: Offset.zero, width: 18, height: 11.5),
        start,
        2 * pi / dashes * 0.62,
        false,
        rope,
      );
    }
    canvas.restore();
    // The knot where the loop closes, and the tail of the rope.
    const knot = Offset(7.4, 13.6);
    canvas.drawCircle(knot, 2.1, Paint()..color = color);
    canvas.drawPath(
      Path()
        ..moveTo(knot.dx, knot.dy)
        ..cubicTo(6.2, 17.2, 9.6, 18.4, 8.6, 21.6),
      rope,
    );
  }

  @override
  bool shouldRepaint(_LassoGlyph old) => old.color != color;
}

/// A block eraser lying at an angle on the line it rubs out: solid tip, outlined sleeve.
class _EraserGlyph extends CustomPainter {
  const _EraserGlyph(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // The stroke being erased, already gone under the tip.
    canvas.drawLine(const Offset(13.5, 20.5), const Offset(21, 20.5), line);
    canvas.save();
    canvas.translate(11.2, 11.6);
    canvas.rotate(-pi / 4);
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-9, -4.6, 18, 9.2),
      const Radius.circular(2.2),
    );
    // Tip (the part that touches the paper) filled, the sleeve left open.
    canvas.save();
    canvas.clipRect(const Rect.fromLTWH(-9.5, -5.2, 7.2, 10.4));
    canvas.drawRRect(body, Paint()..color = color);
    canvas.restore();
    canvas.drawRRect(body, line);
    canvas.drawLine(const Offset(-2.3, -4.6), const Offset(-2.3, 4.6), line);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EraserGlyph old) => old.color != color;
}

/// A marker held at an angle: a broad barrel, a collar and the slanted chisel tip that gives a
/// highlighter its wide stroke.
class _HighlighterGlyph extends CustomPainter {
  const _HighlighterGlyph(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final solid = Paint()..color = color;
    canvas.save();
    canvas.translate(13.2, 10.2);
    canvas.rotate(pi / 4);
    // Barrel.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-4.6, -11.5, 9.2, 11.5),
        const Radius.circular(1.8),
      ),
      line,
    );
    // Collar.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-3.4, 0.9, 6.8, 2.6),
        const Radius.circular(0.8),
      ),
      solid,
    );
    // Chisel tip: one side longer than the other.
    canvas.drawPath(
      Path()
        ..moveTo(-2.6, 4.4)
        ..lineTo(2.6, 4.4)
        ..lineTo(2.6, 6.6)
        ..lineTo(-2.6, 9.4)
        ..close(),
      solid,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HighlighterGlyph old) => old.color != color;
}
