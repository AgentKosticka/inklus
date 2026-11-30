// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../logic/geometry_labels.dart';
import '../../logic/ruler.dart';
import '../../logic/sketch_to_geometry.dart';
import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';

/// Shown when a sketched triangle could not be built from what was written on it (too little, or
/// values that contradict each other, often a misread digit).
///
/// The triangle is drawn as sketched. Every side and every corner is a button: touching one asks
/// for its length or angle, so the missing or wrong value is given right where it belongs. The
/// figure can be built as soon as the values settle it, or at any time from the sketch.
Future<SketchOutcome?> completeSketchValues({
  required BuildContext context,
  required SketchShape shape,
  required SketchOutcome first,
  required SketchOutcome Function(
    Map<int, double?> lengths,
    Map<int, double?> angles,
    bool guess,
  )
  build,
}) => showDialog<SketchOutcome>(
  context: context,
  builder: (_) => _SketchValuesDialog(shape: shape, first: first, build: build),
);

class _SketchValuesDialog extends StatefulWidget {
  const _SketchValuesDialog({required this.shape, required this.first, required this.build});

  final SketchShape shape;
  final SketchOutcome first;
  final SketchOutcome Function(Map<int, double?>, Map<int, double?>, bool) build;

  @override
  State<_SketchValuesDialog> createState() => _SketchValuesDialogState();
}

class _SketchValuesDialogState extends State<_SketchValuesDialog> {
  // Every side and corner has an entry; null means "not given".
  late final Map<int, double?> lengths = {
    for (var e = 0; e < widget.shape.edges.length; e++) e: widget.first.lengths[e],
  };
  late final Map<int, double?> angles = {
    for (var v = 0; v < widget.shape.vertices.length; v++) v: widget.first.angles[v],
  };

  static const _size = Size(340, 260);

  Future<void> _ask({required bool side, required int index}) async {
    final l10n = context.l10n;
    final current = side ? lengths[index] : angles[index];
    final field = TextEditingController(
      text: current == null
          ? ''
          : (side ? current / kWorldUnitsPerCm : current * 180 / math.pi)
                .toStringAsFixed(2)
                .replaceFirst(RegExp(r'\.?0+$'), ''),
    );
    field.selection = TextSelection(baseOffset: 0, extentOffset: field.text.length);
    // An empty field is an answer too: it takes the value away.
    final answer = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(side ? l10n.geoLength : l10n.geoAngle),
        content: TextField(
          controller: field,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          decoration: InputDecoration(
            suffixText: side ? 'cm' : '°',
            helperText: l10n.sketchFillClear,
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, field.text),
            child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => field.dispose());
    if (answer == null || !mounted) return;
    final value = double.tryParse(answer.trim().replaceAll(',', '.'));
    setState(() {
      if (side) {
        lengths[index] = value == null || value <= 0 ? null : value * kWorldUnitsPerCm;
      } else {
        angles[index] = value == null || value <= 0 || value >= 180 ? null : value * math.pi / 180;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final shape = widget.shape;
    final exact = widget.build(lengths, angles, false);
    final ready = !exact.needsGuess && exact.problem == null && exact.geometry.isNotEmpty;
    final impossible = exact.problem != null;

    // The sketch, fitted into the picture with room for the buttons around it.
    final points = shape.vertices;
    var box = Rect.fromPoints(points.first, points.first);
    for (final p in points) {
      box = box.expandToInclude(Rect.fromPoints(p, p));
    }
    const margin = 46.0;
    final scale = math.min(
      (_size.width - 2 * margin) / math.max(box.width, 1),
      (_size.height - 2 * margin) / math.max(box.height, 1),
    );
    Offset place(Offset p) =>
        _size.center(Offset.zero) + (p - box.center) * scale;
    final centre = points.reduce((a, b) => a + b) / points.length.toDouble();

    Widget chip(Offset at, String text, bool given, VoidCallback onTap, String tooltip) =>
        Positioned(
          left: at.dx - 36,
          top: at.dy - 16,
          width: 72,
          height: 32,
          child: Center(
            child: Tooltip(
              message: tooltip,
              child: Material(
                color: given ? colors.primaryContainer : colors.surfaceContainerHighest,
                shape: StadiumBorder(
                  side: BorderSide(color: given ? colors.primary : colors.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Spacing.sm, vertical: 5),
                    child: Text(
                      text,
                      style: context.text.labelMedium?.copyWith(
                        color: given ? colors.onPrimaryContainer : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

    return AlertDialog(
      title: Text(l10n.sketchFillTitle),
      content: SizedBox(
        width: _size.width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.sketchFillHint, style: context.text.bodySmall),
            const SizedBox(height: Spacing.sm),
            SizedBox.fromSize(
              size: _size,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _FigurePainter(
                        [for (final p in points) place(p)],
                        shape.edges,
                        colors.onSurface,
                      ),
                    ),
                  ),
                  // Sides: just outside the middle of each.
                  for (var e = 0; e < shape.edges.length; e++)
                    () {
                      final a = points[shape.edges[e].$1], b = points[shape.edges[e].$2];
                      final mid = (a + b) / 2;
                      final out = mid - centre;
                      final at = place(mid) +
                          (out.distance < 1e-6 ? Offset.zero : out / out.distance * 22);
                      final value = lengths[e];
                      return chip(
                        at,
                        value == null ? '? cm' : formatCm(value),
                        value != null,
                        () => _ask(side: true, index: e),
                        l10n.geoLength,
                      );
                    }(),
                  // Corners: just inside each.
                  for (var v = 0; v < points.length; v++)
                    () {
                      final inward = centre - points[v];
                      final at = place(points[v]) +
                          (inward.distance < 1e-6
                              ? Offset.zero
                              : inward / inward.distance * 30);
                      final value = angles[v];
                      final degrees = value == null
                          ? '?°'
                          : '${(value * 180 / math.pi).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}°';
                      return chip(
                        at,
                        degrees,
                        value != null,
                        () => _ask(side: false, index: v),
                        l10n.geoAngle,
                      );
                    }(),
                ],
              ),
            ),
            const SizedBox(height: Spacing.sm),
            Row(
              children: [
                Icon(
                  ready
                      ? Icons.check_circle_outline
                      : impossible
                      ? Icons.error_outline
                      : Icons.info_outline,
                  size: 18,
                  color: ready
                      ? context.inklus.success
                      : impossible
                      ? context.inklus.danger
                      : colors.onSurfaceVariant,
                ),
                const SizedBox(width: Spacing.sm),
                Expanded(
                  child: Text(
                    ready
                        ? l10n.sketchFillReady
                        : impossible
                        ? l10n.sketchImpossible
                        : l10n.sketchFillMore,
                    style: context.text.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        // The sketch can always stand in for what is missing, unless the values given cannot
        // all be true at once.
        TextButton(
          onPressed: impossible
              ? null
              : () => Navigator.pop(context, widget.build(lengths, angles, true)),
          child: Text(l10n.sketchGuess),
        ),
        FilledButton(
          onPressed: ready ? () => Navigator.pop(context, exact) : null,
          child: Text(l10n.sketchFillBuild),
        ),
      ],
    );
  }
}

class _FigurePainter extends CustomPainter {
  const _FigurePainter(this.points, this.edges, this.color);

  final List<Offset> points;
  final List<(int, int)> edges;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in edges) {
      canvas.drawLine(points[a], points[b], line);
    }
    for (final p in points) {
      canvas.drawCircle(p, 4, line);
    }
  }

  @override
  bool shouldRepaint(_FigurePainter old) => old.points != points || old.color != color;
}
