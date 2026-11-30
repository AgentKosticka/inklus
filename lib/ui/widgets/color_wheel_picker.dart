// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';
import 'package:material_ui/material_ui.dart';

// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = =
//
// Visual widget that allows you to choose a color by playing directly: - Row: Matiz (Hue))) drag
// around the circle - Inner square: Saturation (X axis) × Glow (Y axis)
//
// More intuitive than sleading to most users. = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
// = = = = = = = = = = = = = = = = = = = = = = = =

/// Color widget selector with nuance wheel and saturation / shine square.
///
/// Returns select color in real time via [onColorChanged]. Can be used as embedded widget or within
/// a dialog.
class ColorWheelPicker extends StatefulWidget {
  /// Color inicial seleccionado.
  final HSVColor initialColor;

  /// Callback referred to in each color change (during trawling).
  final ValueChanged<Color> onColorChanged;

  /// The same change as hue, saturation and brightness. A colour alone forgets its hue once it
  /// is grey or black, which would make the wheel jump back to red; this does not.
  final ValueChanged<HSVColor>? onHsvChanged;

  /// Callback called after his release (end of gesture).
  final ValueChanged<Color>? onColorChangeEnd;

  /// Widget size (width and height).
  final double size;

  /// Mace ring radius as a fraction of the size (0.0 been 0.5).
  final double ringWidthRatio;

  const ColorWheelPicker({
    super.key,
    required this.initialColor,
    required this.onColorChanged,
    this.onHsvChanged,
    this.onColorChangeEnd,
    this.size = 280,
    this.ringWidthRatio = 0.18,
  });

  @override
  State<ColorWheelPicker> createState() => _ColorWheelPickerState();
}

class _ColorWheelPickerState extends State<ColorWheelPicker> {
  late HSVColor _hsv;

  bool _draggingRing = false;
  bool _draggingSB = false;

  @override
  void initState() {
    super.initState();
    _hsv = widget.initialColor;
  }

  @override
  void didUpdateWidget(ColorWheelPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialColor != widget.initialColor && !_draggingRing && !_draggingSB) {
      _hsv = widget.initialColor;
    }
  }

  double get _ringWidth => widget.size * widget.ringWidthRatio;
  double get _outerRadius => widget.size / 2;
  double get _innerRadius => _outerRadius - _ringWidth;
  double get _sbSize => _innerRadius * 1.3; // Slightly larger than the inner radius.
  double get _sbRadius => _sbSize / 2;

  Offset get _center => Offset(widget.size / 2, widget.size / 2);

  void _updateFromAngle(Offset local) {
    final d = local - _center;
    final angle = atan2(d.dy, d.dx);
    final dist = d.distance;

    // On the ring, or already turning it: the finger may wander off the band while dragging.
    if (_draggingRing || (dist >= _innerRadius - 6 && dist <= _outerRadius + 6)) {
      _draggingRing = true;
      // The ring is drawn with red at the top, so the angle is measured from there too.
      final hue = ((angle * 180 / pi + 90) % 360 + 360) % 360;
      setState(() => _hsv = _hsv.withHue(hue));
      widget.onHsvChanged?.call(_hsv);
      widget.onColorChanged(_hsv.toColor());
    }
  }

  void _updateFromSB(Offset local) {
    // Position relative to the centre of the square SB
    final sbCenter = _center;
    final dx = (local.dx - sbCenter.dx + _sbRadius) / _sbSize;
    final dy = (local.dy - sbCenter.dy + _sbRadius) / _sbSize;
    final sat = dx.clamp(0.0, 1.0);
    final val = (1.0 - dy).clamp(0.0, 1.0);

    _draggingSB = true;
    setState(() => _hsv = _hsv.withSaturation(sat).withValue(val));
    widget.onHsvChanged?.call(_hsv);
    widget.onColorChanged(_hsv.toColor());
  }

  bool _isInSB(Offset local) {
    final d = local - _center;
    return d.dx.abs() <= _sbRadius && d.dy.abs() <= _sbRadius;
  }

  bool _isInRing(Offset local) {
    final dist = (local - _center).distance;
    return dist >= _innerRadius - 6 && dist <= _outerRadius + 6;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (d) {
        final local = d.localPosition;
        if (_isInSB(local)) {
          _updateFromSB(local);
        } else if (_isInRing(local)) {
          _updateFromAngle(local);
        }
      },
      onTapUp: (_) {
        if (_draggingSB || _draggingRing) {
          widget.onColorChangeEnd?.call(_hsv.toColor());
        }
        _draggingRing = false;
        _draggingSB = false;
      },
      onPanStart: (d) {
        final local = d.localPosition;
        if (_isInSB(local)) {
          _updateFromSB(local);
        } else if (_isInRing(local)) {
          _updateFromAngle(local);
        }
      },
      onPanUpdate: (d) {
        if (_draggingSB) {
          _updateFromSB(d.localPosition);
        } else if (_draggingRing) {
          _updateFromAngle(d.localPosition);
        }
      },
      onPanEnd: (_) {
        if (_draggingSB || _draggingRing) {
          widget.onColorChangeEnd?.call(_hsv.toColor());
        }
        _draggingRing = false;
        _draggingSB = false;
      },
      child: CustomPaint(
        size: Size(widget.size, widget.size),
        painter: _ColorWheelPainter(
          hue: _hsv.hue,
          saturation: _hsv.saturation,
          value: _hsv.value,
          ringWidth: _ringWidth,
          outerRadius: _outerRadius,
          innerRadius: _innerRadius,
          sbSize: _sbSize,
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------------------- Painter: draw
// the hue ring and the saturation / gloss square
// -------------------------------------------------------------------------------------------------------------------

class _ColorWheelPainter extends CustomPainter {
  final double hue;
  final double saturation;
  final double value;
  final double ringWidth;
  final double outerRadius;
  final double innerRadius;
  final double sbSize;

  _ColorWheelPainter({
    required this.hue,
    required this.saturation,
    required this.value,
    required this.ringWidth,
    required this.outerRadius,
    required this.innerRadius,
    required this.sbSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // 1. Finger ring (Hue Ring)
    _drawHueRing(canvas, center);

    // ................................................................................................................................................................................................................................................................@@
    _drawSBRect(canvas, center);

    // 3. Mace marker on the ring
    _drawHueIndicator(canvas, center);

    // .4. Score / shine marker at square
    // ......................................................................................................................................................................................................................................................@@
    _drawSBIndicator(canvas, center);
  }

  /// The hue ring: one stroke with a sweep gradient (red at the top, turning clockwise).
  void _drawHueRing(Canvas canvas, Offset center) {
    final radius = outerRadius - ringWidth / 2;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringWidth
        ..shader = SweepGradient(
          colors: [
            for (var h = 0; h <= 360; h += 30) HSVColor.fromAHSV(1, h % 360, 1, 1).toColor(),
          ],
          transform: const GradientRotation(-pi / 2),
        ).createShader(Rect.fromCircle(center: center, radius: outerRadius)),
    );
  }

  /// The saturation x brightness square: white to the pure hue from left to right, then darkened
  /// to black from top to bottom. Two gradients, nothing rebuilt per frame.
  void _drawSBRect(Canvas canvas, Offset center) {
    final rect = Rect.fromCenter(center: center, width: sbSize, height: sbSize);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.white, HSVColor.fromAHSV(1, hue, 1, 1).toColor()],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xFF000000)],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black26,
    );
  }

  /// Draw the circular tightness indicator onto the ring.
  void _drawHueIndicator(Canvas canvas, Offset center) {
    final angle = hue * pi / 180 - pi / 2; // -90° para que 0° esté arriba
    final indicatorRadius = (outerRadius + innerRadius) / 2;
    final pos = center + Offset(cos(angle), sin(angle)) * indicatorRadius;

    // Sombra
    canvas.drawCircle(pos, 10, Paint()..color = Colors.black26);
    // White circle with select color edge
    canvas.drawCircle(
      pos,
      8,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      pos,
      8,
      Paint()
        ..color = HSVColor.fromAHSV(1, hue, 1, 1).toColor()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    // Color Center
    canvas.drawCircle(
      pos,
      5,
      Paint()..color = HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
    );
  }

  /// Draw the saturation / glow indicator at SB square.
  void _drawSBIndicator(Canvas canvas, Offset center) {
    final sbLeft = center.dx - sbSize / 2;
    final sbTop = center.dy - sbSize / 2;
    final x = sbLeft + saturation * sbSize;
    final y = sbTop + (1.0 - value) * sbSize;
    final pos = Offset(x, y);

    // Sombra
    canvas.drawCircle(pos, 10, Paint()..color = Colors.black26);
    // White border
    canvas.drawCircle(
      pos,
      8,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // Center of today's color
    canvas.drawCircle(
      pos,
      6,
      Paint()..color = HSVColor.fromAHSV(1, hue, saturation, value).toColor(),
    );
  }

  @override
  bool shouldRepaint(_ColorWheelPainter oldDelegate) =>
      oldDelegate.hue != hue ||
      oldDelegate.saturation != saturation ||
      oldDelegate.value != value;
}
