// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'app_paths.dart';
import 'ocr_service.dart';

/// The two things Inklus downloads to read handwriting.
enum RecognitionModel {
  /// Reads handwriting as text. Fetched by the system's handwriting service from Google: it
  /// cannot be hosted anywhere else.
  handwriting,

  /// Reads written formulas. Fetched from the Inklus releases on GitHub.
  math,
}

enum ModelStatus { missing, downloading, ready, declined, failed }

/// One file of the formula model as it is published.
class ModelFile {
  final String name, sha256;
  final int bytes;
  const ModelFile(this.name, this.sha256, this.bytes);
}

/// Fetches the recognition models and knows which are there.
///
/// There is one app, not a light and a full one: what is heavy is fetched when the app is first
/// opened, both parts starting by themselves. Each can be cancelled, and the app says what is
/// lost without it. A cancelled part is not fetched again until the user asks for it.
class ModelDownloads extends ChangeNotifier {
  ModelDownloads._();
  static final instance = ModelDownloads._();

  /// Where the formula model is published. Only this host is ever contacted for it.
  static const mathBaseUrl = 'https://github.com/AgentKosticka/inklus/releases/download/models-v1/';
  static const publishedFiles = [
    ModelFile(
      'mfr15q-encoder.onnx',
      'd8470acbf0a8735cc3b42084d30e0fd5f261996dcc28ce8c0b8dcb4d86cde2d2',
      23119577,
    ),
    ModelFile(
      'mfr15q-decoder.onnx',
      '1747fe9355da3d5f2216be31c94fe1ec81fdff1b614ff0e854ba0dc82977f171',
      8507280,
    ),
  ];
  /// Where and what is fetched; replaceable in tests, which bring their own server.
  @visibleForTesting
  static String baseUrl = mathBaseUrl;
  @visibleForTesting
  static List<ModelFile> files = publishedFiles;
  static List<ModelFile> get mathFiles => files;
  static int get mathBytes => mathFiles.fold(0, (sum, f) => sum + f.bytes);

  static const _prefPrompted = 'models_prompted';
  static String _prefDeclined(RecognitionModel m) => 'model_declined_${m.name}';

  final _status = <RecognitionModel, ModelStatus>{
    for (final m in RecognitionModel.values) m: ModelStatus.missing,
  };
  final _progress = <RecognitionModel, double?>{};
  final _cancel = <RecognitionModel, void Function()>{};
  bool _loaded = false;

  ModelStatus status(RecognitionModel m) => _status[m]!;

  /// 0 to 1 while a download says how far it is, null while it does not.
  double? progress(RecognitionModel m) => _progress[m];

  bool declined(RecognitionModel m) => _status[m] == ModelStatus.declined;

  /// The folder the formula model lives in.
  static Future<Directory> mathDirectory() async {
    final dir = Directory('${(await AppPaths.root()).path}/models');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<bool> _mathPresent() async {
    final dir = await mathDirectory();
    for (final f in mathFiles) {
      final file = File('${dir.path}/${f.name}');
      if (!await file.exists() || await file.length() != f.bytes) return false;
    }
    return true;
  }

  /// Finds out what is there and what was declined. Safe to call again.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    for (final m in RecognitionModel.values) {
      final present = m == RecognitionModel.math
          ? await _mathPresent()
          : await OcrService.inkModelPresent();
      _status[m] = present
          ? ModelStatus.ready
          : (prefs.getBool(_prefDeclined(m)) ?? false ? ModelStatus.declined : ModelStatus.missing);
    }
    notifyListeners();
  }

  /// Whether this is the first start, on which both downloads begin by themselves and the user
  /// is shown them. True once.
  Future<bool> firstStart() async {
    if (!OcrService.isSupported) return false;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_prefPrompted) ?? false) return false;
    await prefs.setBool(_prefPrompted, true);
    return true;
  }

  /// Starts fetching everything that is missing and was not declined.
  Future<void> startMissing() async {
    await load();
    for (final m in RecognitionModel.values) {
      if (_status[m] == ModelStatus.missing || _status[m] == ModelStatus.failed) unawaited(start(m));
    }
  }

  void _set(RecognitionModel m, ModelStatus status, [double? progress]) {
    _status[m] = status;
    _progress[m] = progress;
    notifyListeners();
  }

  /// Fetches [m], also when it was declined before: asking for it takes that back.
  Future<void> start(RecognitionModel m) async {
    if (_status[m] == ModelStatus.downloading || _status[m] == ModelStatus.ready) return;
    (await SharedPreferences.getInstance()).remove(_prefDeclined(m)).ignore();
    _set(m, ModelStatus.downloading);
    var cancelled = false;
    final bool ok;
    if (m == RecognitionModel.handwriting) {
      // The system's download cannot be interrupted; a cancelled one is removed when it ends.
      _cancel[m] = () => cancelled = true;
      ok = await OcrService.ensureInkModel(force: true);
      if (cancelled) {
        await OcrService.deleteInkModel();
        return;
      }
    } else {
      final client = http.Client();
      _cancel[m] = () {
        cancelled = true;
        client.close();
      };
      ok = await _fetchMath(client, () => cancelled);
      client.close();
      if (cancelled) return;
    }
    _cancel.remove(m);
    _set(m, ok ? ModelStatus.ready : ModelStatus.failed);
  }

  /// Stops fetching [m], or removes it if it is there, and does not fetch it again unasked.
  Future<void> decline(RecognitionModel m) async {
    _cancel.remove(m)?.call();
    (await SharedPreferences.getInstance()).setBool(_prefDeclined(m), true).ignore();
    if (m == RecognitionModel.math) {
      final dir = await mathDirectory();
      for (final f in mathFiles) {
        for (final path in ['${dir.path}/${f.name}', '${dir.path}/${f.name}.part']) {
          final file = File(path);
          if (await file.exists()) await file.delete().catchError((_) => file);
        }
      }
    } else {
      await OcrService.deleteInkModel();
    }
    _set(m, ModelStatus.declined);
  }

  Future<bool> _fetchMath(http.Client client, bool Function() cancelled) async {
    try {
      final dir = await mathDirectory();
      var done = 0;
      for (final f in mathFiles) {
        final target = File('${dir.path}/${f.name}');
        if (await target.exists() && await target.length() == f.bytes) {
          done += f.bytes;
          continue;
        }
        final part = File('${target.path}.part');
        final response = await client.send(http.Request('GET', Uri.parse('$baseUrl${f.name}')));
        if (response.statusCode != 200) return false;
        final sink = part.openWrite();
        final digest = AccumulatorSink<Digest>();
        final hasher = sha256.startChunkedConversion(digest);
        var got = 0;
        try {
          await for (final chunk in response.stream) {
            if (cancelled()) break;
            sink.add(chunk);
            hasher.add(chunk);
            got += chunk.length;
            // More than was announced is not the file that was asked for.
            if (got > f.bytes) break;
            _progress[RecognitionModel.math] = (done + got) / mathBytes;
            notifyListeners();
          }
        } finally {
          await sink.close();
        }
        hasher.close();
        // Only the very file that was published is ever used.
        if (cancelled() || got != f.bytes || digest.events.single.toString() != f.sha256) {
          if (await part.exists()) await part.delete();
          return false;
        }
        await part.rename(target.path);
        done += f.bytes;
      }
      return true;
    } catch (e) {
      debugPrint('ModelDownloads: $e');
      return false;
    }
  }

  /// Forgets everything; for tests.
  @visibleForTesting
  void reset() {
    for (final c in _cancel.values.toList()) {
      c();
    }
    _cancel.clear();
    _loaded = false;
    for (final m in RecognitionModel.values) {
      _status[m] = ModelStatus.missing;
    }
    _progress.clear();
  }
}

/// Collects what a chunked conversion puts out.
class AccumulatorSink<T> implements Sink<T> {
  final events = <T>[];
  @override
  void add(T event) => events.add(event);
  @override
  void close() {}
}
