// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart' hide Page;

import '../../constants.dart';
import '../../logic/stroke_engine.dart';
import '../../models/image_item.dart';
import '../theme/dark_page.dart';
import 'dark_canvas.dart';
import 'graph_painter.dart';
import '../../models/page.dart';
import '../../logic/geometry_labels.dart';
import '../../models/construction.dart';
import '../../models/stroke.dart';
import '../../models/template.dart';
import '../../models/text_item.dart';
import '../../models/text_layout.dart';

export '../../models/text_layout.dart' show textItemAlign, textItemStyle;

// Re-export constant for compatibility with important files world_painter.
const paperColor = kPaperColorLight;
const deskColor = kDeskColorLight;
const paperColorDark = kPaperColorDark;
const deskColorDark = kDeskColorDark;

/// He paints the "world" (template + images + strokes) inside [visibleWorldRect].
///
/// It's used both on screen (with the light transformation applied by the call) and at export to
/// PDF / image (with rect of content). That's how what you see is exactly what you export.
///
/// [omitTemplate] = true: does not draw the template (clear background). [omitImages] = true: Do
/// not draw images (only strokes). [paintDesk] = false: does not paint the bottom of the desk (when
/// several stackled leaves are painted, only the first paints them, otherwise they cover up the
/// already drawn neighbours). [darkPage] = true: what is painted will be shown through the dark page
/// filter, so pictures are painted turned round beforehand and come out in their own colours.
void paintWorld(
  Canvas canvas, {
  required Rect visibleWorldRect,
  required Page page,
  required Size sheetSize,
  required Map<String, ui.Image> imageCache,
  bool omitTemplate = false,
  double viewScale = 1,
  bool omitImages = false,
  bool isDark = false,
  bool paintDesk = true,
  bool darkPage = false,
  int? replayUntil,
}) {
  final template = page.template;

  // General fund (omitted if omitTemplate) ---- The paper SIEMpRE remains with its own color (white
  // / kPaperColorLight). The "desk" around the leaf only gets dark in dark mode.
  if (!omitTemplate && paintDesk) {
    final onDesk = template.isFinite || template.scroll;
    final bg = isDark
        ? (onDesk ? kDeskColorDark : kPaperColorLight)
        : (onDesk ? kDeskColorLight : kPaperColorLight);
    canvas.drawRect(visibleWorldRect, Paint()..color = bg);
  }
  // A long page: its paper, as long as it has grown.
  final strip = template.strip;
  if (!omitTemplate && strip != null) {
    canvas.drawRect(strip.shift(const Offset(0, 3)).inflate(1), Paint()..color = const Color(0x22000000));
    canvas.drawRect(strip, Paint()..color = kPaperColorLight);
  }

  // ---- Template + contents: cut to the sheet if finite ---- For finite templates, TODO (template
  // pattern + images + strokes) is cut to the rect of the sheet. Thus the user sees clearly where
  // you can write and where you can't write.
  //
  // Derogation: _drawSheet (the white sheet with shade) is drawn BEFORE the clip so that the shade
  // will be visible on the desk.
  if (!omitTemplate && template.type == TemplateType.sheet) {
    _drawSheet(canvas, sheetSize, page, isDark: isDark);
  }
  // For finite custom without an image, also draw the sheet before clip.
  if (!omitTemplate && template.type == TemplateType.custom && template.isFinite) {
    final img = template.imagePath == null ? null : imageCache[template.imagePath];
    _drawSheet(canvas, sheetSize, page, image: img, isDark: isDark);
  }

  canvas.save();
  final sheetRect = Rect.fromCenter(
    center: Offset.zero,
    width: sheetSize.width,
    height: sheetSize.height,
  );
  if (template.isFinite && !omitTemplate) {
    canvas.clipRect(sheetRect);
  } else if (strip != null && !omitTemplate) {
    canvas.clipRect(strip);
  }

  if (!omitTemplate) {
    switch (template.type) {
      case TemplateType.blank:
        // To finite blank, draw the white paper into the clip.
        if (template.isFinite) {
          canvas.drawRect(sheetRect, Paint()..color = kPaperColorLight);
        }
        break;
      case TemplateType.sheet:
        // Already drawn before clip (visible shade). Here only fill the white rect into clip.
        canvas.drawRect(sheetRect, Paint()..color = kPaperColorLight);
        break;
      case TemplateType.ruled:
        // To finite rusted, first draw white background.
        if (template.isFinite) {
          canvas.drawRect(sheetRect, Paint()..color = kPaperColorLight);
        }
        _drawRuled(
          canvas,
          visibleWorldRect,
          template,
          isDark: isDark,
          // On finite sheet the margin goes with the left edge of the leaf (focused on the origin)
          // and with an infinite canvas with respect to the origin.
          marginOriginX: template.isFinite ? sheetRect.left : (strip?.left ?? 0),
          viewScale: viewScale,
        );
        break;
      case TemplateType.grid:
        if (template.isFinite) {
          canvas.drawRect(sheetRect, Paint()..color = kPaperColorLight);
        }
        _drawGrid(canvas, visibleWorldRect, template, isDark: isDark, viewScale: viewScale);
        break;
      case TemplateType.custom:
        // That's been drawn before the clip if it's finite.
        if (!template.isFinite) {
          final img = template.imagePath == null ? null : imageCache[template.imagePath];
          if (img == null) {
            _drawGrid(canvas, visibleWorldRect, template, viewScale: viewScale);
          } else {
            _drawTiledImage(canvas, visibleWorldRect, img, viewScale: viewScale);
          }
        }
        // For finite custom with image, _drawSheet He's been filled up.
        break;
      case TemplateType.music:
        if (template.isFinite) {
          canvas.drawRect(sheetRect, Paint()..color = kPaperColorLight);
        }
        _drawMusicStaff(canvas, visibleWorldRect, template, isDark: isDark, viewScale: viewScale);
        break;
      case TemplateType.planner:
        if (template.isFinite) {
          canvas.drawRect(sheetRect, Paint()..color = kPaperColorLight);
        }
        _drawPlanner(canvas, visibleWorldRect, template, isDark: isDark, viewScale: viewScale);
        break;
      case TemplateType.habit:
        if (template.isFinite) {
          canvas.drawRect(sheetRect, Paint()..color = kPaperColorLight);
        }
        _drawHabitTracker(canvas, visibleWorldRect, template, isDark: isDark, viewScale: viewScale);
        break;
      case TemplateType.dots:
        if (template.isFinite) {
          canvas.drawRect(sheetRect, Paint()..color = kPaperColorLight);
        }
        _drawDotGrid(canvas, visibleWorldRect, template, isDark: isDark, viewScale: viewScale);
        break;
      case TemplateType.millimeter:
        if (template.isFinite) {
          canvas.drawRect(sheetRect, Paint()..color = kPaperColorLight);
        }
        _drawMillimeter(canvas, visibleWorldRect, template, isDark: isDark, viewScale: viewScale);
        break;
      case TemplateType.hex:
        if (template.isFinite) {
          canvas.drawRect(sheetRect, Paint()..color = kPaperColorLight);
        }
        _drawHex(canvas, visibleWorldRect, template, isDark: isDark, viewScale: viewScale);
        break;
      case TemplateType.cornell:
      case TemplateType.weekly:
      case TemplateType.monthly:
      case TemplateType.todo:
      case TemplateType.storyboard:
        canvas.drawRect(sheetRect, Paint()..color = kPaperColorLight);
        drawStructuredSheet(canvas, sheetRect, template.type,
            color: _adaptiveLineColor(template, isDark: isDark),
            hairline: _hairline(viewScale));
        break;
    }
  }

  // ---- Content: images, strokes and texts-- -- For finite templates, we are already inside
  // clipRect from the leaf. It only paints what intersects [visibleWorldRect] (cilling): with
  // thousands of strokes, the cost per frame depends on how visible, and not how much.
  final layers = _LayerPainter(canvas, page, visibleWorldRect);

  if (!omitImages) {
    for (final item in page.images) {
      if (!visibleWorldRect.overlaps(_imageBounds(item))) continue;
      // A photo with its lightness turned round is a negative. On a dark page it is painted
      // already turned, so the page's filter turns it back.
      final exactDark = darkPage && DarkPage.exact;
      final img = imageCache[exactDark ? darkImageKey(item.localPath) : item.localPath];
      if (img == null) continue;
      if (!layers.enter(item.layerIndex)) continue;
      canvas.save();
      canvas.translate(item.x, item.y);
      canvas.rotate(item.rotation);
      canvas.drawImageRect(
        img,
        item.sourceRect(Size(img.width.toDouble(), img.height.toDouble())),
        Rect.fromCenter(center: Offset.zero, width: item.width, height: item.height),
        darkPage && !exactDark ? _imagePaintUndoDark : _imagePaint,
      );
      canvas.restore();
    }
  }

  if (page.geometry.isNotEmpty) {
    layers.close();
    _paintGeometry(canvas, page.geometry, visibleWorldRect);
  }

  // Reproduction of audio: what's written after the current instant goes into a pitted passing
  // apart (above and the exact order doesn't matter there).
  final ahead = <Stroke>[];
  for (final stroke in page.strokes) {
    if (!visibleWorldRect.overlaps(stroke.paintBounds)) continue;
    if (replayUntil != null && (stroke.ts ?? 0) > replayUntil) {
      ahead.add(stroke);
      continue;
    }
    if (!layers.enter(stroke.layerIndex)) continue;
    paintStroke(canvas, stroke);
  }

  for (final item in page.textItems) {
    if (!layers.enter(item.layerIndex)) continue;
    _paintTextItem(canvas, item);
  }
  layers.close();

  if (ahead.isNotEmpty) {
    canvas.saveLayer(visibleWorldRect, Paint()..color = const Color(0x2E000000));
    for (final stroke in ahead) {
      final i = stroke.layerIndex;
      if (i < page.layers.length && !page.layers[i].visible) continue;
      paintStroke(canvas, stroke);
    }
    canvas.restore();
  }

  canvas.restore();
}

final Paint _imagePaint = Paint()..filterQuality = FilterQuality.medium;
final Paint _imagePaintUndoDark = Paint()
  ..filterQuality = FilterQuality.medium
  ..colorFilter = kDarkPageUndoFilter;

/// Reast that contains the image even if rotated (circle).
Rect _imageBounds(ImageItem item) {
  final r = sqrt(item.width * item.width + item.height * item.height) / 2;
  return Rect.fromCircle(center: Offset(item.x, item.y), radius: r);
}

/// It applying layer visibility and opacity while painting elements in order.
///
/// The consecutive elements of a same translucent layer share a single `saveLayer` (before there was
/// one by item, with `Rect.zero` as boundaries, what could cut the contents). Also, the strokes
/// that overlap within the layer do not get dark with each other.
class _LayerPainter {
  final Canvas canvas;
  final Page page;
  final Rect bounds;
  int? _open;

  _LayerPainter(this.canvas, this.page, this.bounds);

  /// Prepare the canvas to paint an element of [layerIndex]. Returns false if the layer is hidden
  /// (the item should not be pitted).
  bool enter(int layerIndex) {
    final layer = layerIndex < page.layers.length ? page.layers[layerIndex] : null;
    if (layer != null && !layer.visible) return false;
    final opacity = layer?.opacity ?? 1.0;
    if (_open != null && _open != layerIndex) close();
    if (opacity < 1.0 && _open == null) {
      canvas.saveLayer(
        bounds,
        Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
      );
      _open = layerIndex;
    }
    return true;
  }

  void close() {
    if (_open != null) {
      canvas.restore();
      _open = null;
    }
  }
}

/// The pattern of [template] over [area] of the world, as a page shows it. For previews: a
/// sheet with its own layout is drawn to fill [area].
void paintPagePattern(Canvas canvas, Rect area, PageTemplate template, {double viewScale = 1}) {
  canvas.save();
  canvas.clipRect(area);
  switch (template.type) {
    case TemplateType.blank:
    case TemplateType.sheet:
    case TemplateType.custom:
      break;
    case TemplateType.ruled:
      _drawRuled(canvas, area, template, marginOriginX: area.left, viewScale: viewScale);
    case TemplateType.grid:
      _drawGrid(canvas, area, template, viewScale: viewScale);
    case TemplateType.dots:
      _drawDotGrid(canvas, area, template, viewScale: viewScale);
    case TemplateType.hex:
      _drawHex(canvas, area, template, viewScale: viewScale);
    case TemplateType.millimeter:
      _drawMillimeter(canvas, area, template, viewScale: viewScale);
    case TemplateType.music:
      _drawMusicStaff(canvas, area, template, viewScale: viewScale);
    case TemplateType.planner:
      _drawPlanner(canvas, area, template, viewScale: viewScale);
    case TemplateType.habit:
      _drawHabitTracker(canvas, area, template, viewScale: viewScale);
    case TemplateType.cornell:
    case TemplateType.weekly:
    case TemplateType.monthly:
    case TemplateType.todo:
    case TemplateType.storyboard:
      drawStructuredSheet(canvas, area, template.type,
          color: _adaptiveLineColor(template), hairline: _hairline(viewScale));
  }
  canvas.restore();
}

// ---------------------------------------------------------------------------
// Plantillas
// ---------------------------------------------------------------------------

void _drawSheet(Canvas canvas, Size sheetSize, Page page, {ui.Image? image, bool isDark = false}) {
  final sheetRect = Rect.fromCenter(
    center: Offset.zero,
    width: sheetSize.width,
    height: sheetSize.height,
  );
  final rrect = RRect.fromRectAndRadius(sheetRect, const Radius.circular(6));
  final path = Path()..addRRect(rrect);

  // A more pronounced shade for paper to be clearly distinguished from the desk, both light and
  // dark.
  canvas.drawShadow(path, Colors.black.withValues(alpha: isDark ? 0.5 : 0.25), 18, false);
  // Second (softer) shade to give depth.
  canvas.drawShadow(path, Colors.black.withValues(alpha: isDark ? 0.3 : 0.12), 8, false);

  // Paper's always target independently of the topic.
  canvas.drawPath(path, Paint()..color = kPaperColorLight);
  if (image != null) {
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      sheetRect,
      Paint()
        ..filterQuality = FilterQuality.high
        ..colorFilter = _backgroundFilter(canvas),
    );
  }

  // Loan paper: more visible to clear clear the writing area. A semi-transparent white border is
  // used in dark mode.
  canvas.drawRRect(
    rrect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = isDark ? 1.5 : 1.2
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.2)
          : Colors.black.withValues(alpha: 0.2),
  );
}

/// Level of detail of template patterns.
///
/// Returns the actual space: if on screen the lines / points would be less than [minPx] pixels, the
/// space (one in every 2, 4, 8) doubles. Thus, as the zoom moves away from an infinite canvas
/// hundreds of thousands of pritists are not generated by frame and the pattern remains legible.
double _lodSpacing(double spacing, double viewScale, double minPx) {
  if (spacing <= 0) return 1e9; // defensivo: nunca dividir por 0
  var s = spacing;
  while (s * viewScale < minPx) {
    s *= 2;
  }
  return s;
}

/// Glossary line in world units to measure [px] On screen (clear lines to any zoom: they do not
/// disappear or get fat).
double _hairline(double viewScale, [double px = 1]) =>
    px / (viewScale <= 0 ? 1 : viewScale);

/// Returns the line color to be visible on paper.
///
/// Since paper is always white (even dark), lines only have to be adjusted if they are too clear
/// (difficult to see on white background).
Color _adaptiveLineColor(PageTemplate template, {bool isDark = false}) {
  // The paper's always white → The lines should always be dark and visible. If the original color's
  // very clear, get some dark.
  final hsl = HSLColor.fromColor(template.lineColor);
  if (hsl.lightness > 0.75) {
    return hsl.withLightness(0.60).toColor();
  }
  return template.lineColor;
}

void _drawRuled(
  Canvas canvas,
  Rect visible,
  PageTemplate template, {
  bool isDark = false,
  double marginOriginX = 0,
  double viewScale = 1,
}) {
  final paint = Paint()
    ..color = _adaptiveLineColor(template, isDark: isDark)
    ..strokeWidth = _hairline(viewScale);
  final spacing = _lodSpacing(template.spacing, viewScale, 5);
  // Text lines.
  final startY = (visible.top / spacing).floor() * spacing;
  for (var y = startY; y <= visible.bottom; y += spacing) {
    canvas.drawLine(Offset(visible.left, y), Offset(visible.right, y), paint);
  }
  // Margen vertical tipo cuaderno.
  final margin = marginOriginX + template.spacing * 1.6;
  canvas.drawLine(
    Offset(margin, visible.top),
    Offset(margin, visible.bottom),
    Paint()
      ..color = const Color(0xFFE57373)
      ..strokeWidth = _hairline(viewScale, 1.3),
  );
}

void _drawGrid(Canvas canvas, Rect visible, PageTemplate template,
    {bool isDark = false, double viewScale = 1}) {
  final paint = Paint()
    ..color = _adaptiveLineColor(template, isDark: isDark)
    ..strokeWidth = _hairline(viewScale);
  final spacing = _lodSpacing(template.spacing, viewScale, 6);
  final startX = (visible.left / spacing).floor() * spacing;
  final startY = (visible.top / spacing).floor() * spacing;
  for (var x = startX; x <= visible.right; x += spacing) {
    canvas.drawLine(Offset(x, visible.top), Offset(x, visible.bottom), paint);
  }
  for (var y = startY; y <= visible.bottom; y += spacing) {
    canvas.drawLine(Offset(visible.left, y), Offset(visible.right, y), paint);
  }
}

/// A page's background picture (a PDF page, a scanned sheet) is paper: on a dark page it is shown
/// turned, like the paper, so a white page with black print reads light on dark. Photos placed on
/// the page keep their colours.
ColorFilter? _backgroundFilter(Canvas canvas) => canvas is DarkCanvas ? kDarkPageFilter : null;

void _drawTiledImage(Canvas canvas, Rect visible, ui.Image img, {double viewScale = 1}) {
  if (img.width == 0 || img.height == 0) return;
  final w = img.width.toDouble();
  final h = img.height.toDouble();
  // Too many tiny tights as they get far from the zoom: they are bad to draw.
  if ((visible.width / w) * (visible.height / h) > 400) return;
  final startX = (visible.left / w).floor();
  final endX = (visible.right / w).ceil() - 1;
  final startY = (visible.top / h).floor();
  final endY = (visible.bottom / h).ceil() - 1;
  final paint = Paint()
    ..filterQuality = FilterQuality.low
    ..colorFilter = _backgroundFilter(canvas);
  final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
  for (var ix = startX; ix <= endX; ix++) {
    for (var iy = startY; iy <= endY; iy++) {
      canvas.drawImageRect(
        img,
        src,
        Rect.fromLTWH(ix * w, iy * h, w, h),
        paint,
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Contenido
// ---------------------------------------------------------------------------

/// The spray particles have been chewed as Picture at the instance of a figure (before they were
/// generated 12-20 circles per point at each repainting).
final Expando<ui.Picture> _sprayCache = Expando('spray');

/// The same particles recorded with the colours a dark page shows.
final Expando<ui.Picture> _sprayCacheDark = Expando('spray dark');

/// Draw the particles from the spray. Determinist seed per id: the result is identical while
/// drawing and once confirmed.
void _drawSprayParticles(Canvas canvas, Stroke stroke) {
  final color = StrokeEngine.paintColor(stroke);
  final random = Random(stroke.id.hashCode);
  final paint = Paint()..style = PaintingStyle.fill;
  final radius = stroke.size;
  for (final point in stroke.points) {
    final center = point.offset;
    final count = 12 + random.nextInt(8);
    for (var i = 0; i < count; i++) {
      final angle = random.nextDouble() * 2 * pi;
      final dist = random.nextDouble() * radius;
      final dotRadius = 0.8 + random.nextDouble() * 2.5;
      paint.color = color.withValues(alpha: 0.15 + random.nextDouble() * 0.35);
      canvas.drawCircle(
        Offset(center.dx + cos(angle) * dist, center.dy + sin(angle) * dist),
        dotRadius,
        paint,
      );
    }
  }
}

final Paint _fillPaint = Paint()..style = PaintingStyle.fill;

/// He paints a confirmed figure (uses paths / pics).
void paintStroke(Canvas canvas, Stroke stroke) {
  // Aerosol: dispersed particles instead of a solid figure.
  if (stroke.tool == ToolType.spray) {
    if (stroke.points.length < 2) return;
    final cache = canvas is DarkCanvas ? _sprayCacheDark : _sprayCache;
    var picture = cache[stroke];
    if (picture == null) {
      final recorder = ui.PictureRecorder();
      final into = Canvas(recorder);
      _drawSprayParticles(canvas is DarkCanvas ? DarkCanvas(into) : into, stroke);
      picture = recorder.endRecording();
      cache[stroke] = picture;
    }
    canvas.drawPicture(picture);
    return;
  }
  if (StrokeEngine.outlineFor(stroke).length < 3) return;
  final path = StrokeEngine.pathFor(stroke);
  // If you have fillColorValue, draw the pint first.
  if (stroke.fillColorValue != null) {
    _fillPaint.color = Color(stroke.fillColorValue!);
    canvas.drawPath(path, _fillPaint);
  }
  _fillPaint.color = StrokeEngine.paintColor(stroke);
  canvas.drawPath(path, _fillPaint);

  // If an arrow, draw the triangular head at the end.
  if (stroke.shapeType == 'arrow' && stroke.points.length >= 2) {
    _drawArrowHead(canvas, stroke);
  }
}

/// He puts his figure into progress (points still changing: cache free). He uses the same color /
/// alpha and the same adjustments as his confirmed.
void paintActiveStroke(Canvas canvas, Stroke stroke) {
  if (stroke.points.length < 2) return;
  if (stroke.tool == ToolType.spray) {
    _drawSprayParticles(canvas, stroke);
    return;
  }
  final outline = StrokeEngine.outlineForPoints(
    stroke.points,
    stroke.tool,
    stroke.size,
    thinning: stroke.thinning,
    smoothing: stroke.smoothing,
    streamline: stroke.streamline,
  );
  if (outline.length < 3) return;
  _fillPaint.color = StrokeEngine.paintColor(stroke);
  canvas.drawPath(Path()..addPolygon(outline, true), _fillPaint);
}

/// Draw the head of an arrow at the end of the face.
void _drawArrowHead(Canvas canvas, Stroke stroke) {
  final first = stroke.points.first.offset;
  final last = stroke.points.last.offset;
  final dir = last - first;
  if (dir.distance < 10) return;

  final headLength = stroke.size * 3.5; // longitud de la punta
  final headWidth = stroke.size * 2.5;
  final angle = dir.direction;

  // The base of the tip (point after the tip).
  final base = last - Offset(cos(angle), sin(angle)) * headLength;
  final perp = Offset(-sin(angle), cos(angle));
  final left = base + perp * (headWidth / 2);
  final right = base - perp * (headWidth / 2);

  final arrowPath = Path()
    ..moveTo(last.dx, last.dy)
    ..lineTo(left.dx, left.dy)
    ..lineTo(right.dx, right.dy)
    ..close();

  _fillPaint.color = StrokeEngine.paintColor(stroke);
  canvas.drawPath(arrowPath, _fillPaint);
}

void _paintTextItem(Canvas canvas, TextItem item) {
  final textPainter = TextPainter(
    text: spanOn(canvas, buildTextItemSpan(item, item.text, item.runs, textItemStyle(item))),
    textAlign: textItemAlign(item),
    textDirection: TextDirection.ltr,
  );
  textPainter.layout(minWidth: item.width, maxWidth: item.width);
  textPainter.paint(
    canvas,
    Offset(item.x - item.width / 2, item.y - item.height / 2),
  );
  textPainter.dispose();
}

/// Music pentagram (5 lines per group, infinity).
void _drawMusicStaff(Canvas canvas, Rect visible, PageTemplate template,
    {bool isDark = false, double viewScale = 1}) {
  final paint = Paint()
    ..color = _adaptiveLineColor(template, isDark: isDark)
    ..strokeWidth = _hairline(viewScale);
  // With the zoom far away the 5 lines are merged: do not draw.
  if (template.spacing * 0.4 * viewScale < 2) return;
  final groupSpacing = template.spacing * 3; // distancia entre grupos
  final lineSpacing = template.spacing * 0.4; // Line spacing.
  final startY = (visible.top / groupSpacing).floor() * groupSpacing;
  for (var gy = startY; gy <= visible.bottom; gy += groupSpacing) {
    for (var li = 0; li < 5; li++) {
      final y = gy + li * lineSpacing;
      canvas.drawLine(Offset(visible.left, y), Offset(visible.right, y), paint);
    }
  }
}

/// Weekly program (columns per day, infinity).
void _drawPlanner(Canvas canvas, Rect visible, PageTemplate template,
    {bool isDark = false, double viewScale = 1}) {
  final paint = Paint()
    ..color = _adaptiveLineColor(template, isDark: isDark)
    ..strokeWidth = _hairline(viewScale);
  final spacing = _lodSpacing(template.spacing, viewScale, 5);
  // Horizontal lines.
  final startY = (visible.top / spacing).floor() * spacing;
  for (var y = startY; y <= visible.bottom; y += spacing) {
    canvas.drawLine(Offset(visible.left, y), Offset(visible.right, y), paint);
  }
  // Vertical lines (separate days).
  final dayWidth = spacing * 3;
  final startX = (visible.left / dayWidth).floor() * dayWidth;
  for (var x = startX; x <= visible.right; x += dayWidth) {
    canvas.drawLine(Offset(x, visible.top), Offset(x, visible.bottom), paint);
  }
}

/// Tracker of habits (grid with checkboxes, infinite).
void _drawHabitTracker(Canvas canvas, Rect visible, PageTemplate template,
    {bool isDark = false, double viewScale = 1}) {
  // Fitted boxes (earlier they came out as stuffed squares).
  final paint = Paint()
    ..color = _adaptiveLineColor(template, isDark: isDark).withValues(alpha: 0.7)
    ..style = PaintingStyle.stroke
    ..strokeWidth = _hairline(viewScale);
  final spacing = _lodSpacing(template.spacing, viewScale, 10);
  final startX = (visible.left / spacing).floor() * spacing;
  final startY = (visible.top / spacing).floor() * spacing;
  // A plate of points / boxes.
  for (var x = startX; x <= visible.right; x += spacing) {
    for (var y = startY; y <= visible.bottom; y += spacing) {
      canvas.drawRect(
        Rect.fromCenter(center: Offset(x, y), width: spacing * 0.6, height: spacing * 0.6),
        paint,
      );
    }
  }
}

/// Mimetered paper: 3 line levels (1 mm, 5 mm, 1 cm) with 1 mm) 3.78 px (96 dpi). When the zoom is
/// moved away, the melting levels are omitted.
void _drawMillimeter(Canvas canvas, Rect visible, PageTemplate template,
    {bool isDark = false, double viewScale = 1}) {
  const mm = 96 / 25.4;
  final base = _adaptiveLineColor(template, isDark: isDark);
  void lines(double step, double alpha, double width) {
    if (step * viewScale < 4) return;
    final paint = Paint()
      ..color = base.withValues(alpha: alpha)
      ..strokeWidth = _hairline(viewScale) * width;
    for (var x = (visible.left / step).floor() * step; x <= visible.right; x += step) {
      canvas.drawLine(Offset(x, visible.top), Offset(x, visible.bottom), paint);
    }
    for (var y = (visible.top / step).floor() * step; y <= visible.bottom; y += step) {
      canvas.drawLine(Offset(visible.left, y), Offset(visible.right, y), paint);
    }
  }

  lines(mm, 0.35, 0.6);
  lines(mm * 5, 0.6, 0.8);
  lines(mm * 10, 0.95, 1.2);
}

/// Leaves with structure (Cornell, week, month, tasks, storage) about [sheet]. Pure geometry
/// function: they share canvas and export.
void drawStructuredSheet(Canvas canvas, Rect sheet, TemplateType type,
    {required Color color, double hairline = 1}) {
  final line = Paint()
    ..color = color
    ..strokeWidth = hairline;
  final soft = Paint()
    ..color = color.withValues(alpha: 0.45)
    ..strokeWidth = hairline;
  final m = sheet.width * 0.06; // margen
  final area = Rect.fromLTRB(sheet.left + m, sheet.top + m, sheet.right - m, sheet.bottom - m);
  void h(double y, Paint p, [double? x1, double? x2]) =>
      canvas.drawLine(Offset(x1 ?? area.left, y), Offset(x2 ?? area.right, y), p);
  void v(double x, Paint p, [double? y1, double? y2]) =>
      canvas.drawLine(Offset(x, y1 ?? area.top), Offset(x, y2 ?? area.bottom), p);

  switch (type) {
    case TemplateType.cornell:
      // Title, key thought column (30%), broken notes and summation.
      final titleY = area.top + area.height * 0.08;
      final summaryY = area.bottom - area.height * 0.18;
      final cueX = area.left + area.width * 0.3;
      canvas.drawRect(area, line..style = PaintingStyle.stroke);
      h(titleY, line);
      h(summaryY, line);
      v(cueX, line, titleY, summaryY);
      for (var y = titleY + 40; y < summaryY - 10; y += 40) {
        h(y, soft, cueX, area.right);
      }
      for (var y = summaryY + 40; y < area.bottom - 10; y += 40) {
        h(y, soft);
      }
    case TemplateType.weekly:
      // 7 blocks (L-V in two columns + S / D) with line.
      final colW = area.width / 2;
      final rowH = area.height / 4;
      for (var i = 0; i < 8; i++) {
        final r = Rect.fromLTWH(
            area.left + (i % 2) * colW, area.top + (i ~/ 2) * rowH, colW, rowH);
        canvas.drawRect(r, line..style = PaintingStyle.stroke);
        h(r.top + 34, line, r.left, r.right);
        for (var y = r.top + 34 + 36; y < r.bottom - 8; y += 36) {
          h(y, soft, r.left + 8, r.right - 8);
        }
      }
    case TemplateType.monthly:
      // Day head + 6 rows × 7 columns.
      final head = area.top + 56;
      final cw = area.width / 7;
      final ch = (area.bottom - head) / 6;
      canvas.drawRect(area, line..style = PaintingStyle.stroke);
      h(head, line);
      for (var i = 1; i < 7; i++) {
        v(area.left + cw * i, line);
      }
      for (var i = 1; i < 6; i++) {
        h(head + ch * i, line);
      }
    case TemplateType.todo:
      // Section 3 (priority)
      final rowH = 52.0;
      var n = 0;
      for (var y = area.top + 70; y < area.bottom - 10; y += rowH, n++) {
        h(y + rowH - 8, soft, area.left + 44, area.right);
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(area.left + 6, y + rowH - 8 - 30, 28, 28), const Radius.circular(6)),
            n < 3 ? (Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = hairline * 2)
                  : (Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = hairline));
      }
      h(area.top + 50, line);
    case TemplateType.storyboard:
      // 2 columns × 3 rows of 16: 9 cartoons with line for action.
      const cols = 2, rows = 3;
      final gap = area.width * 0.04;
      final fw = (area.width - gap * (cols - 1)) / cols;
      final fh = fw * 9 / 16;
      final cell = (area.height - 0) / rows;
      for (var r = 0; r < rows; r++) {
        for (var c = 0; c < cols; c++) {
          final x = area.left + c * (fw + gap);
          final y = area.top + r * cell;
          canvas.drawRect(Rect.fromLTWH(x, y, fw, fh), line..style = PaintingStyle.stroke);
          for (var i = 1; i <= 2; i++) {
            final ly = y + fh + 28.0 * i;
            if (ly < y + cell - 6) h(ly, soft, x, x + fw);
          }
        }
      }
    default:
      break;
  }
}

/// A honeycomb: hexagons standing on a corner, about [PageTemplate.spacing] across.
void _drawHex(Canvas canvas, Rect visible, PageTemplate template,
    {bool isDark = false, double viewScale = 1}) {
  final paint = Paint()
    ..color = _adaptiveLineColor(template, isDark: isDark)
    ..strokeWidth = _hairline(viewScale);
  // The side, doubled while it would be too small to see, so a far view stays cheap.
  final side = _lodSpacing(template.spacing * 0.6, viewScale, 9);
  final w = side * 1.7320508075688772, rowHeight = side * 1.5;
  final firstRow = ((visible.top - side) / rowHeight).floor();
  final lastRow = ((visible.bottom + side) / rowHeight).ceil();
  final firstCol = (visible.left / w).floor() - 1;
  final lastCol = (visible.right / w).ceil() + 1;
  final count = (lastRow - firstRow + 1) * (lastCol - firstCol + 1);
  if (count <= 0 || count > 200000) return;
  // Each hexagon brings three of its sides; the other three belong to its neighbours.
  final lines = Float32List(count * 12);
  var i = 0;
  for (var row = firstRow; row <= lastRow; row++) {
    final cy = row * rowHeight;
    final shift = row.isOdd ? w / 2 : 0.0;
    for (var col = firstCol; col <= lastCol; col++) {
      final cx = col * w + shift;
      final l = cx - w / 2, r = cx + w / 2, top = cy - side, shoulder = cy - side / 2;
      lines[i++] = l; lines[i++] = shoulder; lines[i++] = cx; lines[i++] = top;
      lines[i++] = cx; lines[i++] = top; lines[i++] = r; lines[i++] = shoulder;
      lines[i++] = r; lines[i++] = shoulder; lines[i++] = r; lines[i++] = cy + side / 2;
    }
  }
  canvas.drawRawPoints(ui.PointMode.lines, lines, paint);
}

/// A plate of points (dot grid, infinite).
void _drawDotGrid(Canvas canvas, Rect visible, PageTemplate template,
    {bool isDark = false, double viewScale = 1}) {
  final paint = Paint()
    ..color = _adaptiveLineColor(template, isDark: isDark)
    ..style = PaintingStyle.fill;
  final spacing = _lodSpacing(template.spacing, viewScale, 10);
  final startX = (visible.left / spacing).floor() * spacing;
  final startY = (visible.top / spacing).floor() * spacing;
  // At least point ~ 1.2 px on screen so that it doesn't go away.
  final dotRadius = max(template.spacing * 0.06, _hairline(viewScale, 1.2));
  for (var x = startX; x <= visible.right; x += spacing) {
    for (var y = startY; y <= visible.bottom; y += spacing) {
      canvas.drawCircle(Offset(x, y), dotRadius, paint);
    }
  }
}

/// A page's contents rectangle (to export infinite canvas).
Rect contentBounds(Page page, {double padding = kExportContentPadding}) {
  var bounds = Rect.zero;
  var hasContent = false;
  for (final s in page.strokes) {
    if (s.points.isEmpty) continue;
    final r = s.paintBounds;
    bounds = hasContent ? bounds.expandToInclude(r) : r;
    hasContent = true;
  }
  for (final i in page.images) {
    final r = _imageBounds(i);
    bounds = hasContent ? bounds.expandToInclude(r) : r;
    hasContent = true;
  }
  for (final t in page.textItems) {
    final r = Rect.fromCenter(center: Offset(t.x, t.y), width: t.width, height: t.height);
    bounds = hasContent ? bounds.expandToInclude(r) : r;
    hasContent = true;
  }
  final figures = resolveGeometry(page.geometry);
  for (var i=0; i<figures.length; i++) {
    final f = figures[i];
    if (f == null) continue;
    if (f.kind == GeoKind.graph) {
      bounds = hasContent ? bounds.expandToInclude(f.box) : f.box;
      hasContent = true;
      continue;
    }
    final radius = switch(f.kind) {
      GeoKind.circle => f.v.distance,
      GeoKind.polygon => f.v.distance / sin(pi/page.geometry[i].sides),
      _ => 24.0,
    };
    final r = Rect.fromCircle(center:f.p,radius:radius);
    bounds = hasContent ? bounds.expandToInclude(r) : r;
    hasContent = true;
  }
  if (!hasContent) {
    return const Rect.fromLTWH(-400, -300, 800, 600);
  }
  return bounds.inflate(padding);
}

void _paintGeometry(Canvas canvas, List<Construction> nodes, Rect bounds) {
  if (nodes.isEmpty) return;
  final figures = resolveGeometry(nodes);
  final pen = Paint()..color = kAccentColor..strokeWidth = 2..style = PaintingStyle.stroke;
  // Graphs lie under the rest: what is constructed on one stays visible.
  for (final node in nodes) {
    if (node.kind == GeoKind.graph) paintGraph(canvas, node, bounds);
  }
  // Fills first, so every outline and point stays on top of them.
  for (var i = 0; i < figures.length; i++) {
    final f = figures[i];
    if (f == null || nodes[i].fill == 0 || !f.closed) continue;
    final area = Path();
    if (f.kind == GeoKind.circle) {
      area.addOval(Rect.fromCircle(center:f.p,radius:f.v.distance));
    } else {
      area.addPolygon(f.outline.isNotEmpty ? f.outline : f.polygonVertices(nodes[i].sides).toList(),true);
    }
    canvas.drawPath(area, Paint()..color = Color(nodes[i].fill));
  }
  for (var i = 0; i < figures.length; i++) {
    final f = figures[i];
    if (f == null || f.point || f.kind == GeoKind.region || f.kind == GeoKind.graph) continue;
    final path = Path();
    if (f.line) {
      final unit = f.v / f.v.distance;
      final mid = dot(bounds.center-f.p,unit);
      final extent = bounds.size.longestSide + 8;
      final lo = max(f.lo * f.v.distance, mid-extent);
      final hi = min(f.hi * f.v.distance, mid+extent);
      if (lo > hi) continue;
      final a = f.p + unit * lo, b = f.p + unit * hi;
      path.moveTo(a.dx,a.dy);
      path.lineTo(b.dx,b.dy);
    } else if (f.kind == GeoKind.circle) {
      path.addOval(Rect.fromCircle(center:f.p,radius:f.v.distance));
    } else if (f.kind == GeoKind.ellipse) {
      path.addPolygon(f.outline,true);
    } else if (f.arc) {
      final rect = Rect.fromCircle(center:f.p,radius:f.v.distance);
      if (f.kind == GeoKind.angle) {
        // A light wedge makes the measured angle readable where its legs are faint.
        canvas.drawPath(
          Path()..moveTo(f.p.dx,f.p.dy)..arcTo(rect,f.v.direction,f.sweep,false)..close(),
          Paint()..color = Color(nodes[i].style.color).withValues(alpha: 0.14));
      }
      path.addArc(rect,f.v.direction,f.sweep);
      if (isRightAngle(f)) {
        // The right-angle mark: a dot inside the quarter circle.
        canvas.drawCircle(
          f.p + Offset.fromDirection(f.v.direction + f.sweep / 2, f.v.distance * 0.5),
          2.2, Paint()..color = Color(nodes[i].style.color));
      }
    } else {
      path.addPolygon(f.polygonVertices(nodes[i].sides).toList(),true);
    }
    pen.color = Color(nodes[i].style.color);
    paintConstructionPath(canvas,path,pen,nodes[i].style.pattern);
    if (nodes[i].kind == GeoKind.vector) {
      final tip = f.p + f.v, back = f.v / f.v.distance * -11.0;
      final wing = Offset(-back.dy, back.dx) * 0.42;
      canvas.drawPath(
        Path()..moveTo(tip.dx,tip.dy)..lineTo((tip+back+wing).dx,(tip+back+wing).dy)
          ..lineTo((tip+back-wing).dx,(tip+back-wing).dy)..close(),
        Paint()..color = pen.color);
    }
  }
  pen.style = PaintingStyle.fill;
  final labels = List<TextPainter?>.filled(nodes.length, null);
  final rim = Paint()..color = kPaperColorLight;
  for (var i=0; i<figures.length; i++) {
    final f = figures[i];
    if (f == null) continue;
    pen.color = Color(nodes[i].style.color);
    if (f.point) {
      // A thin paper-coloured rim keeps a point readable where several lines meet in it.
      canvas.drawCircle(f.p, 5.5, rim);
      canvas.drawCircle(f.p, 4, pen);
    }
    final text = geometryLabelText(nodes[i], f);
    if (text.isEmpty) continue;
    labels[i] = TextPainter(text: TextSpan(text: text,
      style: TextStyle(color: inkOn(canvas, pen.color), fontSize: 16, fontStyle: f.point ? null : FontStyle.italic)),
      textDirection: ui.TextDirection.ltr)..layout();
  }
  // Names sit where the construction leaves the most room; recomputed with the geometry.
  final spots = layoutGeometryLabels(nodes, figures, [for (final l in labels) l?.size]);
  for (var i=0; i<labels.length; i++) {
    final label = labels[i];
    if (label == null) continue;
    label.paint(canvas, spots[i]!);
    label.dispose();
  }
}

/// Shared by the canvas, live preview, and export.
void paintConstructionPath(Canvas canvas, Path path, Paint paint, GeoPattern pattern) {
  if (pattern == GeoPattern.solid) {
    canvas.drawPath(path, paint);
    return;
  }
  final marks = Path();
  for (final metric in path.computeMetrics()) {
    final spacing = max(pattern == GeoPattern.dotted ? 6.0 : 14.0, metric.length / 4096);
    for (var d=0.0; d<metric.length; d+=spacing) {
      if (pattern == GeoPattern.dotted) {
        final tangent = metric.getTangentForOffset(d);
        if (tangent != null) marks.addOval(Rect.fromCircle(center:tangent.position,radius:paint.strokeWidth/2));
      } else {
        marks.addPath(metric.extractPath(d,min(d+spacing*0.6,metric.length)),Offset.zero);
      }
    }
  }
  if (pattern == GeoPattern.dotted) paint.style = PaintingStyle.fill;
  canvas.drawPath(marks,paint);
  paint.style = PaintingStyle.stroke;
}
