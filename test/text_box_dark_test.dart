// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/l10n/app_localizations.dart';
import 'package:inklus/logic/canvas_controller.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/services/image_service.dart';
import 'package:inklus/services/storage_service.dart';
import 'package:inklus/ui/canvas/drawing_canvas.dart';
import 'package:inklus/ui/theme/dark_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

/// The box a text is typed in is shown the way the page is.
void main() {
  for (final dark in [false, true]) {
    testWidgets('text box on a ${dark ? 'dark' : 'light'} page', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final tmp = Directory.systemTemp.createTempSync('inklus_text_dark_');
      final c = CanvasController(StorageService(baseDir: tmp))..setHapticEnabled(false);
      DarkPage.choice.value = dark;
      addTearDown(() => DarkPage.choice.value = null);
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: DrawingCanvas(controller: c, imageService: ImageService(), nightMode: dark),
        ),
      ));
      c.setTool(ToolType.text);
      await tester.pump();
      final pen = await tester.startGesture(const Offset(300, 300), kind: PointerDeviceKind.stylus);
      await pen.up();
      await tester.pump();
      final field = find.byType(TextField);
      expect(field, findsOneWidget);
      final filtered = find.ancestor(of: field, matching: find.byType(ColorFiltered));
      expect(filtered, dark ? findsOneWidget : findsNothing);
      c.commitEditingText();
      await tester.pump();
      await tester.runAsync(c.flush);
      c.dispose();
      tmp.deleteSync(recursive: true);
    });
  }
}
