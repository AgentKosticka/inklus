// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/canvas_controller.dart';
import 'package:inklus/models/image_item.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/services/image_service.dart';
import 'package:inklus/services/storage_service.dart';
import 'package:inklus/ui/canvas/drawing_canvas.dart';
import 'package:inklus/ui/editor/image_crop_overlay.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared_preferences/shared_preferences.dart';

/// Pictures under the pen and under a finger: the pen writes, a finger picks and handles.
void main() {
  late Directory tmp;
  late CanvasController c;
  const size = Size(800, 600);
  const middle = Offset(400, 300);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('inklus_image_input_');
    c = CanvasController(StorageService(baseDir: tmp))
      ..setHapticEnabled(false)
      ..setShapeDetection(false);
  });

  tearDown(() {
    c.dispose();
    tmp.deleteSync(recursive: true);
  });

  Future<void> pumpCanvas(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: DrawingCanvas(controller: c, imageService: ImageService())),
    ));
    await tester.pump();
  }

  Future<void> finish(WidgetTester tester) => tester.runAsync(c.flush);

  /// A picture 120 × 80 on screen around the middle of the view.
  ImageItem addPicture({double rotation = 0, bool locked = false}) {
    final at = c.viewportToWorld(middle, size);
    final item = ImageItem(
      id: 'pic',
      localPath: '/nowhere.png',
      x: at.dx,
      y: at.dy,
      width: 120 / c.scale,
      height: 80 / c.scale,
      rotation: rotation,
      locked: locked,
    );
    c.addImage(item);
    c.selectImage(null);
    return item;
  }

  Offset onScreen(Offset world) => world * c.scale + c.translate;

  Future<void> drag(WidgetTester tester, Offset from, Offset by, PointerDeviceKind kind) async {
    final g = await tester.startGesture(from, kind: kind);
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(from + by * (i / 10));
    }
    await g.up();
    await tester.pump();
  }

  testWidgets('a finger tap picks a picture and leaves no ink; a tap elsewhere lets go', (tester) async {
    await pumpCanvas(tester);
    addPicture();
    expect(c.tool, ToolType.pen);
    await tester.tapAt(middle);
    await tester.pump();
    expect(c.selectedImageId, 'pic');
    expect(c.page.strokes, isEmpty);
    await tester.tapAt(middle + const Offset(0, 200));
    await tester.pump();
    expect(c.selectedImageId, isNull);
    expect(c.page.strokes, isEmpty);
    await finish(tester);
  });

  testWidgets('the pen writes over a picture, picked or not', (tester) async {
    await pumpCanvas(tester);
    addPicture();
    await drag(tester, middle - const Offset(30, 0), const Offset(60, 0), PointerDeviceKind.stylus);
    expect(c.page.strokes, hasLength(1));
    expect(c.selectedImageId, isNull);

    c.selectImage('pic');
    final before = c.selectedImage!;
    await drag(tester, middle - const Offset(30, 10), const Offset(60, 0), PointerDeviceKind.stylus);
    expect(c.page.strokes, hasLength(2), reason: 'the pen does not move a picked picture');
    expect(c.page.images.single.x, before.x);
    expect(c.selectedImageId, isNull, reason: 'writing puts the menu away');
    await finish(tester);
  });

  testWidgets('a finger moves the picture it picked, as one undo step, without scrolling', (tester) async {
    await pumpCanvas(tester);
    final item = addPicture();
    await tester.tapAt(middle);
    await tester.pump();
    final view = c.translate;
    await drag(tester, middle, const Offset(80, 40), PointerDeviceKind.touch);
    final moved = c.page.images.single;
    expect(onScreen(Offset(moved.x, moved.y)).dx, greaterThan(middle.dx + 40));
    expect(c.translate, view);
    expect(c.page.strokes, isEmpty);
    c.undo();
    expect(c.page.images.single.x, item.x);
    await finish(tester);
  });

  testWidgets('with the pen-only setting a finger moves the picked picture, not the page', (tester) async {
    await pumpCanvas(tester);
    c.setFingerDrawing(false);
    final item = addPicture();
    await tester.tapAt(middle);
    await tester.pump();
    expect(c.selectedImageId, 'pic');
    final view = c.translate;
    await drag(tester, middle, const Offset(80, 40), PointerDeviceKind.touch);
    expect(c.translate, view);
    expect(c.page.images.single.x, greaterThan(item.x));
    // Beside the picture the same finger scrolls the page.
    await drag(tester, middle + const Offset(0, 200), const Offset(0, -60), PointerDeviceKind.touch);
    expect(c.translate, isNot(view));
    await finish(tester);
  });

  testWidgets('ink over a locked picture can still be picked with the select tool', (tester) async {
    await pumpCanvas(tester);
    addPicture(locked: true);
    await drag(tester, middle - const Offset(30, 0), const Offset(60, 0), PointerDeviceKind.stylus);
    expect(c.page.strokes, hasLength(1));
    c.setTool(ToolType.select);
    await tester.pump();
    final pen = await tester.startGesture(middle, kind: PointerDeviceKind.stylus);
    await pen.up();
    await tester.pump();
    expect(c.selectedStrokes, hasLength(1));
    expect(c.selectedImageId, isNull);
    // Off the ink, the press picks the locked picture so it can be unlocked.
    c.clearLassoSelection();
    final off = await tester.startGesture(middle + const Offset(0, 30), kind: PointerDeviceKind.stylus);
    await off.up();
    await tester.pump();
    expect(c.selectedImageId, 'pic');
    await finish(tester);
  });

  testWidgets('a finger tap with the pen-only setting picks a picture too', (tester) async {
    await pumpCanvas(tester);
    c.setFingerDrawing(false);
    addPicture();
    await tester.tapAt(middle);
    await tester.pump();
    expect(c.selectedImageId, 'pic');
    await finish(tester);
  });

  testWidgets('a locked picture can be picked but not moved or lassoed', (tester) async {
    await pumpCanvas(tester);
    final item = addPicture(locked: true);
    await tester.tapAt(middle);
    await tester.pump();
    expect(c.selectedImageId, 'pic');
    c.setTool(ToolType.select);
    await tester.pump();
    await drag(tester, middle, const Offset(80, 40), PointerDeviceKind.stylus);
    expect(c.page.images.single.x, item.x);
    c.selectAll();
    expect(c.selectedImages, isEmpty);
    c.setImageLocked(c.page.images.single, false);
    c.selectAll();
    expect(c.selectedImages, hasLength(1));
    await finish(tester);
  });

  testWidgets('the resize handle of a turned picture keeps the opposite corner in place', (tester) async {
    await pumpCanvas(tester);
    final item = addPicture(rotation: pi / 2);
    c.setTool(ToolType.select);
    c.selectImage('pic');
    await tester.pump();
    final handle = onScreen(item.resizeHandle);
    // Turned a quarter, the drawn bottom right corner is below and left of the centre.
    expect(handle.dx, lessThan(middle.dx));
    expect(handle.dy, greaterThan(middle.dy));
    final anchor = item.corners[0];
    await drag(tester, handle, const Offset(-30, 45), PointerDeviceKind.stylus);
    final resized = c.page.images.single;
    expect(resized.width, greaterThan(item.width * 1.2));
    expect(resized.width / resized.height, closeTo(item.width / item.height, 1e-6));
    expect((resized.corners[0] - anchor).distance, lessThan(1e-6));
    expect(resized.rotation, item.rotation);
    await finish(tester);
  });

  testWidgets('the rotate handle of a turned picture is where it is drawn', (tester) async {
    await pumpCanvas(tester);
    final item = addPicture(rotation: pi / 2);
    c.setTool(ToolType.select);
    c.selectImage('pic');
    await tester.pump();
    final handle = onScreen(item.rotateHandle(33 / c.scale));
    expect(handle.dx, greaterThan(middle.dx + 40), reason: 'to the right of a quarter-turned picture');
    await drag(tester, handle, const Offset(0, 60), PointerDeviceKind.stylus);
    expect(c.page.images.single.rotation, greaterThan(item.rotation + 0.2));
    expect(c.page.images.single.x, item.x);
    await finish(tester);
  });

  test('cropping keeps the kept part where it was and can be widened again', () {
    final item = ImageItem(id: 'pic', localPath: 'p', x: 10, y: 20, width: 200, height: 100, rotation: 0.4);
    c.addImage(item);
    c.beginImageCrop(item);
    expect(c.croppingImageId, 'pic');
    // The right half.
    const half = Rect.fromLTRB(0.5, 0, 1, 1);
    final where = item.toWorld(const Offset(50, 0));
    c.endImageCrop(half);
    expect(c.croppingImageId, isNull);
    final cropped = c.page.images.single;
    expect(cropped.crop, half);
    expect(cropped.width, closeTo(100, 1e-9));
    expect(cropped.height, closeTo(100, 1e-9));
    expect((Offset(cropped.x, cropped.y) - where).distance, lessThan(1e-9));

    // Back to the whole picture: the same picture as before.
    c.beginImageCrop(cropped);
    c.endImageCrop(ImageItem.fullCrop);
    final whole = c.page.images.single;
    expect(whole.crop, isNull);
    expect(whole.width, closeTo(200, 1e-9));
    expect((Offset(whole.x, whole.y) - const Offset(10, 20)).distance, lessThan(1e-9));
    c.undo();
    expect(c.page.images.single.crop, half);
    c.undo();
    expect(c.page.images.single.crop, isNull);
  });

  test('the crop frame stays inside the picture and above its smallest size', () {
    final item = ImageItem(id: 'pic', localPath: 'p', x: 0, y: 0, width: 200, height: 100, rotation: pi / 2);
    final frame = CropFrame(item);
    var crop = ImageItem.fullCrop;
    // Along the picture's own x axis, which a quarter turn points down the page.
    crop = frame.drag(crop, 0, const Offset(0, 50), minWorld: 20);
    expect(crop.left, closeTo(0.25, 1e-9));
    expect(crop.top, closeTo(0, 1e-9));
    crop = frame.drag(crop, 0, const Offset(0, 5000), minWorld: 20);
    expect(crop.width, closeTo(0.1, 1e-9));
    crop = frame.drag(crop, null, const Offset(0, -5000), minWorld: 20);
    expect(crop.left, 0);
    expect(crop.width, closeTo(0.1, 1e-9));
    crop = frame.drag(crop, 2, const Offset(-5000, 5000), minWorld: 20);
    expect(crop.right, 1);
    expect(crop.bottom, 1);
  });
}
