// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/math_ink.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/services/app_paths.dart';
import 'package:inklus/services/model_downloads.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory tmp;
  late HttpServer server;
  final downloads = ModelDownloads.instance;
  final good = List<int>.generate(50000, (k) => k % 251);
  var served = good;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('inklus_models_');
    AppPaths.rootOverride = tmp;
    served = good;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      request.response.add(served);
      await request.response.close();
    });
    ModelDownloads.baseUrl = 'http://127.0.0.1:${server.port}/';
    ModelDownloads.files = [ModelFile('part.onnx', sha256.convert(good).toString(), good.length)];
    downloads.reset();
  });

  tearDown(() async {
    downloads.reset();
    ModelDownloads.baseUrl = ModelDownloads.mathBaseUrl;
    ModelDownloads.files = ModelDownloads.publishedFiles;
    await server.close(force: true);
    AppPaths.rootOverride = null;
    tmp.deleteSync(recursive: true);
  });

  File file() => File('${tmp.path}/models/part.onnx');

  test('the published file is fetched, checked and kept', () async {
    await downloads.load();
    expect(downloads.status(RecognitionModel.math), ModelStatus.missing);
    await downloads.start(RecognitionModel.math);
    expect(downloads.status(RecognitionModel.math), ModelStatus.ready);
    expect(file().readAsBytesSync(), good);
    // Found again on the next start, without fetching.
    downloads.reset();
    await server.close(force: true);
    await downloads.load();
    expect(downloads.status(RecognitionModel.math), ModelStatus.ready);
  });

  test('a file that is not the published one is thrown away', () async {
    served = [...good]..[100] = 7;
    await downloads.start(RecognitionModel.math);
    expect(downloads.status(RecognitionModel.math), ModelStatus.failed);
    expect(file().existsSync(), isFalse);
    expect(File('${file().path}.part').existsSync(), isFalse);
    // Too long is not it either.
    served = [...good, 1, 2, 3];
    await downloads.start(RecognitionModel.math);
    expect(downloads.status(RecognitionModel.math), ModelStatus.failed);
    expect(file().existsSync(), isFalse);
  });

  test('what was declined is removed and not fetched again unasked', () async {
    await downloads.start(RecognitionModel.math);
    await downloads.decline(RecognitionModel.math);
    expect(downloads.status(RecognitionModel.math), ModelStatus.declined);
    expect(file().existsSync(), isFalse);
    await downloads.startMissing();
    expect(downloads.status(RecognitionModel.math), ModelStatus.declined);
    // Remembered across starts.
    downloads.reset();
    await downloads.load();
    expect(downloads.status(RecognitionModel.math), ModelStatus.declined);
    // Asking for it takes the refusal back.
    await downloads.start(RecognitionModel.math);
    expect(downloads.status(RecognitionModel.math), ModelStatus.ready);
  });

  test('the first start is the first start once', () async {
    expect(await downloads.firstStart(), isTrue);
    expect(await downloads.firstStart(), isFalse);
  });

  test('the model reads first when it is clean, unless the user taught otherwise', () async {
    Stroke mark(String id, double x) => Stroke(
      id: id,
      points: [StrokePoint(x, 20, 0.5), StrokePoint(x + 5, 0, 0.5), StrokePoint(x + 10, 20, 0.5), StrokePoint(x, 10, 0.5)],
      tool: ToolType.pen,
      colorValue: 0xFF000000,
      size: 2,
    );
    final layout = await readMath([mark('a', 0), mark('b', 16)], (_) async => ['2x']);
    expect(layout.readings, ['2x']);
    expect(layout.preferring('((2)/(x))', clean: true).readings, ['((2)/(x))', '2x']);
    expect(layout.preferring('((2)/(x))', clean: false).readings, ['2x', '((2)/(x))']);
    expect(layout.preferring('((', clean: true).readings, ['2x'], reason: 'not a formula: not offered');
    expect(layout.preferring(null, clean: false).readings, ['2x']);
    // Without the handwriting model there is only the formula model's reading.
    expect(MathReading.empty.preferring('y=2x', clean: true).readings, ['y=2x']);
  });
}
