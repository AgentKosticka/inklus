// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/canvas_controller.dart';
import 'package:inklus/logic/pen_presets.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late CanvasController canvas;
  late PenPresetsController presets;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('inklus_presets_');
    canvas = CanvasController(StorageService(baseDir: tmp))..setHapticEnabled(false);
    presets = PenPresetsController(persist: false);
    canvas.bottomBarContextNotifier.addListener(() => presets.syncFrom(canvas));
  });

  tearDown(() {
    canvas.dispose();
    tmp.deleteSync(recursive: true);
  });

  test('the pen and the highlighter each recall their own colour', () {
    presets.activate(PenPresetsController.penSlot, canvas);
    canvas.setColor(const Color(0xFF00AA00));
    presets.activate(PenPresetsController.highlighterSlot, canvas);
    expect(canvas.tool, ToolType.highlighter);
    expect(canvas.color, PenPresetsController.defaultHighlighter.color,
        reason: 'picking up the highlighter does not carry the pen colour over');
    presets.activate(PenPresetsController.penSlot, canvas);
    expect(canvas.tool, ToolType.pen);
    expect(canvas.color, const Color(0xFF00AA00));
  });

  test('changing the pen type is remembered by the pen', () {
    presets.activate(PenPresetsController.penSlot, canvas);
    canvas.setTool(ToolType.brush);
    expect(presets.presetAt(PenPresetsController.penSlot).tool, ToolType.brush);
    expect(presets.isShowing(PenPresetsController.penSlot, ToolType.brush), isTrue);
  });

  test('a saved colour applies to the tool in hand, and picks the pen up from any other tool', () {
    presets.activate(PenPresetsController.penSlot, canvas);
    expect(presets.isColorInUse(0, canvas), isTrue);
    presets.applyColor(2, canvas);
    expect(canvas.color.toARGB32(), PenPresetsController.defaultColors[2]);
    expect(presets.isColorInUse(2, canvas), isTrue);
    expect(presets.isColorInUse(0, canvas), isFalse);
    expect(presets.presetAt(PenPresetsController.penSlot).colorValue, PenPresetsController.defaultColors[2],
        reason: 'the pen keeps the colour');

    canvas.setTool(ToolType.eraser);
    expect(presets.isColorInUse(2, canvas), isFalse, reason: 'nothing is in use while erasing');
    presets.applyColor(1, canvas);
    expect(canvas.tool, ToolType.pen);
    expect(canvas.color.toARGB32(), PenPresetsController.defaultColors[1]);

    // The highlighter takes saved colours too, without changing the pen's.
    presets.activate(PenPresetsController.highlighterSlot, canvas);
    presets.applyColor(3, canvas);
    expect(canvas.tool, ToolType.highlighter);
    expect(presets.highlighter.colorValue, PenPresetsController.defaultColors[3]);
    expect(presets.presetAt(PenPresetsController.penSlot).colorValue, PenPresetsController.defaultColors[1]);
  });

  test('touching the colour in use again saves a new colour in its place', () {
    presets.activate(PenPresetsController.penSlot, canvas);
    presets.setColorPreset(0, const Color(0xFF123456), canvas);
    expect(presets.colorPresets.first, 0xFF123456);
    expect(presets.colorPresets.sublist(1), PenPresetsController.defaultColors.sublist(1));
    expect(canvas.color, const Color(0xFF123456));
    expect(presets.isColorInUse(0, canvas), isTrue);
  });

  test('saved thicknesses mean thin, medium and thick for whatever pen is in hand', () {
    presets.activate(PenPresetsController.penSlot, canvas);
    presets.applyThickness(2, canvas);
    var (min, max) = canvas.sizeRange;
    expect(canvas.toolSize, closeTo(min + (max - min) * 0.6, 1e-9));
    expect(presets.isThicknessInUse(2, canvas), isTrue);
    expect(presets.isThicknessInUse(0, canvas), isFalse);

    canvas.setTool(ToolType.marker);
    presets.applyThickness(0, canvas);
    (min, max) = canvas.sizeRange;
    expect(canvas.toolSize, closeTo(min + (max - min) * 0.1, 1e-9));

    presets.setThicknessPreset(1, 0.45, canvas);
    expect(presets.thicknessPresets[1], 0.45);
    expect(canvas.toolSize, closeTo(min + (max - min) * 0.45, 1e-9));
    expect(presets.isThicknessInUse(1, canvas), isTrue);

    canvas.setTool(ToolType.lasso);
    presets.applyThickness(2, canvas);
    expect(canvas.isInkTool, isTrue, reason: 'a thickness picks the pen up');
  });

  test('Recent colors with no duplication and with limitation', () {
    for (var i = 0; i < 12; i++) {
      presets.addRecentColor(Color(0xFF000000 + i));
    }
    presets.addRecentColor(const Color(0xFF000005));
    expect(presets.recentColors.length, PenPresetsController.maxRecent);
    expect(presets.recentColors.first, const Color(0xFF000005));
  });
}
