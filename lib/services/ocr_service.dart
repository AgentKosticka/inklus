// SPDX-License-Identifier: GPL-3.0-or-later
import '../logic/ink_memory.dart';
import '../logic/math_ink.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart'
    as ink;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';

import '../constants.dart';
import '../models/page.dart';
import '../models/stroke.dart';
import 'export_service.dart';
import 'image_service.dart';
import 'math_model.dart';
import 'model_downloads.dart';

/// The result of a text recognition of a page.
class OcrResult {
  /// Full text recognised (all lines focused with leaping).
  final String text;

  /// Recognized text blocks, each with its text and bounding box at px (non-world) image
  /// coordinates.
  final List<OcrBlock> blocks;

  const OcrResult({required this.text, required this.blocks});

  bool get isEmpty => text.isEmpty;
}

/// A recognised text block with its approximate position.
class OcrBlock {
  final String text;
  final double x; // izquierda (px)
  final double y; // arriba (px)
  final double width;
  final double height;

  const OcrBlock({
    required this.text,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });
}

/// OCR service on-device (Android only)iOS).
///
/// ** Main strategy **: uses `google_mlkit_digital_ink_recognition` That works directly with
/// vector strokes (world coordinates) without renderizing to bitmap. That gives better precision
/// and allows to recognize text by individual strokes.
///
/// ** Fallback **: if no strokes are available or ink recognition fails, use
/// `google_mlkit_text_recognition` about a rendered bitmap.
class OcrService {
  const OcrService._();

  /// The BCP-47 language for ink recognition. 'es' = Spanish and can be extended to other
  /// languages.
  static const String _inkLanguageCode = 'es';

  /// Plataformas soportadas (Android/iOS).
  static bool get isSupported =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  // ------------------------------------------------------------------------------------- Ink model
  // (download and cache)
  // ---------------------------------------------------------------------------------------------------
  // ---

  static bool _modelDownloaded = false;

  /// Check and download the ink recognition model if necessary.
  ///
  /// Call before `recognizeStrokes()` To ensure that the model is available. It's quiet: if the
  /// download fails, Fasse will be returned so that the caller can use the Bitmap fallback.
  static Future<bool> ensureInkModel({bool force = false}) async {
    if (!isSupported) return false;
    if (_modelDownloaded) return true;
    try {
      final manager = ink.DigitalInkRecognizerModelManager();
      final model = _inkLanguageCode;
      final downloaded = await manager.isModelDownloaded(model);
      if (!downloaded) {
        // What the user declined is not fetched behind their back: only when asked for.
        if (!force && ModelDownloads.instance.declined(RecognitionModel.handwriting)) return false;
        final ok = await manager.downloadModel(model);
        _modelDownloaded = ok;
        return ok;
      }
      _modelDownloaded = true;
      return true;
    } catch (e) {
      debugPrint('OcrService.ensureInkModel: $e');
      return false;
    }
  }

  /// Whether the handwriting model is on the device, without fetching it.
  static Future<bool> inkModelPresent() async {
    if (!isSupported) return false;
    try {
      return _modelDownloaded =
          await ink.DigitalInkRecognizerModelManager().isModelDownloaded(_inkLanguageCode);
    } catch (e) {
      return false;
    }
  }

  /// Removes the handwriting model from the device.
  static Future<void> deleteInkModel() async {
    if (!isSupported) return;
    _modelDownloaded = false;
    try {
      await ink.DigitalInkRecognizerModelManager().deleteModel(_inkLanguageCode);
    } catch (e) {
      debugPrint('OcrService.deleteInkModel: $e');
    }
  }

  // ------------------------------------------------------------------------------------- Main
  // method: vector ink recognition (preferred)
  // -------------------------------------------------------------------------------------------------------------------
  // ---

  /// It recognizes text from vector strokes directly.
  ///
  /// [strokes] are the strokes of the page to world coordinates. Convert every stroke to the format
  /// `Ink` ML Kit, you're expecting `StrokePoint(x, y, t)` The timprints are synthesized from the
  /// order of the points.
  ///
  /// Returns the recognized text with its locations.
  static Future<OcrResult> recognizeStrokes(
    List<Stroke> strokes, {
    required ui.Size sheetSize,
  }) async {
    if (!isSupported) {
      throw UnsupportedError('OCR is only available on Android and iOS.');
    }
    if (strokes.isEmpty) return const OcrResult(text: '', blocks: []);

    // Ensure that the ink model is downloaded.
    final modelReady = await ensureInkModel();
    if (!modelReady) {
      // Fallback: give up bitmap and use text recognition.
      return _recognizeFallback(strokes, sheetSize: sheetSize);
    }

    // Convert our Stroke to ML Kit Ink format.
    final inkStrokes = _convertToInkStrokes(strokes);
    final inkData = ink.Ink()..strokes = inkStrokes;

    // Retirement context: uses the leaf's size as a writing area to improve accuracy.
    final context = ink.DigitalInkRecognitionContext(
      writingArea: ink.WritingArea(
        width: sheetSize.width,
        height: sheetSize.height,
      ),
    );

    final recognizer = ink.DigitalInkRecognizer(
      languageCode: _inkLanguageCode,
    );

    try {
      final candidates = await recognizer.recognize(
        inkData,
        context: context,
      );

      if (candidates.isEmpty) {
        return const OcrResult(text: '', blocks: []);
      }

      // The best candidate (highest score).
      final best = candidates.first;
      final text = best.text;

      if (text.isEmpty) {
        return const OcrResult(text: '', blocks: []);
      }

      // For vector ink, we have no bounding boxes precise by text block (ML Kit only returns full
      // text). We estimate the position using the points of the strokes.
      final bounds = _estimateTextBounds(strokes);

      final blocks = [
        OcrBlock(
          text: text,
          x: bounds.left,
          y: bounds.top,
          width: bounds.width,
          height: bounds.height,
        ),
      ];

      return OcrResult(text: text, blocks: blocks);
    } finally {
      unawaited(recognizer.close());
    }
  }

  /// Reads a short piece of handwriting (a point name, a number) and returns the recogniser's
  /// candidates, best first. Empty when recognition is unavailable or fails.
  static Future<List<String>> recognizeInkCandidates(List<Stroke> strokes) async {
    if (!isSupported || strokes.isEmpty) return const [];
    if (!await ensureInkModel()) return const [];
    final recognizer = ink.DigitalInkRecognizer(languageCode: _inkLanguageCode);
    try {
      final candidates = await recognizer.recognize(
        ink.Ink()..strokes = _convertToInkStrokes(strokes),
      );
      return [for (final c in candidates) c.text];
    } catch (e) {
      debugPrint('OcrService.recognizeInkCandidates: $e');
      return const [];
    } finally {
      unawaited(recognizer.close());
    }
  }

  /// Reads a handwritten formula, laid out as it is written on paper (fractions, powers, roots,
  /// indices), and returns readings the function parser can take, best first. See [readMathInk].
  ///
  /// Two readers work together. The formula model, if it was downloaded, reads the whole
  /// formula from its picture. The layout reader takes the strokes apart and reads the pieces
  /// with the handwriting recogniser and the user's own samples. Either works without the other.
  static Future<MathReading> recognizeMath(List<Stroke> strokes) async {
    final layout = await readMath(strokes, recognizeInkCandidates, memory: await InkMemory.load());
    final model = await MathModel.read(strokes);
    return layout.preferring(model?.text, clean: model?.clean ?? false);
  }

  /// Reads handwriting that is several formulas one under the other (a derivation, a system of
  /// equations), line by line. See [readMathLines].
  static Future<List<MathReading>> recognizeMathLines(List<Stroke> strokes) async => [
    for (final line in mathLines(strokes)) await recognizeMath(line),
  ];

  /// It recognizes text from ALL the page using vector ink.
  ///
  /// Convenience method that takes a [Page] complete and clear all his strokes.
  static Future<OcrResult> recognizePageInk(
    Page page, {
    required ui.Size sheetSize,
  }) async {
    // Replate visible strokes (non-draft, non-special tools).
    final inkStrokes = page.strokes
        .where((s) =>
            s.tool != ToolType.eraser &&
            s.tool != ToolType.select &&
            s.tool != ToolType.lasso &&
            s.tool != ToolType.bucket &&
            s.tool != ToolType.text)
        .toList();

    return recognizeStrokes(inkStrokes, sheetSize: sheetSize);
  }

  // ------------------------------------------------------------------------------------- Legacy
  // method: recognition by bitmap (fallback)
  // -----------------------------------------------------------------------------------------------------------------------------------
  // ---

  /// It recognizes text from a rendered page as a fallback.
  ///
  /// It's used when: 1. The ink model isn't available. 2. It's necessary to have text recognition
  /// (unwritten). 3. Images have been found on the text-containing page.
  static Future<OcrResult> recognizeText(
    Page page, {
    required ui.Size sheetSize,
    required Map<String, ui.Image> imageCache,
    ImageService? imageService,
  }) async {
    if (!isSupported) {
      throw UnsupportedError('OCR is only available on Android and iOS.');
    }

    // 1) To give back to temporary PNG.
    final pngBytes = await ExportService.renderPagePng(
      page,
      sheetSize: sheetSize,
      imageCache: imageCache,
      options: const ExportOptions(maxDimension: kOcrResolution),
    );

    // 2) Save in temporary file.
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/inklus_ocr_temp.png');
    await file.writeAsBytes(pngBytes);

    // 3) Ejecutar ML Kit text recognition (bitmap).
    final inputImage = InputImage.fromFilePath(file.path);
    final textRecognizer = TextRecognizer(
      script: TextRecognitionScript.latin,
    );

    try {
      final recognized = await textRecognizer.processImage(inputImage);

      // 4) Convertir bloques a nuestro modelo.
      final blocks = <OcrBlock>[];
      for (final block in recognized.blocks) {
        blocks.add(OcrBlock(
          text: block.text,
          x: block.boundingBox.left.toDouble(),
          y: block.boundingBox.top.toDouble(),
          width: block.boundingBox.width.toDouble(),
          height: block.boundingBox.height.toDouble(),
        ));
      }

      return OcrResult(
        text: recognized.text,
        blocks: blocks,
      );
    } finally {
      await textRecognizer.close();
      // Clean up temporary file.
      try {
        await file.delete();
      } catch (_) {}
    }
  }

  // ------------------------------------------------------------------------------------- Unified
  // method: Intelligently select best
  // --------------------------------------------------------------------------------------------------------------------best
  // strategy

  /// Recognize text from a page using best available strategy.
  ///
  /// First try vector ink recognition (more precise for handwriting). If there are no strokes or
  /// malfunctions, fall into the bitmap.
  static Future<OcrResult> recognizeSmart(
    Page page, {
    required ui.Size sheetSize,
    required Map<String, ui.Image> imageCache,
    ImageService? imageService,
  }) async {
    // Filtering write strokes (with no special tools and tools).
    final inkStrokes = page.strokes
        .where((s) =>
            s.tool != ToolType.eraser &&
            s.tool != ToolType.select &&
            s.tool != ToolType.lasso &&
            s.tool != ToolType.bucket &&
            s.tool != ToolType.text)
        .toList();

    // If there's a vector strap, try ink recognition.
    if (inkStrokes.isNotEmpty) {
      try {
        final inkResult = await recognizeStrokes(
          inkStrokes,
          sheetSize: sheetSize,
        );
        // If the ink returned text, use it.
        if (!inkResult.isEmpty) return inkResult;
      } catch (e) {
        debugPrint('OcrService.recognizeSmart (ink): $e');
        // Continue with fallback.
      }
    }

    // Fallback: bitmap (capture also printed text and images).
    return recognizeText(
      page,
      sheetSize: sheetSize,
      imageCache: imageCache,
      imageService: imageService,
    );
  }

  // ------------------------------------------------------------------------------------- Converter
  // Files
  // ---------------------------------------------------------------------------------------------------
  // ---

  /// Become our [Stroke] to format `ink.Stroke` from ML Kit.
  ///
  /// Returns growing timprints (1 ms per point) as our model does not save time. The order of
  /// points preserves the time sequence of the original figure.
  static List<ink.Stroke> _convertToInkStrokes(List<Stroke> strokes) {
    final result = <ink.Stroke>[];
    var baseTime = 0; // timestamp base creciente entre trazos.

    for (final stroke in strokes) {
      final inkPoints = <ink.StrokePoint>[];
      for (var i = 0; i < stroke.points.length; i++) {
        final p = stroke.points[i];
        // synthetic tiestamp: 1 ms per point with 50 ms between strokes.
        final t = baseTime + i;
        inkPoints.add(ink.StrokePoint(
          x: p.x,
          y: p.y,
          t: t,
        ));
      }
      if (inkPoints.isNotEmpty) {
        final inkStroke = ink.Stroke()..points = inkPoints;
        result.add(inkStroke);
      }
      // Next step starts with a 50-mg gap.
      baseTime += stroke.points.length + 50;
    }

    return result;
  }

  /// He thought about the boundaries of the text, and his points were his.
  ///
  /// Returns a [Rect] with a range of points for the thickness of the strap.
  static ui.Rect _estimateTextBounds(List<Stroke> strokes) {
    if (strokes.isEmpty) return ui.Rect.zero;

    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;

    var maxSize = 0.0;

    for (final stroke in strokes) {
      for (final p in stroke.points) {
        if (p.x < left) left = p.x;
        if (p.y < top) top = p.y;
        if (p.x > right) right = p.x;
        if (p.y > bottom) bottom = p.y;
      }
      if (stroke.size > maxSize) maxSize = stroke.size;
    }

    // Include the thickness of the wider figure.
    final margin = maxSize;
    return ui.Rect.fromLTRB(
      left - margin,
      top - margin,
      right + margin,
      bottom + margin,
    );
  }

  /// Fallback: only give up the strokes given to a temporary PNG and run text recognition by
  /// bitmap.
  static Future<OcrResult> _recognizeFallback(
    List<Stroke> strokes, {
    required ui.Size sheetSize,
  }) async {
    if (strokes.isEmpty) return const OcrResult(text: '', blocks: []);

    // To create a temporary page with these strokes only.
    final tempPage = Page.blank(name: 'ocr_temp');
    tempPage.strokes.addAll(strokes);

    return recognizeText(
      tempPage,
      sheetSize: sheetSize,
      imageCache: {},
    );
  }
}
