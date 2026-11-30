// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:printing/printing.dart';

import 'file_utils.dart';
import 'app_paths.dart';

/// PDF Import Service.
///
/// It renderates pages from a PDF file as PNG images to use as a background template in the editor.
/// `printing` that delegate the renderization to the native platform (Android /iOS).
///
/// On a Rast Desk with PDFium (included in the pdFim `printing`).
class PdfImportService {
  const PdfImportService._();

  /// If the platform supports rendering of PDF.
  static bool get isSupported => !kIsWeb;

  /// It renderates the first page of a PDF as a PNG image.
  ///
  /// Returns the PNG bytes from the rendered image, or null if it fails. [maxWidth] controls the
  /// maximum resolution of rendering (pixels).
  static Future<Uint8List?> renderFirstPage(
    String pdfPath, {
    int maxWidth = 1200,
  }) async {
    if (!isSupported) return null;
    try {
      final file = File(pdfPath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();

      final images = await Printing.raster(
        bytes,
        pages: [0], // Render only the first page.
        dpi: 150, // Render resolution.
      ).toList();

      if (images.isEmpty) return null;

      final image = images.first;
      final pngBytes = await image.toPng();
      return Uint8List.fromList(pngBytes);
    } catch (e) {
      debugPrint('PdfImportService.renderFirstPage: $e');
      return null;
    }
  }

  /// It renounces all pages of a PDF as PNG images.
  ///
  /// Returns a list of PNG bytes (one per page), or an empty list if you miss.
  static Future<List<Uint8List>> renderAllPages(
    String pdfPath, {
    int maxWidth = 1200,
  }) async {
    if (!isSupported) return [];
    try {
      final file = File(pdfPath);
      if (!await file.exists()) return [];
      final bytes = await file.readAsBytes();

      final images = await Printing.raster(
        bytes,
        dpi: 150,
      ).toList();

      final results = <Uint8List>[];
      for (final image in images) {
        final pngBytes = await image.toPng();
        results.add(Uint8List.fromList(pngBytes));
      }
      return results;
    } catch (e) {
      debugPrint('PdfImportService.renderAllPages: $e');
      return [];
    }
  }

  /// It matters ** all ** pages of a PDF to write them down: it gives up every page and keeps
  /// them at `inklus/pdf_imports/` One at a time (without have all PDF been rastered into memory).
  ///
  /// [onPage] report progress (processed pages).
  static Stream<PdfPageImage> importPages(
    String pdfPath, {
    double dpi = 150,
    void Function(int done)? onPage,
  }) async* {
    if (!isSupported) return;
    final bytes = await File(pdfPath).readAsBytes();
    final out = await AppPaths.pdfImports();
    await out.create(recursive: true);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    var i = 0;
    await for (final raster in Printing.raster(bytes, dpi: dpi)) {
      final png = await raster.toPng();
      final file = File('${out.path}/pdf_${stamp}_p${i + 1}.png');
      await writeAtomic(file, png);
      i++;
      onPage?.call(i);
      yield PdfPageImage(file.path, raster.width, raster.height);
    }
  }

  /// Save a rendered PNG image of PDF to the app folder and return local path.
  static Future<String?> saveRenderedPage(
    Uint8List pngBytes, {
    String? name,
  }) async {
    try {
      final imagesDir = await AppPaths.pdfImports();
      await imagesDir.create(recursive: true);
      final fileName = name ?? 'pdf_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File('${imagesDir.path}/$fileName');
      await file.writeAsBytes(pngBytes);
      return file.path;
    } catch (e) {
      debugPrint('PdfImportService.saveRenderedPage: $e');
      return null;
    }
  }
}

/// A PDF page already rastered and saved onto disk.
class PdfPageImage {
  const PdfPageImage(this.path, this.widthPx, this.heightPx);
  final String path;
  final int widthPx;
  final int heightPx;
}
