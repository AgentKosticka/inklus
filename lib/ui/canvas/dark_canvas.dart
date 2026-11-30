// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/painting.dart' show InlineSpan, TextSpan;

import '../theme/dark_page.dart';

/// A canvas that draws a page the way a dark page shows it: every colour that is painted goes
/// down already turned ([darkPageShows]), pictures go down as they are.
///
/// This is how the editor shows a dark page. It used to paint the page light and run a filter over
/// the whole layer; that filter is a full-screen pass of its own each time the layer changes, and
/// on a 90 Hz tablet it alone took longer than a frame, so scrolling, zooming and dragging a
/// figure all stuttered on a dark page and nowhere else. Painting the right colours to begin
/// with costs nothing extra: a dark page is drawn exactly as fast as a light one.
///
/// Stored colours, exports and shared files are untouched: only what reaches the screen changes.
class DarkCanvas implements Canvas {
  DarkCanvas(this._c);

  final Canvas _c;

  /// [paint] with its colour as the dark page shows it. A paint that carries a shader has no
  /// single colour to turn and is used as it is.
  static Paint _turned(Paint paint) {
    if (paint.shader != null) return paint;
    return Paint.from(paint)..color = darkPageShows(paint.color);
  }

  @override
  void save() => _c.save();
  @override
  void saveLayer(Rect? bounds, Paint paint) => _c.saveLayer(bounds, paint);
  @override
  void restore() => _c.restore();
  @override
  void restoreToCount(int count) => _c.restoreToCount(count);
  @override
  int getSaveCount() => _c.getSaveCount();
  @override
  void translate(double dx, double dy) => _c.translate(dx, dy);
  @override
  void scale(double sx, [double? sy]) => _c.scale(sx, sy);
  @override
  void rotate(double radians) => _c.rotate(radians);
  @override
  void skew(double sx, double sy) => _c.skew(sx, sy);
  @override
  void transform(Float64List matrix4) => _c.transform(matrix4);
  @override
  Float64List getTransform() => _c.getTransform();
  @override
  void clipRect(Rect rect, {ClipOp clipOp = ClipOp.intersect, bool doAntiAlias = true}) =>
      _c.clipRect(rect, clipOp: clipOp, doAntiAlias: doAntiAlias);
  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) =>
      _c.clipRRect(rrect, doAntiAlias: doAntiAlias);
  @override
  void clipRSuperellipse(RSuperellipse rsuperellipse, {bool doAntiAlias = true}) =>
      _c.clipRSuperellipse(rsuperellipse, doAntiAlias: doAntiAlias);
  @override
  void clipPath(Path path, {bool doAntiAlias = true}) =>
      _c.clipPath(path, doAntiAlias: doAntiAlias);
  @override
  Rect getLocalClipBounds() => _c.getLocalClipBounds();
  @override
  Rect getDestinationClipBounds() => _c.getDestinationClipBounds();

  @override
  void drawColor(Color color, BlendMode blendMode) =>
      _c.drawColor(darkPageShows(color), blendMode);
  @override
  void drawLine(Offset p1, Offset p2, Paint paint) => _c.drawLine(p1, p2, _turned(paint));
  @override
  void drawPaint(Paint paint) => _c.drawPaint(_turned(paint));
  @override
  void drawRect(Rect rect, Paint paint) => _c.drawRect(rect, _turned(paint));
  @override
  void drawRRect(RRect rrect, Paint paint) => _c.drawRRect(rrect, _turned(paint));
  @override
  void drawDRRect(RRect outer, RRect inner, Paint paint) =>
      _c.drawDRRect(outer, inner, _turned(paint));
  @override
  void drawRSuperellipse(RSuperellipse rsuperellipse, Paint paint) =>
      _c.drawRSuperellipse(rsuperellipse, _turned(paint));
  @override
  void drawOval(Rect rect, Paint paint) => _c.drawOval(rect, _turned(paint));
  @override
  void drawCircle(Offset c, double radius, Paint paint) =>
      _c.drawCircle(c, radius, _turned(paint));
  @override
  void drawArc(Rect rect, double startAngle, double sweepAngle, bool useCenter, Paint paint) =>
      _c.drawArc(rect, startAngle, sweepAngle, useCenter, _turned(paint));
  @override
  void drawPath(Path path, Paint paint) => _c.drawPath(path, _turned(paint));
  @override
  void drawPoints(PointMode pointMode, List<Offset> points, Paint paint) =>
      _c.drawPoints(pointMode, points, _turned(paint));
  @override
  void drawRawPoints(PointMode pointMode, Float32List points, Paint paint) =>
      _c.drawRawPoints(pointMode, points, _turned(paint));
  @override
  void drawShadow(Path path, Color color, double elevation, bool transparentOccluder) =>
      _c.drawShadow(path, darkPageShows(color), elevation, transparentOccluder);

  // Pictures, and what was recorded or laid out elsewhere, go down as they are. Whoever records a
  // picture or lays out text for a dark page gives it turned colours (see [inkOn] and [spanOn]).
  @override
  void drawImage(Image image, Offset offset, Paint paint) => _c.drawImage(image, offset, paint);
  @override
  void drawImageRect(Image image, Rect src, Rect dst, Paint paint) =>
      _c.drawImageRect(image, src, dst, paint);
  @override
  void drawImageNine(Image image, Rect center, Rect dst, Paint paint) =>
      _c.drawImageNine(image, center, dst, paint);
  @override
  void drawPicture(Picture picture) => _c.drawPicture(picture);
  @override
  void drawParagraph(Paragraph paragraph, Offset offset) => _c.drawParagraph(paragraph, offset);
  @override
  void drawVertices(Vertices vertices, BlendMode blendMode, Paint paint) =>
      _c.drawVertices(vertices, blendMode, paint);
  @override
  void drawAtlas(
    Image atlas,
    List<RSTransform> transforms,
    List<Rect> rects,
    List<Color>? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) => _c.drawAtlas(atlas, transforms, rects, colors, blendMode, cullRect, paint);
  @override
  void drawRawAtlas(
    Image atlas,
    Float32List rstTransforms,
    Float32List rects,
    Int32List? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) => _c.drawRawAtlas(atlas, rstTransforms, rects, colors, blendMode, cullRect, paint);
}

/// [color] as it has to be handed to something that [canvas] cannot turn itself: the style of a
/// text, the paint of a recorded picture.
Color inkOn(Canvas canvas, Color color) => canvas is DarkCanvas ? darkPageShows(color) : color;

/// [span] with every colour in it (text, highlight, underline) as [canvas] shows colours.
InlineSpan spanOn(Canvas canvas, InlineSpan span) {
  if (canvas is! DarkCanvas || span is! TextSpan) return span;
  final style = span.style;
  return TextSpan(
    text: span.text,
    style: style?.copyWith(
      color: style.color == null ? null : darkPageShows(style.color!),
      backgroundColor:
          style.backgroundColor == null ? null : darkPageShows(style.backgroundColor!),
      decorationColor:
          style.decorationColor == null ? null : darkPageShows(style.decorationColor!),
    ),
    children: [for (final child in span.children ?? const <InlineSpan>[]) spanOn(canvas, child)],
    recognizer: span.recognizer,
    semanticsLabel: span.semanticsLabel,
  );
}
