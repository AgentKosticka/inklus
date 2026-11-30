// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart' hide Page;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../logic/stroke_engine.dart';
import '../models/note.dart';
import '../models/page.dart';
import '../models/stroke.dart';
import '../ui/canvas/world_painter.dart';
import 'image_service.dart' show ExportImageResolver;
import 'pptx_builder.dart';

/// User-configurable export options.
class ExportOptions {
  /// Maximum dimensions of the longer side of the image (px).
  final int maxDimension;

  /// Reg from region to export (at world coordinates). null = complete content of the page.
  final Rect? region;

  /// If true, do not draw the template (background) and only images and strokes.
  final bool transparentBackground;

  /// If true, just draw the strokes (with no template or images).
  final bool strokesOnly;

  /// For previews shown through the dark page filter (thumbnails, flashcards): pictures are
  /// rendered so that the filter gives them their own colours. Never set for a real export.
  final bool darkPage;

  const ExportOptions({
    this.maxDimension = 2048,
    this.region,
    this.transparentBackground = false,
    this.strokesOnly = false,
    this.darkPage = false,
  });

  /// The default option (1: 1, complete, all visible).
  static const defaults = ExportOptions();

  /// For library miniatures.
  static const thumbnail = ExportOptions(maxDimension: 480);

  ExportOptions copyWith({
    int? maxDimension,
    Rect? region,
    bool? transparentBackground,
    bool? strokesOnly,
    bool? darkPage,
  }) =>
      ExportOptions(
        maxDimension: maxDimension ?? this.maxDimension,
        region: region ?? this.region,
        transparentBackground:
            transparentBackground ?? this.transparentBackground,
        strokesOnly: strokesOnly ?? this.strokesOnly,
        darkPage: darkPage ?? this.darkPage,
      );
}

/// Exportation of the page to PNG or PDF image.
///
/// Renews out of screen with a [ui.PictureRecorder] Reusing the same painter from the canvas, so
/// the result is independent from the actual zoom / bread from the view.
class ExportService {
  const ExportService._();

  /// Surrender the full page and return the PNG bytes.
  ///
  /// [options] allows to configure DPI, region, clear background and only strokes.
  /// [ExportOptions.defaults].
  static Future<Uint8List> renderPagePng(
    Page page, {
    required Size sheetSize,
    required Map<String, ui.Image> imageCache,
    ExportOptions options = ExportOptions.defaults,
  }) async {
    final finite = page.template.isFinite;
    final bounds = options.region ??
        (finite
            ? Rect.fromCenter(
                center: Offset.zero,
                width: sheetSize.width,
                height: sheetSize.height,
              ).inflate(24)
            : contentBounds(page));

    var w = bounds.width.ceil().clamp(64, 8192);
    var h = bounds.height.ceil().clamp(64, 8192);
    final longest = w > h ? w : h;
    final factor =
        longest > options.maxDimension ? options.maxDimension / longest : 1.0;
    if (factor < 1.0) {
      w = (w * factor).ceil().clamp(64, options.maxDimension);
      h = (h * factor).ceil().clamp(64, options.maxDimension);
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    if (factor < 1.0) canvas.scale(factor);
    // The content is at world coordinates (the sheet's focused on the source, so [bounds] starts at
    // negative): to get his corner to (0.0) of the image. Without this only the positive quadrant
    // was exported.
    canvas.translate(-bounds.left, -bounds.top);
    paintWorld(
      canvas,
      visibleWorldRect: bounds,
      page: page,
      sheetSize: sheetSize,
      imageCache: imageCache,
      omitTemplate: options.transparentBackground || options.strokesOnly,
      omitImages: options.strokesOnly,
      viewScale: factor,
      darkPage: options.darkPage,
    );
    final picture = recorder.endRecording();

    final image = await picture.toImage(w, h);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  /// It generates a PDF with the page (one page per sheet).
  static Future<Uint8List> renderPagePdf(
    Page page, {
    required Size sheetSize,
    required Map<String, ui.Image> imageCache,
    ExportOptions options = ExportOptions.defaults,
  }) async {
    final png = await renderPagePng(
      page,
      sheetSize: sheetSize,
      imageCache: imageCache,
      options: options,
    );

    final finite = page.template.isFinite;
    final aspect = finite
        ? sheetSize.width / sheetSize.height
        : (contentBounds(page).width / contentBounds(page).height)
            .clamp(0.5, 2.0);

    final format = PdfPageFormat(
      PdfPageFormat.a4.width,
      PdfPageFormat.a4.width / aspect,
    );

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: format,
        build: (ctx) => pw.Center(
          child: pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain),
        ),
      ),
    );
    return doc.save();
  }

  /// It generates a PDF with ** all pages ** of the notebook (one PDF sheet per note page). Each
  /// page is renounced with its own template / size.
  ///
  /// with [imagesFor] The images are solved page by page (only those from that page in memory, at
  /// export resolution).
  static Future<Uint8List> renderNotebookPdf(
    Note note, {
    required Map<String, ui.Image> imageCache,
    ExportImageResolver? imagesFor,
    ExportOptions options = ExportOptions.defaults,
  }) async {
    final doc = pw.Document();
    for (final page in note.pages) {
      final sheetSize = page.template.sheetSize;
      final png = await renderPagePng(
        page,
        sheetSize: sheetSize,
        imageCache: imagesFor == null ? imageCache : await imagesFor(page),
        options: options,
      );

      final finite = page.template.isFinite;
      final aspect = finite
          ? sheetSize.width / sheetSize.height
          : (contentBounds(page).width / contentBounds(page).height)
              .clamp(0.5, 2.0);

      final format = PdfPageFormat(
        PdfPageFormat.a4.width,
        PdfPageFormat.a4.width / aspect,
      );
      doc.addPage(
        pw.Page(
          pageFormat: format,
          build: (ctx) => pw.Center(
            child: pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain),
          ),
        ),
      );
    }
    return doc.save();
  }

  // -------------------------------------------------------------------------
  // SVG
  // -------------------------------------------------------------------------

  /// Generates an SVG file with the strokes of the page.
  ///
  /// Each step becomes a `<path>` SVG using the `StrokeEngine.outlineFor`The result SVG is a valid
  /// document that can be opened at Inkscape, Illustraor or any SVG Visor.
  ///
  /// [strokesOnly] if true, only includes strokes (without a template).
  static String renderPageSvg(
    Page page, {
    bool strokesOnly = false,
  }) {
    // Calculate bounds of contents.
    final bounds = contentBounds(page, padding: 20);

    final buffer = StringBuffer();
    buffer.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    buffer.writeln(
      '<svg xmlns="http://www.w3.org/2000/svg" '
      'viewBox="${bounds.left} ${bounds.top} ${bounds.width} ${bounds.height}" '
      'width="${bounds.width.ceil()}" height="${bounds.height.ceil()}">',
    );

    // Fondo (opcional).
    if (!strokesOnly) {
      buffer.writeln(
        '  <rect x="${bounds.left}" y="${bounds.top}" '
        'width="${bounds.width}" height="${bounds.height}" '
        'fill="#FEFDF9" />',
      );
    }

    // Reg them.
    for (final stroke in page.strokes) {
      final outline = StrokeEngine.outlineFor(stroke);
      if (outline.length < 3) continue;

      final color = StrokeEngine.paintColor(stroke);
      final hexColor = _colorToHex(color);
      final opacity = stroke.tool == ToolType.highlighter ? 0.38 : 1.0;

      // Building the SVG path of the polygon.
      final pathData = StringBuffer('M');
      for (var i = 0; i < outline.length; i++) {
        final p = outline[i];
        if (i > 0) pathData.write(' L');
        pathData.write(' ${p.dx.toStringAsFixed(2)} ${p.dy.toStringAsFixed(2)}');
      }
      pathData.write(' Z');

      buffer.writeln(
        '  <path d="$pathData" fill="$hexColor" '
        'opacity="${opacity.toStringAsFixed(2)}" />',
      );
    }

    buffer.writeln('</svg>');
    return buffer.toString();
  }

  /// Convert a Color to string hex (# RRGGBB).
  static String _colorToHex(Color c) {
    final r = (c.r * 255).round().clamp(0, 255);
    final g = (c.g * 255).round().clamp(0, 255);
    final b = (c.b * 255).round().clamp(0, 255);
    return '#'
        '${r.toRadixString(16).padLeft(2, '0')}'
        '${g.toRadixString(16).padLeft(2, '0')}'
        '${b.toRadixString(16).padLeft(2, '0')}';
  }

  // -------------------------------------------------------------------------
  // PowerPoint (.pptx)
  // -------------------------------------------------------------------------

  /// Exports the complete notebook as an .pptxfile.
  ///
  /// Each page is renounced as a PNG image and inserted as a slide. The result is a valid PPTX file
  /// that can be opened at PowerPoint, Google Sliides or Keynote.
  static Future<Uint8List> renderNotebookPptx(
    Note note, {
    required Map<String, ui.Image> imageCache,
    ExportImageResolver? imagesFor,
    ExportOptions options = ExportOptions.defaults,
  }) async {
    // Regive every page as PNG.
    final slideImages = <Uint8List>[];
    for (final page in note.pages) {
      final png = await renderPagePng(
        page,
        sheetSize: page.template.sheetSize,
        imageCache: imagesFor == null ? imageCache : await imagesFor(page),
        options: options,
      );
      slideImages.add(png);
    }

    // Delegation to the external builder (pptx_builder.dart).
    return buildPptx(slideImages, note.title);
  }
}
