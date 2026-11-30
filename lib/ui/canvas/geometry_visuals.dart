// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models/construction.dart';
import '../../models/function_graph.dart';

/// Strings for geometry UI; falls back to English where no localization is mounted (tests).
AppLocalizations geometryStrings(BuildContext context) =>
    Localizations.of<AppLocalizations>(context, AppLocalizations) ??
    lookupAppLocalizations(const Locale('en'));

String geoToolLabel(AppLocalizations strings, GeoTool tool) => switch (tool) {
  GeoTool.edit => strings.geoEdit,
  GeoTool.point => strings.geoPoint,
  GeoTool.segment => strings.geoSegment,
  GeoTool.line => strings.geoLine,
  GeoTool.parallel => strings.geoParallel,
  GeoTool.circle => strings.geoCircle,
  GeoTool.polygon => strings.geoPolygon,
  GeoTool.intersection => strings.geoIntersection,
  GeoTool.midpoint => strings.geoMidpoint,
  GeoTool.perpendicular => strings.geoPerpendicular,
  GeoTool.bisector => strings.geoBisector,
  GeoTool.angleBisector => strings.geoAngleBisector,
  GeoTool.tangent => strings.geoTangent,
  GeoTool.ray => strings.geoRay,
  GeoTool.segmentLength => strings.geoSegmentLength,
  GeoTool.circle3 => strings.geoCircle3,
  GeoTool.semicircle => strings.geoSemicircle,
  GeoTool.angle => strings.geoAngle,
  GeoTool.angleSize => strings.geoAngleSize,
  GeoTool.reflect => strings.geoReflect,
  GeoTool.rotate => strings.geoRotate,
  GeoTool.dilate => strings.geoDilate,
  GeoTool.translate => strings.geoTranslate,
  GeoTool.compass => strings.geoCompass,
  GeoTool.arc => strings.geoArc,
  GeoTool.arc3 => strings.geoArc3,
  GeoTool.vector => strings.geoVector,
  GeoTool.polygonPoints => strings.geoPolygonFree,
  GeoTool.polyline => strings.geoPolyline,
  GeoTool.ellipse => strings.geoEllipse,
};

String graphToolLabel(AppLocalizations strings, GraphTool tool) => switch (tool) {
  GraphTool.edit => strings.fnEdit,
  GraphTool.create => strings.fnNewGraph,
};

IconData graphToolIcon(GraphTool tool) => switch (tool) {
  GraphTool.edit => Icons.near_me_outlined,
  GraphTool.create => Icons.add_chart,
};

const _icons = {
  GeoTool.edit: Icons.near_me_outlined,
  GeoTool.point: Icons.adjust,
  GeoTool.circle: Icons.circle_outlined,
  GeoTool.polygon: Icons.hexagon_outlined,
  GeoTool.rotate: Icons.rotate_left,
  GeoTool.dilate: Icons.zoom_out_map,
  GeoTool.translate: Icons.open_with,
  GeoTool.vector: Icons.north_east,
  GeoTool.polygonPoints: Icons.pentagon_outlined,
  GeoTool.polyline: Icons.show_chart,
};

/// Icon of a geometry tool in the current [IconTheme] colour and size.
class GeoToolIcon extends StatelessWidget {
  const GeoToolIcon(this.tool, {super.key, this.color});

  final GeoTool tool;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final icon = _icons[tool];
    final theme = IconTheme.of(context);
    final tint = color ?? theme.color ?? Theme.of(context).colorScheme.onSurface;
    if (icon != null) return Icon(icon, color: tint);
    return CustomPaint(
      size: Size.square(theme.size ?? 24),
      painter: _ConstructionIcon(tool, tint),
    );
  }
}

class _ConstructionIcon extends CustomPainter {
  final GeoTool tool;
  final Color color;
  const _ConstructionIcon(this.tool, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    final outline = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const a = Offset(6, 16), b = Offset(18, 8);
    void dot(Offset at, [double r = 2.3]) => canvas.drawCircle(at, r, paint);
    switch (tool) {
      case GeoTool.midpoint:
        canvas.drawLine(const Offset(3, 17), const Offset(21, 7), paint);
        dot(const Offset(3, 17), 1.6);
        dot(const Offset(21, 7), 1.6);
        dot(const Offset(12, 12), 3);
      case GeoTool.perpendicular:
        canvas.drawLine(const Offset(3, 19), const Offset(21, 19), paint);
        canvas.drawLine(const Offset(12, 19), const Offset(12, 3), paint);
        canvas.drawLine(const Offset(12, 15), const Offset(16, 15), paint);
        canvas.drawLine(const Offset(16, 15), const Offset(16, 19), paint);
      case GeoTool.bisector:
        canvas.drawLine(const Offset(3, 14), const Offset(21, 14), paint);
        canvas.drawLine(const Offset(12, 3), const Offset(12, 21), paint);
        dot(const Offset(3, 14), 1.8);
        dot(const Offset(21, 14), 1.8);
      case GeoTool.angleBisector:
        canvas.drawLine(const Offset(4, 20), const Offset(21, 20), paint);
        canvas.drawLine(const Offset(4, 20), const Offset(14, 4), paint);
        canvas.drawLine(const Offset(4, 20), const Offset(21, 10), paint);
        dot(const Offset(4, 20));
      case GeoTool.tangent:
        canvas.drawCircle(const Offset(10, 14), 6, outline);
        canvas.drawLine(const Offset(4, 3), const Offset(22, 14), paint);
        dot(const Offset(13.2, 8.6), 1.8);
      case GeoTool.ray:
        canvas.drawLine(const Offset(5, 18), const Offset(22, 5), paint);
        dot(const Offset(5, 18), 2.6);
        dot(const Offset(15, 10.4), 1.8);
      case GeoTool.segmentLength:
        canvas.drawLine(const Offset(4, 16), const Offset(20, 16), paint);
        dot(const Offset(4, 16));
        dot(const Offset(20, 16));
        canvas.drawLine(const Offset(4, 8), const Offset(20, 8), paint..strokeWidth = 1.2);
        canvas.drawLine(const Offset(4, 5.5), const Offset(4, 10.5), paint);
        canvas.drawLine(const Offset(20, 5.5), const Offset(20, 10.5), paint);
      case GeoTool.circle3:
        canvas.drawCircle(const Offset(12, 12), 8, outline);
        dot(const Offset(12, 4));
        dot(const Offset(5.1, 16));
        dot(const Offset(18.9, 16));
      case GeoTool.semicircle:
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 16), radius: 8),
          3.14159,
          3.14159,
          false,
          outline,
        );
        dot(const Offset(4, 16));
        dot(const Offset(20, 16));
      case GeoTool.angle:
      case GeoTool.angleSize:
        canvas.drawLine(const Offset(4, 19), const Offset(21, 19), paint);
        canvas.drawLine(const Offset(4, 19), const Offset(16, 5), paint);
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(4, 19), radius: 9),
          -0.86,
          0.86,
          false,
          outline,
        );
        if (tool == GeoTool.angleSize) dot(const Offset(16, 5));
      case GeoTool.ellipse:
        canvas.drawOval(Rect.fromCenter(center: const Offset(12, 12), width: 20, height: 12), outline);
        dot(const Offset(6.5, 12), 1.6);
        dot(const Offset(17.5, 12), 1.6);
      case GeoTool.compass:
        canvas.drawCircle(const Offset(14, 10), 7, outline);
        dot(const Offset(14, 10), 1.8);
        canvas.drawLine(const Offset(3, 21), const Offset(10, 21), paint);
        dot(const Offset(3, 21), 1.6);
        dot(const Offset(10, 21), 1.6);
      case GeoTool.arc:
      case GeoTool.arc3:
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 15), radius: 9),
          3.6,
          2.2,
          false,
          outline,
        );
        dot(const Offset(3.9, 11));
        dot(const Offset(20.1, 11));
        dot(tool == GeoTool.arc ? const Offset(12, 15) : const Offset(12, 6));
      case GeoTool.reflect:
        canvas.drawLine(const Offset(12, 3), const Offset(12, 21), paint..strokeWidth = 1.2);
        dot(const Offset(5, 12), 2.6);
        canvas.drawCircle(const Offset(19, 12), 2.4, outline);
      case GeoTool.line:
      case GeoTool.segment:
        canvas.drawLine(
          tool == GeoTool.line ? const Offset(2, 19) : a,
          tool == GeoTool.line ? const Offset(22, 5) : b,
          paint,
        );
        canvas.drawCircle(a, 2.5, paint);
        canvas.drawCircle(b, 2.5, paint);
      case GeoTool.intersection:
        canvas.drawLine(const Offset(2, 18), const Offset(22, 6), paint);
        canvas.drawLine(const Offset(6, 2), const Offset(18, 22), paint);
        canvas.drawCircle(const Offset(12, 12), 3, paint);
      case GeoTool.parallel:
        canvas.drawLine(const Offset(3, 15), const Offset(17, 4), paint);
        canvas.drawLine(const Offset(7, 20), const Offset(21, 9), paint);
      default:
        break;
    }
  }

  @override
  bool shouldRepaint(_ConstructionIcon old) =>
      old.color != color || old.tool != tool;
}
