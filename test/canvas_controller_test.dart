// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/constants.dart';
import 'package:inklus/logic/canvas_controller.dart';
import 'package:inklus/logic/ruler.dart';
import 'package:inklus/logic/undo_stack.dart';
import 'package:inklus/models/page.dart';
import 'package:inklus/models/construction.dart';
import 'package:inklus/models/text_item.dart';
import 'package:inklus/models/image_item.dart';
import 'package:inklus/models/template.dart';
import 'package:flutter/painting.dart' show Color, Rect, Size;
import 'package:inklus/models/stroke.dart';
import 'package:inklus/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Retirement tests of the canvas controller (audit bugs).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late CanvasController c;

  setUp(() {
    // The clipboard belongs to the whole app: every test starts with it empty.
    CanvasController.clearClipboard();
    tmp = Directory.systemTemp.createTempSync('inklus_ctrl_');
    c = CanvasController(StorageService(baseDir: tmp))
      ..setHapticEnabled(false)
      ..setShapeDetection(false);
  });

  tearDown(() {
    c.dispose();
    tmp.deleteSync(recursive: true);
  });

  /// Draw a straight horizontal (x0, and) to (x1, and) figure.
  Stroke draw(double x0, double x1, double y, {ToolType tool = ToolType.pen}) {
    c.beginStroke(Offset(x0, y), 0.5, tool: tool);
    for (var x = x0 + 5; x <= x1; x += 5) {
      c.addStrokePoint(Offset(x, y), 0.5);
    }
    c.endStroke();
    return c.page.strokes.last;
  }

  List<String> ids() => c.page.strokes.map((s) => s.id).toList();

  test('native eraser trims only the touched extension and supports cancel and undo', () {
    c.page.geometry = const [
      Construction(GeoKind.point), Construction(GeoKind.point,position:Offset(100,0)),
      Construction(GeoKind.line,a:0,b:1),
    ];
    c.beginStroke(const Offset(-80,0),0.5,tool:ToolType.eraser);
    expect(c.page.geometry.last.trimStart,isTrue);
    c.cancelStroke();
    expect(c.page.geometry.last.trimStart,isFalse);
    c.beginStroke(const Offset(150,0),0.5,tool:ToolType.eraser);
    c.endStroke();
    expect(c.page.geometry.last.trimEnd,isTrue);
    expect(c.page.geometry.last.trimStart,isFalse);
    c.undo();
    expect(c.page.geometry.last.trimEnd,isFalse);
  });

  test('a circle with a typed radius grows with a lasso resize and survives copy and paste', () {
    c.page.geometry = const [
      Construction(GeoKind.point, position: Offset.zero, label: 'A'),
      Construction(GeoKind.circle, a: 0, radius: 30),
    ];
    c.beginLasso(const Offset(-50,-50));
    for (final p in const [Offset(50,-50),Offset(50,50),Offset(-50,50)]) {
      c.addLassoPoint(p);
    }
    c.endLasso();
    expect(c.selectionCount, 2);
    c.transformSelectedStrokes(scaleFactor: 2, rotationAngle: 0.5, pivotPoint: Offset.zero);
    expect(c.page.geometry[1].radius, closeTo(60, 1e-9));
    c.copySelectedStrokes(renamePoints: true);
    c.pasteStrokes();
    expect(c.page.geometry, hasLength(4));
    expect(c.page.geometry.last.radius, closeTo(60, 1e-9));
    expect(c.page.geometry.last.a, 2);
  });

  test('strokes become geometry and geometry becomes strokes, each as one undo step', () {
    draw(0, 100, 0);
    draw(0, 100, 40);
    final ink = List.of(c.page.strokes);
    c.replaceStrokesWithGeometry([ink.first], const [
      Construction(GeoKind.point, label: 'A'),
      Construction(GeoKind.point, position: Offset(100, 0), label: 'B'),
      Construction(GeoKind.segment, a: 0, b: 1),
    ]);
    expect(c.page.strokes, [ink.last]);
    expect(c.page.geometry, hasLength(3));
    c.replaceStrokesWithGeometry([ink.last], const [
      Construction(GeoKind.point, position: Offset(0, 40), label: 'C'),
      Construction(GeoKind.point, position: Offset(100, 40), label: 'D'),
      Construction(GeoKind.segment, a: 0, b: 1),
    ]);
    expect(c.page.geometry.last.a, 3, reason: 'indices are shifted behind what was there');
    expect(c.page.strokes, isEmpty);
    c.undo();
    expect(c.page.strokes, [ink.last]);
    expect(c.page.geometry, hasLength(3));
    c.redo();

    c.selectAll();
    c.convertSelectedGeometryToInk();
    expect(c.page.geometry, isEmpty);
    // Four dots and two lines, each line running exactly from point to point.
    expect(c.page.strokes, hasLength(6));
    final lines = c.page.strokes.where((s) => s.points.length > 2).toList();
    expect(lines, hasLength(2));
    expect(lines.first.points.first.offset, Offset.zero);
    expect(lines.first.points.last.offset, const Offset(100, 0));
    expect(lines.every((s) => s.streamline == 0 && s.smoothing == 0 && s.thinning == 0), isTrue);
    expect(c.page.strokes.where((s) => s.points.length == 2).map((s) => s.points.first.offset),
        containsAll(const [Offset.zero, Offset(100, 0), Offset(0, 40), Offset(100, 40)]));
    // The names stay as text next to their points.
    expect(c.page.textItems.map((t) => t.text).toSet(), {'A', 'B', 'C', 'D'});
    final a = c.page.textItems.firstWhere((t) => t.text == 'A');
    expect((Offset(a.x, a.y) - Offset.zero).distance, lessThan(40));
    c.undo();
    expect(c.page.geometry, hasLength(6));
    expect(c.page.strokes, isEmpty);
    expect(c.page.textItems, isEmpty);
  });

  test('measurements survive To ink, and the lasso hands the page back to the pen', () {
    c.setTool(ToolType.pencil);
    c.page.geometry = const [
      Construction(GeoKind.point, label: 'A'),
      Construction(GeoKind.point, position: Offset(3 * kWorldUnitsPerCm, 0), label: 'B'),
      Construction(GeoKind.segment, a: 0, b: 1, measure: true),
    ];
    c.setTool(ToolType.lasso);
    c.selectAll();
    expect(c.tool, ToolType.select);
    c.convertSelectedGeometryToInk();
    expect(c.page.textItems.map((t) => t.text), containsAll(['A', 'B', '3 cm']));
    expect(c.tool, ToolType.pencil, reason: 'back to what was in hand before the lasso');
    c.undo();
    c.setTool(ToolType.lasso);
    c.selectAll();
    c.clearLassoSelection();
    expect(c.tool, ToolType.pencil);
    // Choosing the move tool on purpose keeps it.
    c.setTool(ToolType.select);
    c.selectAll();
    c.clearLassoSelection();
    expect(c.tool, ToolType.select);
  });

  test('the move tool picks a construction object with the points it hangs on', () {
    c.page.geometry = const [
      Construction(GeoKind.point, label: 'A'),
      Construction(GeoKind.point, position: Offset(100, 0), label: 'B'),
      Construction(GeoKind.point, position: Offset(0, 300), label: 'C'),
      Construction(GeoKind.segment, a: 0, b: 1),
    ];
    expect(c.selectGeometryAt(const Offset(50, 2)), isTrue);
    expect(c.selectionCount, 3, reason: 'the segment and both ends, not the far point');
    c.moveSelectedStrokes(const Offset(10, 20), before: const []);
    c.commitMoveStrokes(const []);
    expect(c.page.geometry[0].position, const Offset(10, 20));
    expect(c.page.geometry[1].position, const Offset(110, 20));
    expect(c.page.geometry[2].position, const Offset(0, 300));
    c.undo();
    expect(c.page.geometry[0].position, Offset.zero);
    expect(c.selectGeometryAt(const Offset(500, 500)), isFalse);
  });

  test('lasso lock, group drag, scaling, undo and independent pasted locks', () {
    c.page.geometry = const [
      Construction(GeoKind.point),
      Construction(GeoKind.point, position: Offset(80, 0)),
      Construction(GeoKind.point, position: Offset(0, 60)),
      Construction(GeoKind.point, position: Offset(180, 0)),
      Construction(GeoKind.segment, a: 0, b: 1),
      Construction(GeoKind.segment, a: 1, b: 2),
      Construction(GeoKind.segment, a: 2, b: 0),
      Construction(GeoKind.circle, a: 0, radius: 20),
      Construction(GeoKind.segment, a: 1, b: 3),
    ];
    c.beginLasso(const Offset(-30, -30));
    for (final p in const [Offset(110, -30), Offset(110, 90), Offset(-30, 90)]) {
      c.addLassoPoint(p);
    }
    c.endLasso();
    c.toggleGeometryLock();
    final source = c.page.geometry;
    final id = c.selectedGeometryLock!;
    expect(source[3].locks, isEmpty);
    expect(source[8].locks, isEmpty);
    expect(Construction.fromJson(source[4].toJson()).locks, [id]);
    for (final handle in [0, 4, 7, 8]) {
      c.dragGeometry(source, handle, const Offset(9, -17));
      final moved = c.page.geometry;
      for (final i in [0, 1, 2]) {
        expect(moved[i].position, source[i].position + const Offset(9, -17));
      }
      expect(moved[3].position, handle == 8 ? const Offset(189, -17) : source[3].position);
      expect(moved[7].radius, 20);
      c.setGeometry(source, preview: true);
    }
    c.transformSelectedStrokes(scaleFactor: 2, rotationAngle: pi / 2, pivotPoint: Offset.zero);
    c.commitTransformSelection(const []);
    expect((c.page.geometry[1].position - const Offset(0, 160)).distance, lessThan(1e-8));
    expect((c.page.geometry[2].position - const Offset(-120, 0)).distance, lessThan(1e-8));
    expect(c.page.geometry[7].radius, closeTo(40, 1e-8));
    c.undo();
    expect(c.page.geometry, same(source));
    c.selectGeometryAt(Offset.zero);
    expect(c.selectionBoundsAll.left, lessThanOrEqualTo(-20));
    c.duplicateSelectedStrokes();
    expect(c.selectedGeometryLock, isNot(id));
    expect(c.selectedGeometryLock, isNotNull);
    c.toggleGeometryLock();
    expect(c.selectedGeometryLock, isNull);
    expect(c.page.geometry[0].locks, [id]);
    c.undo();
    expect(c.page.geometry.last.locks, isNotEmpty);
  });

  test('the bucket fills circles, polygons and areas between segments, and follows them', () {
    c.page.geometry = const [
      Construction(GeoKind.point, label: 'A'),
      Construction(GeoKind.point, position: Offset(100, 0), label: 'B'),
      Construction(GeoKind.point, position: Offset(0, 100), label: 'C'),
      Construction(GeoKind.segment, a: 0, b: 1),
      Construction(GeoKind.segment, a: 1, b: 2),
      Construction(GeoKind.segment, a: 2, b: 0),
      Construction(GeoKind.point, position: Offset(400, 400)),
      Construction(GeoKind.circle, a: 6, radius: 50),
    ];
    c.setTool(ToolType.bucket);
    c.beginStroke(const Offset(20, 20), 0.5, tool: ToolType.bucket);
    final region = c.page.geometry.last;
    expect(region.kind, GeoKind.region);
    expect(region.ring.toSet(), {0, 1, 2});
    expect(region.fill, isNot(0));
    expect(c.page.strokes, isEmpty, reason: 'the fill belongs to the construction, not to the ink');
    final saved = Construction.fromJson(region.toJson());
    expect(saved.ring, region.ring);
    // It follows its corners, and goes when one of them goes.
    final moved = [...c.page.geometry]..[1] = c.page.geometry[1].edit(position: const Offset(200, 0));
    expect(resolveGeometry(moved).last!.contains(const Offset(150, 10)), isTrue);
    expect(deleteConstructions(c.page.geometry, {2}).any((n) => n.kind == GeoKind.region), isFalse);
    // The same colour again takes the fill away; outside any figure nothing geometric happens.
    c.beginStroke(const Offset(20, 20), 0.5, tool: ToolType.bucket);
    expect(c.page.geometry.any((n) => n.kind == GeoKind.region), isFalse);
    c.beginStroke(const Offset(410, 410), 0.5, tool: ToolType.bucket);
    expect(c.page.geometry[7].fill, isNot(0));
    c.undo();
    expect(c.page.geometry[7].fill, 0);
    final before = c.page.geometry;
    c.beginStroke(const Offset(900, 900), 0.5, tool: ToolType.bucket);
    expect(c.page.geometry, same(before));
  });

  test('the geometry palette learns the colours in use and keeps what is pinned or edited', () {
    const custom = 0xFF00AA77;
    final start = c.palette;
    final first = start[5], second = start[6];
    expect(start, isNot(contains(custom)));
    void addPoint(int color) => c.setGeometry([
      ...c.page.geometry,
      Construction(GeoKind.point, style: GeoStyle(color: color), position: Offset(c.page.geometry.length * 10.0, 0)),
    ]);
    c.togglePaletteColorPinned(first);
    c.setGeoStyle(GeoStyle(color: second));
    addPoint(custom);
    expect(c.palette, start, reason: 'one use is not a habit');
    addPoint(custom);
    expect(c.palette, contains(custom));
    expect(c.palette, hasLength(start.length));
    expect(c.palette, contains(first), reason: 'a pinned colour stays');
    expect(c.palette, contains(second), reason: 'the colour in hand stays');
    // Editing a swatch replaces exactly that colour and keeps its pin.
    c.replacePaletteColor(first, 0xFF101010);
    expect(c.palette[5], 0xFF101010);
    expect(c.palette.take(5), kToolbarColors);
    expect(c.isPaletteColorPinned(0xFF101010), isTrue);
    expect(c.isPaletteColorPinned(first), isFalse);
    c.replacePaletteColor(second, 0xFF202020);
    expect(c.geoStyle.color, 0xFF202020, reason: 'the colour in hand follows its swatch');
  });

  test('existing toolbar colours, palette order and user pins migrate together', () async {
    const toolbar = [0xFFA00001, 0xFFA00002, 0xFFA00003, 0xFFA00004, 0xFFA00005];
    const extras = [0xFF111111, 0xFF222222, 0xFF333333];
    c.dispose();
    SharedPreferences.setMockInitialValues({
      'pen_presets_v1': jsonEncode({'colors': toolbar}),
      'editor_prefs_v1': jsonEncode({
        'palette': [extras[0], toolbar[1], ...extras.skip(1)],
        'geoPinnedColors': [extras[0], toolbar[1]],
      }),
    });
    c = CanvasController(StorageService(baseDir: tmp));
    await Future<void>.delayed(Duration.zero);
    expect(c.palette, [...toolbar, ...extras]);
    for (final color in toolbar) {
      c.togglePaletteColorPinned(color);
      c.movePaletteColor(color, 6);
      expect(c.isPaletteColorPinned(color), isTrue);
    }
    c.movePaletteColor(extras.first, 4);
    expect(c.palette, [...toolbar, ...extras]);
    c.movePaletteColor(extras.first, 7);
    expect(c.isPaletteColorPinned(extras.first), isTrue);
    c.replacePaletteColor(toolbar.first, extras.first);
    expect(c.palette, [extras.first, ...toolbar.skip(1), ...extras.skip(1), toolbar.first]);
    expect(c.isPaletteColorPinned(toolbar.first), isTrue);
    c.togglePaletteColorPinned(toolbar.first);
    expect(c.isPaletteColorPinned(toolbar.first), isFalse);
    await Future<void>.delayed(Duration.zero);
    final next = CanvasController(StorageService(baseDir: tmp));
    await Future<void>.delayed(Duration.zero);
    expect(next.palette, c.palette);
    expect(next.isPaletteColorPinned(toolbar.first), isFalse);
    expect(next.isPaletteColorPinned(extras.first), isTrue);
    next.dispose();
    SharedPreferences.setMockInitialValues({});
  });

  test('tool choices are remembered by the next notebook and the next launch', () async {
    SharedPreferences.setMockInitialValues({});
    c.dispose();
    c = CanvasController(StorageService(baseDir: tmp));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    c.setTool(ToolType.marker);
    c.setColor(const Color(0xFF123456));
    c.setToolSize(9);
    c.setEraserMode(EraserMode.stroke);
    c.setGeoStyle(const GeoStyle(color: 0xFFAA0000, pattern: GeoPattern.dashed));
    c.setGeoSides(7);
    c.setGeoKeepTool(true);
    c.setGeoTool(GeoTool.circle);
    c.togglePaletteColorPinned(c.palette[6]);
    c.replacePaletteColor(c.palette[3], 0xFF0A0B0C);
    final palette = c.palette;
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final next = CanvasController(StorageService(baseDir: tmp));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(next.tool, ToolType.marker);
    expect(next.color, const Color(0xFF123456));
    expect(next.toolSize, 9);
    expect(next.eraserMode, EraserMode.stroke);
    expect(next.geoStyle.color, 0xFFAA0000);
    expect(next.geoStyle.pattern, GeoPattern.dashed);
    expect(next.geoSides, 7);
    expect(next.geoKeepTool, isTrue);
    expect(next.lastGeoTool, GeoTool.circle);
    expect(next.palette, palette);
    expect(next.palette, contains(0xFF0A0B0C));
    expect(next.isPaletteColorPinned(palette[6]), isTrue);
    expect(next.geoTool, isNull, reason: 'a notebook opens ready to write');
    next.dispose();
    SharedPreferences.setMockInitialValues({});
  });

  test('lasso copies handwriting and an independent diagram with either naming policy', () {
    c.page.geometry = const [
      Construction(GeoKind.point, position: Offset.zero, label: 'A'),
      Construction(GeoKind.point, position: Offset(80,0), label: 'B'),
      Construction(GeoKind.segment, a: 0,b: 1),
    ];
    draw(0,80,20);
    c.beginLasso(const Offset(-10,-10));
    for (final p in const [Offset(100,-10),Offset(100,40),Offset(-10,40)]) {
      c.addLassoPoint(p);
    }
    c.endLasso();
    expect(c.selectionCount, 4);
    c.copySelectedStrokes(renamePoints: true);
    c.duplicateSelectedStrokes();
    expect(c.page.geometry[3].label, 'A');
    expect(c.page.geometry.last.a, 3);
    final originalInk = c.selectedStrokes;
    c.moveSelectedStrokes(const Offset(20,40), before: originalInk);
    c.commitMoveStrokes(originalInk);
    expect(c.page.geometry.first.position, Offset.zero);
    expect(c.page.geometry[3].position, const Offset(kPasteOffset+20,kPasteOffset+40));
    c.pasteStrokes();
    expect(c.page.geometry[6].label, 'C');
    expect(c.page.geometry.last.b, 7);
    c.deleteSelectedStrokes();
    expect(c.page.geometry, hasLength(6));
    expect(c.page.strokes, hasLength(2));
    c.undo();
    expect(c.page.geometry, hasLength(9));
    expect(c.page.strokes, hasLength(3));
  });

  group('Borrador temporal', () {
    void erase() {
      c.beginStroke(const Offset(0, 0), 0.5, tool: ToolType.eraser);
      c.addStrokePoint(const Offset(50, 0), 0.5);
      c.endStroke();
    }

    test('back to previous tool after deletion', () {
      c.setTool(ToolType.highlighter);
      c.setTool(ToolType.eraser);
      erase();
      expect(c.tool, ToolType.highlighter);
    });

    test('remains if the tuning\'s off', () {
      c.setEraserAutoRevert(false);
      c.setTool(ToolType.eraser);
      erase();
      expect(c.tool, ToolType.eraser);
    });

    test('The physical gum doesn\'t change the tool', () {
      erase();
      expect(c.tool, ToolType.pen);
    });
  });

  test('Undo with two fingers is default turned off', () {
    expect(c.twoFingerUndo, isFalse);
  });

  group('Capas', () {
    setUp(() {
      c.addLayer(); // capa 1 activa
    });

    test('figure detection keeps cape', () {
      c.setShapeDetection(true);
      final s = draw(0, 300, 50);
      expect(s.shapeType, isNotNull, reason: 'una recta debería detectarse');
      expect(s.layerIndex, 1);
    });

    test('pounding preserves attributes and uses the active cape', () {
      final s = draw(0, 100, 50);
      c.beginLasso(const Offset(-20, 20));
      for (final p in const [Offset(150, 20), Offset(150, 80), Offset(-20, 80)]) {
        c.addLassoPoint(p);
      }
      c.endLasso();
      expect(c.selectedStrokes, isNotEmpty);
      c.copySelectedStrokes();
      c.pasteStrokes();
      final pasted = c.page.strokes.last;
      expect(pasted.id, isNot(s.id));
      expect(pasted.layerIndex, 1);
      expect(pasted.colorValue, s.colorValue);
    });

    test('transform preserves cape and figure', () {
      c.setShapeDetection(true);
      draw(0, 300, 50);
      c.beginLasso(const Offset(-20, 0));
      for (final p in const [Offset(350, 0), Offset(350, 100), Offset(-20, 100)]) {
        c.addLassoPoint(p);
      }
      c.endLasso();
      c.transformSelectedStrokes(
        scaleFactor: 2,
        rotationAngle: 0,
        pivotPoint: Offset.zero,
      );
      final t = c.page.strokes.single;
      expect(t.layerIndex, 1);
      expect(t.shapeType, 'line');
    });
  });

  group('Orden (z-order)', () {
    test('The draft keeps the order and challenges them and challenges them', () {
      final a = draw(0, 100, 0);
      final b = draw(0, 100, 100); // This stroke will split.
      final d = draw(0, 100, 200);
      final original = ids();

      // Expand the centre of the b-step.
      c.beginStroke(const Offset(50, 100), 0.5, tool: ToolType.eraser);
      c.endStroke();

      expect(c.page.strokes.first.id, a.id);
      expect(c.page.strokes.last.id, d.id);
      expect(c.page.strokes.length, 4, reason: 'b se parte en 2 fragmentos');
      expect(ids(), isNot(contains(b.id)));

      c.undo();
      expect(ids(), original);
      c.redo();
      expect(c.page.strokes.length, 4);
      expect(c.page.strokes.first.id, a.id);
    });

    test('The draft does not touch blocked layers and does not change its order', () {
      final a = draw(0, 100, 0); // capa 0
      c.addLayer();
      draw(0, 100, 0); // capa 1
      c.toggleLayerLocked(0);
      c.beginStroke(const Offset(50, 0), 0.5, tool: ToolType.eraser);
      c.endStroke();
      expect(c.page.strokes.first.id, a.id,
          reason: 'el trazo bloqueado sigue siendo el primero');
    });

    test('Undo a move back the pull to its position', () {
      final a = draw(0, 100, 0);
      draw(0, 100, 100);
      final before = [a];
      c.selectStrokeAt(const Offset(50, 0));
      c.moveSelectedStrokes(const Offset(0, 500), before: before);
      c.commitMoveStrokes(before);
      expect(c.page.strokes.first.points.first.y, 500);
      c.undo();
      expect(c.page.strokes.first, same(a));
    });

    test('Undo remove selection re-inserts into your site', () {
      draw(0, 100, 0);
      final b = draw(0, 100, 100);
      draw(0, 100, 200);
      final original = ids();
      c.selectStrokeAt(const Offset(50, 100));
      expect(c.selectedStrokes.single, same(b));
      c.deleteSelectedStrokes();
      expect(c.page.strokes.length, 2);
      c.undo();
      expect(ids(), original);
    });
  });

  group('Retirement', () {
    test('thinking / smooting custom are put into the face', () {
      c.setThinning(0.9);
      final s = draw(0, 100, 0);
      expect(s.thinning, 0.9);
      expect(s.smoothing, isNull, reason: 'sin cambios = valor por defecto');
      final json = Stroke.fromJson(s.toJson());
      expect(json.thinning, 0.9);
    });

    test('The confirmed figure\'s immutable.', () {
      final s = draw(0, 100, 0);
      expect(() => s.points.add(const StrokePoint(0, 0, 0.5)),
          throwsUnsupportedError);
    });
  });

  group('Page', () {
    test('clearPage and also removes text', () {
      c.addTextItem(const Offset(10, 10));
      c.clearPage();
      expect(c.page.textItems, isEmpty);
    });

    test('Retiring the activated layer', () {
      c.addLayer();
      expect(c.activeLayerIndex, 1);
      c.addPage();
      expect(c.activeLayerIndex, 0);
    });

    test('double page copies text and clone layers', () {
      c.addTextItem(const Offset(10, 10));
      c.duplicatePage();
      final dup = c.page;
      final src = c.pages[c.pageIndex - 1];
      expect(dup.textItems.length, 1);
      dup.layers.first.locked = true;
      expect(src.layers.first.locked, isFalse);
    });
  });

  group('applyOrderedSwap', () {
    test('Replace at place with an id', () {
      final list = ['a1', 'b1', 'c1'];
      applyOrderedSwap<String>(
        list,
        remove: [list[1]],
        add: ['b2'],
        idOf: (s) => s[0],
      );
      expect(list, ['a1', 'b2', 'c1']);
    });

    test('Reinserts by index', () {
      final list = ['a', 'c'];
      applyOrderedSwap<String>(
        list,
        remove: const [],
        add: ['b'],
        addAt: [1],
        idOf: (s) => s,
      );
      expect(list, ['a', 'b', 'c']);
    });
  });

  test('Page without layers creates a default', () {
    expect(Page.blank().layers.length, 1);
  });

  group('PDF y plantillas', () {
    test('insertPdfPages: a fixed sheet per page, reuses an empty', () {
      c.insertPdfPages([
        (path: '/tmp/p1.png', width: 1240, height: 1754),
        (path: '/tmp/p2.png', width: 1754, height: 1240),
      ]);
      expect(c.pageCount, 2);
      final t = c.pages.first.template;
      expect(t.isFinite, isTrue, reason: 'el PDF no se repite infinitamente');
      expect(t.sheetSize.width, 1191);
      expect(c.pages[1].template.sheetSize.height, lessThan(1191),
          reason: 'página apaisada conserva su proporción');
    });

    test('The size presets affect the sheet', () {
      c.setTemplate(const PageTemplate(
          type: TemplateType.sheet, customWidth: 1275, customHeight: 1650));
      expect(c.sheetSize, const Size(1275, 1650));
    });
  });

  group('Acciones destructivas', () {
    test('Clean page can be undone', () {
      draw(0, 100, 0);
      draw(0, 100, 50);
      final ids0 = ids();
      c.clearPage();
      expect(c.page.strokes, isEmpty);
      c.undo();
      expect(ids(), ids0);
    });

    test('To delete page offers to undo and restore them to their place', () {
      c.addPage();
      draw(0, 100, 0);
      final second = c.page;
      VoidCallback? undo;
      c.onUndoableNotice = (_, u) => undo = u;
      c.deleteCurrentPage();
      expect(c.pageCount, 1);
      undo!();
      expect(c.pageCount, 2);
      expect(c.pages[1], same(second));
    });

    test('double selection does not step on clipboard', () {
      draw(0, 100, 0);
      c.selectStrokeAt(const Offset(50, 0));
      c.duplicateSelectedStrokes();
      expect(c.page.strokes.length, 2);
      expect(c.hasClipboard, isFalse);
    });
  });

  group('Borrador: modos', () {
    test('complete pull removes whole pull', () {
      draw(0, 200, 0);
      c.setEraserMode(EraserMode.stroke);
      c.beginStroke(const Offset(100, 0), 0.5, tool: ToolType.eraser);
      c.endStroke();
      expect(c.page.strokes, isEmpty);
    });

    test('only highlight doesn\'t touch ink', () {
      draw(0, 200, 0); // tinta
      draw(0, 200, 0, tool: ToolType.highlighter);
      c.setEraserMode(EraserMode.highlighterOnly);
      c.beginStroke(const Offset(100, 0), 0.5, tool: ToolType.eraser);
      c.endStroke();
      expect(c.page.strokes.where((s) => s.tool == ToolType.pen).length, 1);
      expect(c.page.strokes.any((s) =>
          s.tool == ToolType.highlighter && s.points.length > 30), isFalse);
    });
  });

  group('Selection actions', () {
    Stroke selectLine() {
      final s = draw(0, 100, 0);
      c.selectStrokeAt(const Offset(50, 0));
      return s;
    }

    test('Recolor and Undo', () {
      final s = selectLine();
      draw(0, 100, 100);
      c.recolorSelection(const Color(0xFFFF0000));
      expect(c.page.strokes.first.colorValue, 0xFFFF0000);
      expect(c.page.strokes.first.id, s.id, reason: 'mismo sitio');
      c.undo();
      expect(c.page.strokes.first, same(s));
    });

    test('thickness scale selection', () {
      final s = selectLine();
      c.scaleSelectionThickness(2);
      expect(c.page.strokes.single.size, s.size * 2);
    });

    test('text and text with text box', () {
      selectLine();
      c.convertSelectionToText('Hola');
      expect(c.page.strokes, isEmpty);
      expect(c.page.textItems.single.text, 'Hola');
      c.undo();
      expect(c.page.strokes.length, 1);
      expect(c.page.textItems, isEmpty);
    });
  });

  group('Page navigation', () {
    test('siguiente/anterior y marcadores persistentes', () {
      c.addPage();
      c.addPage();
      c.goToPage(0);
      c.nextPage();
      expect(c.pageIndex, 1);
      c.previousPage();
      c.previousPage(); // no pasa de la primera
      expect(c.pageIndex, 0);
      c.toggleBookmark();
      final json = c.page.toJson();
      expect(json['bookmarked'], isTrue);
      expect(Page.fromJson(json).bookmarked, isTrue);
    });
  });

  group('Lace with images and text', () {
    void lassoAround(Rect r) {
      c.beginLasso(r.topLeft);
      for (final p in [r.topRight, r.bottomRight, r.bottomLeft]) {
        c.addLassoPoint(p);
      }
      c.endLasso();
    }

    setUp(() {
      draw(0, 100, 0);
      c.addImage(ImageItem(
          id: 'img', localPath: '/tmp/x.png', x: 50, y: 60, width: 40, height: 40));
      c.page.textItems.add(TextItem(id: 'txt', x: 50, y: 120, width: 80, text: 'Hola'));
      c.setTool(ToolType.lasso);
      lassoAround(const Rect.fromLTRB(-20, -20, 200, 160));
    });

    test('The strap select strokes, images and text', () {
      expect(c.selectionCount, 3);
      expect(c.selectedImages.single.id, 'img');
      expect(c.selectedTexts.single.id, 'txt');
    });

    test('move and Undo returns image and text to your site', () {
      final strokes = List.of(c.selectedStrokes);
      c.moveSelectedStrokes(const Offset(100, 0), before: strokes);
      c.commitMoveStrokes(strokes);
      expect(c.page.images.single.x, 150);
      expect(c.page.textItems.single.x, 150);
      c.undo();
      expect(c.page.images.single.x, 50);
      expect(c.page.textItems.single.x, 50);
    });

    test('remove selection and Undo everything restore', () {
      c.deleteSelectedStrokes();
      expect(c.page.strokes, isEmpty);
      expect(c.page.images, isEmpty);
      expect(c.page.textItems, isEmpty);
      c.undo();
      expect(c.page.strokes.length, 1);
      expect(c.page.images.single.id, 'img');
      expect(c.page.textItems.single.id, 'txt');
    });

    test('scale × 2 bigger image and text and undo that challenges in a step', () {
      final before = List.of(c.selectedStrokes);
      const pivot = Offset(50, 60); // centro de la imagen
      c.transformSelectedStrokes(scaleFactor: 2, rotationAngle: 0, pivotPoint: pivot);
      c.commitTransformSelection(before);

      final img = c.page.images.single;
      expect((img.x, img.y, img.width, img.height), (50.0, 60.0, 80.0, 80.0));
      final txt = c.page.textItems.single;
      expect(txt.y, 60 + (120 - 60) * 2);
      expect(txt.width, 160);
      expect(txt.fontSize, greaterThan(TextItem(id: 'x', x: 0, y: 0, width: 1, text: '').fontSize));

      c.undo();
      expect(c.page.images.single.width, 40);
      expect(c.page.textItems.single.width, 80);
      expect(c.page.textItems.single.y, 120);
    });

    test('Rotate 90 ° turn the image and move text without tipping', () {
      final before = List.of(c.selectedStrokes);
      c.transformSelectedStrokes(
          scaleFactor: 1, rotationAngle: pi / 2, pivotPoint: const Offset(50, 60));
      c.commitTransformSelection(before);
      expect(c.page.images.single.rotation, closeTo(pi / 2, 1e-9));
      final txt = c.page.textItems.single;
      // (50.120) turns 90 ° about (50.60) → (-10, 60).
      expect(txt.x, closeTo(-10, 1e-9));
      expect(txt.y, closeTo(60, 1e-9));
    });

    test('copies and paddles includes images and texts (new, selected ids)', () {
      c.copySelectedStrokes();
      c.pasteStrokes();
      expect(c.page.strokes.length, 2);
      expect(c.page.images.length, 2);
      expect(c.page.textItems.length, 2);
      expect(c.page.images.map((i) => i.id).toSet().length, 2);
      expect(c.selectedImages.single.id, isNot('img'));
      expect(c.selectedTexts.single.x, 50 + kPasteOffset);
      c.undo();
      expect(c.page.images.single.id, 'img');
      expect(c.page.textItems.single.id, 'txt');
    });

    test('Double does not step on the clipboard', () {
      c.clearLassoSelection();
      expect(c.hasClipboard, isFalse);
      lassoAround(const Rect.fromLTRB(-20, -20, 200, 160));
      c.duplicateSelectedStrokes();
      expect(c.page.images.length, 2);
      expect(c.hasClipboard, isFalse);
    });
  });

  group('Fitted bread with a fixed leaf', () {
    const viewport = Size(800, 1000);
    const sheet = Size(600, 800);

    test('A bigger sheet than the screen doesn\'t let them see more than the margin', () {
      // Scale 2: The sheet occupies 1200 × 1600 px.
      final t = CanvasController.clampSheetTranslate(
          const Offset(5000, -5000), 2, sheet, viewport);
      // Left border at 48 px at best and end border less than 48 px.
      expect(t.dx - 600, 48);
      expect(t.dy + 800, 1000 - 48);
    });

    test('a smaller leaf moves but does not come out of the screen', () {
      // Scale 0.5: The sheet occupies 300 × 400 px.
      final inside = CanvasController.clampSheetTranslate(
          const Offset(400, 500), 0.5, sheet, viewport);
      expect(inside, const Offset(400, 500));
      final out = CanvasController.clampSheetTranslate(
          const Offset(-900, 3000), 0.5, sheet, viewport);
      expect(out.dx - 150, 48);
      expect(out.dy + 200, 1000 - 48);
    });

    test('The controller clears the bread onto finite sheets only', () {
      c.viewportSize = viewport;
      c.setTemplate(const PageTemplate(type: TemplateType.sheet));
      c.fitView(viewport);
      c.panBy(const Offset(100000, 100000));
      final sheetRight = c.worldToViewport(
          Offset(-c.sheetSize.width / 2, 0), viewport);
      expect(sheetRight.dx, lessThanOrEqualTo(viewport.width));

      c.setTemplate(const PageTemplate(type: TemplateType.blank));
      c.setView(1, Offset.zero);
      c.panBy(const Offset(100000, 0));
      expect(c.translate.dx, 100000);
    });
  });

  group('Continuous movement between sheets', () {
    const viewport = Size(800, 1000);

    /// Two A4 sheets stacked and saw framed at first.
    void twoSheets() {
      c.viewportSize = viewport;
      c.setTemplate(const PageTemplate(type: TemplateType.sheet));
      c.addPage(); // hereda la hoja
      c.goToPage(0);
      c.fitView(viewport);
    }

    /// The place of the world (from today's page) that's at the centre.
    Offset centerWorld() => c.viewportToWorld(
        Offset(viewport.width / 2, viewport.height / 2), viewport);

    test('as you come down you get to the next sheet without leaping', () {
      twoSheets();
      final sheetH = c.sheetSize.height;
      final dy = sheetH + CanvasController.pageGap; // centro a centro
      final before = centerWorld();
      // Reapes the view to the centre of sheet 2.
      c.panBy(Offset(0, -dy * c.scale));
      expect(c.pageIndex, 1);
      // What's at the centre is the same point: and - dy on the new sheet.
      expect(centerWorld().dy, closeTo(before.dy + dy - dy, 1e-6));
      // And you can come back.
      c.panBy(Offset(0, dy * c.scale));
      expect(c.pageIndex, 0);
    });

    test('The view doesn\'t pass beyond the last sheet', () {
      twoSheets();
      c.panBy(const Offset(0, -1e6));
      expect(c.pageIndex, 1);
      final bottomOfLast = c.worldToViewport(Offset(0, c.sheetSize.height / 2), viewport);
      expect(bottomOfLast.dy, greaterThanOrEqualTo(viewport.height - 48 - 1e-6));
    });

    test('start writing on the sheet below makes it the current', () {
      twoSheets();
      final sheetH = c.sheetSize.height;
      // The point inside sheet 2, at coordinates of sheet 1.
      c.beginStroke(Offset(0, sheetH + CanvasController.pageGap), 0.5,
          tool: ToolType.pen);
      c.addStrokePoint(Offset(40, sheetH + CanvasController.pageGap), 0.5);
      c.endStroke();
      expect(c.pageIndex, 1);
      expect(c.pages[1].strokes, hasLength(1));
      expect(c.pages[1].strokes.single.points.first.y, closeTo(0, 1e-6));
      expect(c.pages[0].strokes, isEmpty);
    });

    test('changing page keeps the disposal of each', () {
      twoSheets();
      draw(-100, 100, 0);
      c.goToPage(1);
      expect(c.canUndo, isFalse, reason: 'la hoja 2 no tiene historial');
      c.goToPage(0);
      expect(c.canUndo, isTrue);
      c.undo();
      expect(c.page.strokes, isEmpty);
    });

    test('disabled: the leaf behaves as before (with no neighbours)', () {
      twoSheets();
      c.setContinuousScroll(false);
      expect(c.stackedNeighbors, isEmpty);
      c.panBy(const Offset(0, -1e6));
      expect(c.pageIndex, 0);
    });
  });

  test('tipple (thinking / snivering / streamline) still remains (issue # 10)', () async {
    SharedPreferences.setMockInitialValues({});
    c.setTool(ToolType.pen);
    c.setThinning(0.3);
    c.setSmoothing(0.9);
    c.setStreamline(0.1);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final c2 = CanvasController(StorageService(baseDir: tmp));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    c2.setTool(ToolType.pen);
    expect([c2.thinning, c2.smoothing, c2.streamline], [0.3, 0.9, 0.1]);
    c2.dispose();
  });

  test('resetStrokeSettings resets default tool values', () {
    c.setTool(ToolType.pen);
    c.setThinning(0.9);
    c.setSmoothing(0.1);
    c.setStreamline(0.9);
    c.resetStrokeSettings();
    expect([c.thinning, c.smoothing, c.streamline],
        [kDefaultThinning[ToolType.pen], kDefaultSmoothing[ToolType.pen], kDefaultStreamline[ToolType.pen]]);
  });
}
