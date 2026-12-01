// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import '../logic/latex_math.dart';
import '../logic/math_ink.dart';
import '../models/stroke.dart';
import 'model_downloads.dart';

/// Reads a handwritten formula with the downloaded formula model: the strokes are drawn as a
/// picture, the model writes the picture out as LaTeX, and that is turned into what the function
/// parser reads.
///
/// The model sees the whole formula at once, which is what makes it good at layout: fractions in
/// fractions, limits, roots. It runs on the device; nothing is sent anywhere.
abstract final class MathModel {
  static const _side = 384, _longest = 160;
  static const _start = 1, _end = 2;

  static OrtSession? _encoder, _decoder;
  static Map<int, String>? _vocabulary;
  static Future<void> _busy = Future.value();

  /// Whether the model is on the device and may be used.
  static Future<bool> get ready async {
    final downloads = ModelDownloads.instance;
    await downloads.load();
    return downloads.status(RecognitionModel.math) == ModelStatus.ready;
  }

  static Future<bool> _open() async {
    if (_encoder != null && _decoder != null && _vocabulary != null) return true;
    final dir = await ModelDownloads.mathDirectory();
    final files = [for (final f in ModelDownloads.mathFiles) File('${dir.path}/${f.name}')];
    if (!files.every((f) => f.existsSync())) return false;
    final runtime = OnnxRuntime();
    _encoder = await runtime.createSession(files[0].path);
    _decoder = await runtime.createSession(files[1].path);
    final tokenizer = jsonDecode(await rootBundle.loadString('assets/models/mfr_vocabulary.json'));
    final vocab = (tokenizer['model'] as Map<String, dynamic>)['vocab'] as Map<String, dynamic>;
    _vocabulary = {for (final e in vocab.entries) e.value as int: e.key};
    return true;
  }

  /// The formula written with [strokes], or null when the model is not there, fails, or reads
  /// nothing.
  static Future<LatexReading?> read(List<Stroke> strokes) {
    // One formula at a time: the sessions are shared.
    final result = _busy.then((_) => _read(strokes));
    _busy = result.then((_) {}, onError: (_) {});
    return result;
  }

  static Future<LatexReading?> _read(List<Stroke> strokes) async {
    if (strokes.isEmpty || !await ready) return null;
    OrtValue? pixels, hidden;
    try {
      if (!await _open()) return null;
      pixels = await OrtValue.fromList(await _picture(trimRootLeads(strokes)), [1, 3, _side, _side]);
      hidden = (await _encoder!.run({'pixel_values': pixels})).values.first;
      final ids = <int>[_start];
      for (var step = 0; step < _longest; step++) {
        final input = await OrtValue.fromList(Int64List.fromList(ids), [1, ids.length]);
        final out = await _decoder!.run({'input_ids': input, 'encoder_hidden_states': hidden});
        final logits = out.values.first;
        final flat = await logits.asFlattenedList();
        await input.dispose();
        await logits.dispose();
        // The scores of the newest position are the last row.
        final size = flat.length ~/ ids.length;
        var best = 0;
        var bestScore = double.negativeInfinity;
        for (var k = 0; k < size; k++) {
          final score = (flat[flat.length - size + k] as num).toDouble();
          if (score > bestScore) {
            bestScore = score;
            best = k;
          }
        }
        if (best == _end) break;
        ids.add(best);
      }
      final latex = [
        for (final id in ids.skip(1)) _vocabulary![id] ?? '',
      ].join().replaceAll('Ġ', ' ').trim();
      if (latex.isEmpty) return null;
      return latexToMath(latex);
    } catch (e) {
      debugPrint('MathModel.read: $e');
      return null;
    } finally {
      await pixels?.dispose();
      await hidden?.dispose();
    }
  }

  /// [strokes] as the model wants to see them: black on white, an ordinary symbol about 34
  /// pixels high, the whole stretched to a square, three channels with values from -1 to 1.
  static Future<Float32List> _picture(List<Stroke> strokes) async {
    var l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
    for (final s in strokes) {
      for (final p in s.points) {
        l = math.min(l, p.x);
        t = math.min(t, p.y);
        r = math.max(r, p.x);
        b = math.max(b, p.y);
      }
    }
    const margin = 12.0;
    var scale = 34 / math.max(1.0, typicalInkHeight(strokes));
    // A long formula is not drawn larger than the model's eye can hold.
    final longest = math.max(r - l, b - t) * scale;
    if (longest > 1600) scale *= 1600 / longest;
    final width = math.max(8.0, (r - l) * scale + 2 * margin);
    final height = math.max(8.0, (b - t) * scale + 2 * margin);

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(ui.Rect.fromLTWH(0, 0, _side.toDouble(), _side.toDouble()), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
    canvas.scale(_side / width, _side / height);
    final pen = ui.Paint()
      ..color = const ui.Color(0xFF000000)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round;
    for (final s in strokes) {
      if (s.points.length < 2) continue;
      final path = ui.Path()
        ..moveTo((s.points.first.x - l) * scale + margin, (s.points.first.y - t) * scale + margin);
      for (final p in s.points.skip(1)) {
        path.lineTo((p.x - l) * scale + margin, (p.y - t) * scale + margin);
      }
      canvas.drawPath(path, pen);
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(_side, _side);
    picture.dispose();
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    image.dispose();
    const area = _side * _side;
    final values = Float32List(3 * area);
    for (var k = 0; k < area; k++) {
      for (var c = 0; c < 3; c++) {
        values[c * area + k] = (bytes.getUint8(k * 4 + c) / 255 - 0.5) / 0.5;
      }
    }
    return values;
  }
}
