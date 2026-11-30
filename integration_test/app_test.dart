// SPDX-License-Identifier: GPL-3.0-or-later
// Flujos críticos de punta a punta sobre la app real (R5 del roadmap).
//
//   flutter test integration_test -d <tablet|emulador|linux>
//
// Use a temporary data folder: Do not touch the device's notes.
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:inklus/app.dart';
import 'package:inklus/services/app_paths.dart';
import 'package:inklus/services/pdf_import_service.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:inklus/services/storage_service.dart';
import 'package:inklus/ui/canvas/drawing_canvas.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory data;

  setUp(() {
    data = Directory.systemTemp.createTempSync('inklus_it_');
    AppPaths.rootOverride = data;
    SharedPreferences.setMockInitialValues({}); // primer arranque
  });

  tearDown(() {
    AppPaths.rootOverride = null;
    if (data.existsSync()) data.deleteSync(recursive: true);
  });

  /// Wait till she shows up [finder] (animations, true E / S).
  Future<void> waitFor(WidgetTester tester, Finder finder,
      {Duration timeout = const Duration(seconds: 15)}) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
      if (finder.evaluate().isNotEmpty) {
        // Let the transition complete: at CI (slow) the widget already exists but it's still
        // moving, and the tap would fall out of it.
        await tester.pump(const Duration(milliseconds: 600));
        return;
      }
    }
    final visible = find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data)
        .whereType<String>()
        .take(40)
        .join(' | ');
    throw TestFailure('No apareció: $finder\nEn pantalla: $visible');
  }

  testWidgets('Welcome → create notebook → write with pencil → saved',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 720); // como en CI
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const InklusApp(locale: Locale('es')));

    // 1. Primer arranque: bienvenida.
    await waitFor(tester, find.text('Saltar'));
    await tester.tap(find.text('Saltar'));
    await waitFor(tester, find.text('Mis cuadernos'));

    // 2. Create a notebook with default values ("notebook 1").
    await tester.tap(find.text('Nuevo cuaderno'));
    await waitFor(tester, find.text('Siguiente'));
    // In low windows (CI: 720 px) the button remains out of screen.
    await tester.ensureVisible(find.text('Siguiente'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Siguiente'));
    // .last: The empty library (under) has another "Create notebook" button. It's expected without
    // .last (spears) StateError if there are currently none).
    final create = find.widgetWithText(FilledButton, 'Crear cuaderno');
    await waitFor(tester, create);
    await tester.tap(create.last);

    // 3. The list of notes will be opened and the first one will be opened.
    await waitFor(tester, find.text('Sin título'));
    await tester.tap(find.text('Sin título'));
    await waitFor(tester, find.byType(DrawingCanvas));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));

    // 4. Write a figure with a pencil at the centre of the canvas.
    final center = tester.getCenter(find.byType(DrawingCanvas));
    final pen = await tester.startGesture(center, kind: PointerDeviceKind.stylus);
    for (var i = 1; i <= 20; i++) {
      await pen.moveTo(center + Offset(i * 6.0, (i % 5) * 4.0));
      await tester.pump(const Duration(milliseconds: 8));
    }
    await pen.up();
    await tester.pump();

    // 5. Back: The editor keeps before leaving.
    await tester.tap(find.byTooltip('Volver a la biblioteca'));
    await waitFor(tester, find.text('Cuaderno 1'));

    // 6. It's on disc.
    final storage = StorageService.instance;
    final metas = await storage.loadIndex();
    expect(metas.single.title, 'Cuaderno 1');
    final nb = (await storage.loadNotebook(metas.single.id))!;
    expect(nb.notes.single.pages.first.strokes, hasLength(1));
  });

  // The PDF Rastering needs native plugin: only run here.
  testWidgets('a 2-page PDF will be rastered on a desktop', (tester) async {
    final doc = pw.Document();
    for (final t in ['Uno', 'Dos']) {
      doc.addPage(pw.Page(build: (_) => pw.Center(child: pw.Text(t))));
    }
    final dir = Directory.systemTemp.createTempSync('inklus_pdf_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/t.pdf')..writeAsBytesSync(await doc.save());
    expect(PdfImportService.isSupported, isTrue);
    final pages = await PdfImportService.renderAllPages(file.path);
    expect(pages.length, 2);
    expect(pages.first.length, greaterThan(1000)); // PNG real
  });
}
