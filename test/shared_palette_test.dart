// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/constants.dart';
import 'package:inklus/l10n/l10n.dart';
import 'package:inklus/logic/canvas_controller.dart';
import 'package:inklus/logic/pen_presets.dart';
import 'package:inklus/services/storage_service.dart';
import 'package:inklus/ui/editor/editor_toolbar.dart';
import 'package:inklus/ui/editor/palette_grid.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'toolbar edits, pins and moves stay in sync with the full palette',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final tmp = Directory.systemTemp.createTempSync('inklus_palette_');
      final canvas = CanvasController(StorageService(baseDir: tmp));
      final presets = PenPresetsController(persist: false);
      addTearDown(() {
        canvas.dispose();
        presets.dispose();
        tmp.deleteSync(recursive: true);
      });
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: Column(
              children: [
                EditorToolbar(
                  canvas: canvas,
                  presets: presets,
                  onBack: () {},
                  onInsertImage: () {},
                  onTemplates: () {},
                  pagesOpen: false,
                  onTogglePages: () {},
                  layersOpen: false,
                  onToggleLayers: () {},
                  trailing: const [],
                ),
                SizedBox(
                  width: 300,
                  child: PaletteGrid(
                    canvas: canvas,
                    selected: 0xFFABCDEF,
                    onPick: canvas.setColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      final toolbar = find.byType(EditorToolbar);
      Finder toolbarColor(String hex) => find.descendant(
        of: toolbar,
        matching: find.byTooltip(RegExp('^#$hex ')),
      );
      final swatches = find.byType(PaletteSwatch);
      List<int> visible() => tester
          .widgetList<PaletteSwatch>(swatches)
          .map((swatch) => swatch.color.toARGB32())
          .toList();
      expect(visible().take(5), kToolbarColors);
      expect(visible().last, 0xFFABCDEF);

      await tester.longPress(toolbarColor('1E56C8'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '#1E56C8',
      );
      await tester.enterText(find.byType(TextField), '#123456');
      await tester.tap(find.widgetWithText(FilledButton, 'Use'));
      await tester.pumpAndSettle();
      expect(visible()[1], 0xFF123456);
      expect(canvas.color.toARGB32(), 0xFF123456);
      expect(toolbarColor('123456'), findsOneWidget);

      await tester.longPress(swatches.at(1));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '#654321');
      await tester.tap(find.widgetWithText(FilledButton, 'Use'));
      await tester.pumpAndSettle();
      expect(toolbarColor('654321'), findsOneWidget);

      final before = visible();
      Future<void> action(int index, String label) async {
        await tester.longPress(swatches.at(index));
        await tester.pumpAndSettle();
        if (index == 5) expect(find.text('Move earlier'), findsNothing);
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await action(5, 'Pin colour');
      await action(5, 'Move later');
      expect(visible().take(7), [...before.take(5), before[6], before[5]]);
      expect(canvas.isPaletteColorPinned(before[5]), isTrue);
      await action(6, 'Move earlier');
      await action(5, 'Unpin colour');
      expect(visible(), before);
      expect(canvas.isPaletteColorPinned(before[5]), isFalse);
    },
  );
}
