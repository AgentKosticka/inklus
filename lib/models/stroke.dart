// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui';

/// Writing and drawing tools available.
///
/// `eraser` It's never been saved as a sign: it's only used in run time to clear existing traces.
enum ToolType {
  pen, // lapicero: trazo uniforme, filo definido
  pencil, // Pressure-sensitive width.
  highlighter, // Wide, translucent stroke.
  calligraphy, // Width varies with the stroke angle.
  brush, // Soft brush stroke.
  marker, // marcador: trazo ancho semitransparente, tipo sharpie
  spray, // Stroke with scattered particles.
  eraser, // borrador
  select, // Move or resize images without creating strokes.
  lasso, // Select strokes with a lasso.
  bucket, // Fill enclosed areas.
  text, // cajas de texto
  tape, // cinta para estudiar: banda opaca que se destapa con un toque
}

ToolType toolTypeFromName(String name) =>
    ToolType.values.firstWhere((t) => t.name == name, orElse: () => ToolType.pen);

/// A point of the figure at "world" coordinates (independent of the zoom).
///
/// [pressure] goes from 0 to 1 and reports by the stylus and is used to modulate the thickness of
/// the figure in real time.
class StrokePoint {
  final double x;
  final double y;
  final double pressure;

  const StrokePoint(this.x, this.y, this.pressure);

  Offset get offset => Offset(x, y);

  factory StrokePoint.fromOffset(Offset o, double pressure) =>
      StrokePoint(o.dx, o.dy, pressure);

  factory StrokePoint.fromJson(Map<String, dynamic> json) => StrokePoint(
        (json['x'] as num).toDouble(),
        (json['y'] as num).toDouble(),
        (json['p'] as num?)?.toDouble() ?? 0.5,
      );

  Map<String, dynamic> toJson() => {'x': x, 'y': y, 'p': pressure};
}

/// A complete sign confirmed about the page.
///
/// We store raw points (world) and geometry is generated with `perfect_freehand` at the time of
/// painting and export. Save raw points (rather than polygon) allows to redraw any zoom without
/// loss.
class Stroke {
  final String id;
  final List<StrokePoint> points;
  final ToolType tool;
  final int colorValue; // ARGB
  final double size; // Base diameter in world units.

  /// If more than 0, the strap has a color fill (picket fill). The value is the color ARGB of
  /// the fill.
  final int? fillColorValue;

  /// Index of the layer to which this figure belongs (0 = default).
  final int layerIndex;

  /// Type of shape detected (line, arrow, rectangle, circle) or null.
  final String? shapeType;

  /// Retirement `perfect_freehand` with which the trac.null = tool default values (old strokes) was
  /// drawn.
  final double? thinning;
  final double? smoothing;
  final double? streamline;

  /// Instantaneous (more from epoch) that the track was started with, only if an audio recording
  /// was currently under way: it allows to play the write at the rhythm of the audio and to leap at
  /// the moment of a tap.
  final int? ts;

  Stroke({
    required this.id,
    required this.points,
    required this.tool,
    required this.colorValue,
    required this.size,
    this.fillColorValue,
    this.layerIndex = 0,
    this.shapeType,
    this.thinning,
    this.smoothing,
    this.streamline,
    this.ts,
  });

  Color get color => Color(colorValue);

  /// A rectangle that wraps the points (with no thickness). It's calculated once: a [Stroke]
  /// confirmed is immutable (edit = create another instance).
  late final Rect pointBounds = _computeBounds();

  /// A rectangle that engulfs the painted (points + thickness). It's used to rule out off-screen
  /// (cueling) and hot-test strokes. The spray scatters particles up to `size` about every point.
  Rect get paintBounds =>
      pointBounds.inflate(tool == ToolType.spray ? size + 4 : size);

  Rect _computeBounds() {
    if (points.isEmpty) return Rect.zero;
    var left = double.infinity, top = double.infinity;
    var right = double.negativeInfinity, bottom = double.negativeInfinity;
    for (final p in points) {
      if (p.x < left) left = p.x;
      if (p.y < top) top = p.y;
      if (p.x > right) right = p.x;
      if (p.y > bottom) bottom = p.y;
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  Stroke copyWith({
    String? id,
    List<StrokePoint>? points,
    ToolType? tool,
    int? colorValue,
    double? size,
    int? fillColorValue,
    bool clearFillColor = false,
    int? layerIndex,
    String? shapeType,
    bool clearShapeType = false,
  }) =>
      Stroke(
        id: id ?? this.id,
        points: points ?? this.points,
        tool: tool ?? this.tool,
        colorValue: colorValue ?? this.colorValue,
        size: size ?? this.size,
        fillColorValue: clearFillColor ? null : (fillColorValue ?? this.fillColorValue),
        layerIndex: layerIndex ?? this.layerIndex,
        shapeType: clearShapeType ? null : (shapeType ?? this.shapeType),
        thinning: thinning,
        smoothing: smoothing,
        streamline: streamline,
        ts: ts,
      );

  /// Rejected copy [delta] (same id and attributes).
  Stroke translated(Offset delta) => copyWith(
        points: [
          for (final p in points)
            StrokePoint(p.x + delta.dx, p.y + delta.dy, p.pressure),
        ],
      );

  factory Stroke.fromJson(Map<String, dynamic> json) => Stroke(
        id: json['id'] as String,
        points: (json['points'] as List)
            .map((p) => StrokePoint.fromJson(p as Map<String, dynamic>))
            .toList(),
        tool: toolTypeFromName(json['tool'] as String),
        colorValue: (json['color'] as num).toInt(),
        size: (json['size'] as num).toDouble(),
        fillColorValue: (json['fillColor'] as num?)?.toInt(),
        layerIndex: (json['layer'] as num?)?.toInt() ?? 0,
        shapeType: json['shape'] as String?,
        thinning: (json['th'] as num?)?.toDouble(),
        smoothing: (json['sm'] as num?)?.toDouble(),
        streamline: (json['sl'] as num?)?.toDouble(),
        ts: (json['ts'] as num?)?.toInt(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'points': points.map((p) => p.toJson()).toList(),
        'tool': tool.name,
        'color': colorValue,
        'size': size,
        if (fillColorValue != null) 'fillColor': fillColorValue,
        if (layerIndex != 0) 'layer': layerIndex,
        if (shapeType != null) 'shape': shapeType,
        if (thinning != null) 'th': thinning,
        if (smoothing != null) 'sm': smoothing,
        if (streamline != null) 'sl': streamline,
        if (ts != null) 'ts': ts,
      };
}
