// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:flutter/services.dart';

import '../../constants.dart';
import '../../l10n/l10n.dart';
import '../../logic/canvas_controller.dart';
import '../../logic/palm_rejection.dart';
import '../../logic/snap_guides.dart';
import '../../logic/stroke_engine.dart';
import '../../models/image_item.dart';
import '../../models/page.dart';
import '../../models/stroke.dart';
import '../../services/image_service.dart';
import '../editor/editor_shortcuts.dart';
import '../widgets/text_edit_overlay.dart';
import 'canvas_overlays.dart';
import 'dark_canvas.dart';
import 'world_painter.dart';
import 'construction_tools.dart';

// Reused pints for the active layer (avoid frame allotments).
final Paint _eraserCursorFillPaint = Paint()
  ..color = const Color(0x40FFFFFF)
  ..style = PaintingStyle.fill;
final Paint _eraserCursorStrokePaint = Paint()
  ..color = const Color(0x99000000)
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1.5;
final Paint _cursorPaint = Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1;
final Paint _selectionFillPaint = Paint()
  ..color = const Color(0xFF009688).withValues(alpha: 0.25)
  ..style = PaintingStyle.fill;

/// Color of selection of strokes (tidal) and other than that of images (blue).
const Color _strokeSelectionColor = Color(0xFF009688);

/// ------------------------------------------------------------------- CONFIRMADA CAPA (base)
///
/// Stretch paint + images + prints already confirmed. It's inside a [RepaintBoundary] and its
/// `shouldRepaint` Fasse returns when only the figure was moved into progress, so that the GpU
/// re-uses the pitted layer and does not repaint the complete canvas at every frame of the active
/// figure.
///
/// ** Pan / zoom by composition **: with [viewGesture] and with a few million strokes that was
/// throwing up the fps).[ViewSnapshot]) at the start of the gesture and its drawing transformed and
/// only the fringes that the gesture leaves undisclosed are painted. If the zoom moves far from the
/// instant, it's taken again and at the release it's repelled with netititida.
class CanvasPainter extends CustomPainter {
  final Page page;
  final int contentVersion;
  final Size sheetSize;
  final Map<String, ui.Image> imageCache;
  final int imageCacheVersion;
  final double scale;
  final Offset translate;
  final bool isDark;

  /// The page is shown dark: it is painted through a [DarkCanvas].
  final bool darkPage;

  /// There's a move / zoom gesture currently under way.
  final bool viewGesture;

  /// Instantaneous shared with frames (lives at the State of the canvas).
  final ViewSnapshot? snapshot;
  final double devicePixelRatio;

  /// Roamed neighbouring sheets (continuous displacement): they are painted up and down to today's,
  /// moved `dy` in the world.
  final List<({Page page, double dy})> neighbors;

  /// Reproduction of currently occurring audio (see `paintWorld(replayUntil:)`).
  final int? replayUntil;

  CanvasPainter({
    required this.page,
    required this.contentVersion,
    this.replayUntil,
    required this.sheetSize,
    required this.imageCache,
    this.imageCacheVersion = 0,
    required this.scale,
    required this.translate,
    this.isDark = false,
    this.darkPage = false,
    this.viewGesture = false,
    this.snapshot,
    this.devicePixelRatio = 1,
    this.neighbors = const [],
  });

  /// Zoom ratio with respect to the instant from which it is re-taken (beyond it looks blurry or
  /// scattering too much).
  static const double _maxSnapshotZoomDrift = 1.6;

  static final Paint _snapshotPaint = Paint()..filterQuality = FilterQuality.low;

  /// Past this share of the view left uncovered by the kept picture during a long scroll, a new
  /// picture is taken: what it does not cover has to be painted afresh on every frame.
  static const double _maxUncovered = 0.25;

  @override
  void paint(Canvas canvas, Size size) {
    final snap = snapshot;
    if (!viewGesture || snap == null || size.isEmpty) {
      snap?.clear();
      _paintLive(canvas, Offset.zero & size, scale, translate);
      return;
    }

    final key = Object.hash(page, contentVersion, imageCacheVersion, isDark, darkPage,
        replayUntil, sheetSize, size, devicePixelRatio,
        Object.hashAll(neighbors.map((n) => n.page)));
    final view = Offset.zero & size;
    Rect coverOf(ViewSnapshot s) {
      final k = scale / s.scale;
      return Rect.fromLTWH(
        translate.dx - s.translate.dx * k,
        translate.dy - s.translate.dy * k,
        size.width * k,
        size.height * k,
      );
    }

    var stale = snap.image == null || snap.key != key;
    if (!stale) {
      final drift = scale / snap.scale;
      stale = drift > _maxSnapshotZoomDrift || drift < 1 / _maxSnapshotZoomDrift;
      // (Zoomed out, the picture cannot cover the view however it is taken.)
      if (!stale && drift >= 1) {
        final covered = view.intersect(coverOf(snap));
        final area =
            covered.width <= 0 || covered.height <= 0 ? 0.0 : covered.width * covered.height;
        stale = area < (1 - _maxUncovered) * size.width * size.height;
      }
    }
    if (stale) _capture(snap, key, size);

    final image = snap.image!;
    final cover = coverOf(snap);
    for (final strip in uncoveredStrips(view, cover)) {
      canvas.save();
      canvas.clipRect(strip);
      _paintLive(canvas, strip, scale, translate);
      canvas.restore();
    }
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      cover,
      _snapshotPaint,
    );
  }

  /// Rastere the current view at [snap] (at screen density).
  void _capture(ViewSnapshot snap, int key, Size size) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(devicePixelRatio);
    _paintLive(canvas, Offset.zero & size, scale, translate);
    final picture = recorder.endRecording();
    snap.replace(
      picture.toImageSync(
        (size.width * devicePixelRatio).ceil(),
        (size.height * devicePixelRatio).ceil(),
      ),
      key: key,
      scale: scale,
      translate: translate,
    );
    picture.dispose();
  }

  /// He paints the world in the area [screenRect] from the screen (including cueling).
  void _paintLive(Canvas into, Rect screenRect, double scale, Offset translate) {
    // A dark page is painted in its own colours from the start (see [DarkCanvas]).
    final canvas = darkPage ? DarkCanvas(into) : into;
    canvas.save();
    canvas.translate(translate.dx, translate.dy);
    canvas.scale(scale);
    final visible = Rect.fromLTRB(
      (screenRect.left - translate.dx) / scale,
      (screenRect.top - translate.dy) / scale,
      (screenRect.right - translate.dx) / scale,
      (screenRect.bottom - translate.dy) / scale,
    );
    // First neighbours (only if they look), the current top. The desk paints only the first drawn
    // sheet.
    var desk = true;
    for (final n in neighbors) {
      final nSize = n.page.template.sheetSize;
      final shifted = visible.shift(Offset(0, -n.dy));
      if (!shifted.overlaps(Rect.fromCenter(
          center: Offset.zero, width: nSize.width, height: nSize.height).inflate(24))) {
        continue;
      }
      canvas.save();
      canvas.translate(0, n.dy);
      paintWorld(
        canvas,
        visibleWorldRect: shifted,
        page: n.page,
        sheetSize: nSize,
        imageCache: imageCache,
        isDark: isDark,
        viewScale: scale,
        paintDesk: desk,
      );
      desk = false;
      canvas.restore();
    }
    paintWorld(
      canvas,
      visibleWorldRect: visible,
      page: page,
      sheetSize: sheetSize,
      imageCache: imageCache,
      isDark: isDark,
      viewScale: scale,
      paintDesk: desk,
      replayUntil: replayUntil,
    );
    canvas.restore();
  }

  /// Parties [view] that does not cover [cover] (up to 4 unoverlap).
  @visibleForTesting
  static List<Rect> uncoveredStrips(Rect view, Rect cover) {
    final c = view.intersect(cover);
    if (c.width <= 0 || c.height <= 0) return [view];
    return [
      if (c.top > view.top) Rect.fromLTRB(view.left, view.top, view.right, c.top),
      if (c.bottom < view.bottom)
        Rect.fromLTRB(view.left, c.bottom, view.right, view.bottom),
      if (c.left > view.left) Rect.fromLTRB(view.left, c.top, c.left, c.bottom),
      if (c.right < view.right) Rect.fromLTRB(c.right, c.top, view.right, c.bottom),
    ];
  }

  @override
  bool shouldRepaint(CanvasPainter oldDelegate) =>
      oldDelegate.page != page ||
      oldDelegate.contentVersion != contentVersion ||
      oldDelegate.replayUntil != replayUntil ||
      oldDelegate.sheetSize != sheetSize ||
      oldDelegate.scale != scale ||
      oldDelegate.translate != translate ||
      oldDelegate.imageCache != imageCache ||
      oldDelegate.imageCacheVersion != imageCacheVersion ||
      oldDelegate.isDark != isDark ||
      oldDelegate.darkPage != darkPage ||
      oldDelegate.viewGesture != viewGesture ||
      oldDelegate.devicePixelRatio != devicePixelRatio ||
      !listEquals(oldDelegate.neighbors.map((n) => n.page).toList(),
          neighbors.map((n) => n.page).toList());
}

/// Rast snapshots of the confirmed layer used during a gesture of bread / zoom (see
/// [CanvasPainter]). The State keeps it from the canvas and gets free at the end of the gesture.
class ViewSnapshot {
  ui.Image? image;

  /// Hash of the contents with which you were taken (page, version, theme, size).
  int? key;

  /// A light with which she was taken.
  double scale = 1;
  Offset translate = Offset.zero;

  void replace(
    ui.Image newImage, {
    required int key,
    required double scale,
    required Offset translate,
  }) {
    image?.dispose();
    image = newImage;
    this.key = key;
    this.scale = scale;
    this.translate = translate;
  }

  void clear() {
    image?.dispose();
    image = null;
    key = null;
  }
}

/// ------------------------------------------------------------------- ACTIVE CAPA
///
/// Reprints the step into progress, the draft cursor and the selection of images. It reprints at
/// every frame without invalidating the confirmed layer.
/// ---------------------------------------------------------------------------------------------------

class ActiveLayerPainter extends CustomPainter {
  final CanvasController controller;
  final Map<String, ui.Image> imageCache;
  final bool darkPage;

  ActiveLayerPainter({required this.controller, required this.imageCache, this.darkPage = false});

  static void _drawDashes(Canvas canvas, Path path, Paint paint, double dash, double gap) {
    final dashes = Path();
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        dashes.addPath(metric.extractPath(d, min(d + dash, metric.length)), Offset.zero);
      }
    }
    canvas.drawPath(dashes, paint);
  }

  @override
  void paint(Canvas into, Size size) {
    // On a dark page the ink in progress, the selection and the tools go down in the colours the
    // page shows, like the page itself.
    final canvas = darkPage ? DarkCanvas(into) : into;
    final scale = controller.scale;
    final translate = controller.translate;
    final active = controller.activeStroke;
    final eraserPath = controller.activeEraserPath;

    canvas.save();
    canvas.translate(translate.dx, translate.dy);
    canvas.scale(scale);

    // If the template is finite, cut the active and select the area of the sheet so that the user
    // sees where to write.
    final template = controller.page.template;
    if (template.isFinite) {
      final sheetRect = Rect.fromCenter(
        center: Offset.zero,
        width: controller.sheetSize.width,
        height: controller.sheetSize.height,
      );
      canvas.clipRect(sheetRect);
    }

    // I'm up to date.
    if (active != null) {
      paintActiveStroke(canvas, active);
    }

    // Links to other pages: Unfocused (screen only).
    if (controller.page.links.isNotEmpty) {
      final linkPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 / scale
        ..color = const Color(0x661E88E5);
      for (final l in controller.page.links) {
        canvas.drawRRect(RRect.fromRectAndRadius(l.rect.inflate(4 / scale), Radius.circular(6 / scale)), linkPaint);
      }
    }

    // Laser pointer: Red stele that fades (isn't saved).
    _paintLaser(canvas, controller, scale);

    // Retiring strap (tipstick strap).
    final lassoPath = controller.lassoPath;
    if (lassoPath.length >= 2) {
      final path = Path()..moveTo(lassoPath.first.dx, lassoPath.first.dy);
      for (var i = 1; i < lassoPath.length; i++) {
        path.lineTo(lassoPath[i].dx, lassoPath[i].dy);
      }
      // A rope being thrown, not a pen line: a dashed loop over the area it will catch, the
      // knot where it started, and a thin thread showing how the loop closes if the pen lifts now.
      canvas.drawPath(
        Path.from(path)..close(),
        Paint()..color = _strokeSelectionColor.withValues(alpha: 0.07),
      );
      final rope = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = _strokeSelectionColor
        ..strokeWidth = 2.4 / scale;
      _drawDashes(canvas, path, rope, 9 / scale, 6.5 / scale);
      _drawDashes(
        canvas,
        Path()
          ..moveTo(lassoPath.last.dx, lassoPath.last.dy)
          ..lineTo(lassoPath.first.dx, lassoPath.first.dy),
        rope
          ..strokeWidth = 1.2 / scale
          ..color = _strokeSelectionColor.withValues(alpha: 0.55),
        2.5 / scale,
        5 / scale,
      );
      canvas.drawCircle(lassoPath.first, 5.5 / scale, Paint()..color = Colors.white);
      canvas.drawCircle(
        lassoPath.first,
        5.5 / scale,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 / scale
          ..color = _strokeSelectionColor,
      );
      canvas.drawCircle(lassoPath.first, 2 / scale, Paint()..color = _strokeSelectionColor);
    }

    // Reg selection: highlighted strokes and box of all selection (also images and text boxes).
    final selectedStrokes = controller.selectedStrokes;
    if (controller.hasLassoSelection) {
      for (final point in controller.selectedGeometryPoints) {
        canvas.drawCircle(point, 9 / scale, _selectionFillPaint);
      }
      for (final stroke in selectedStrokes) {
        if (StrokeEngine.outlineFor(stroke).length < 3) continue;
        canvas.drawPath(StrokeEngine.pathFor(stroke), _selectionFillPaint);
      }
      // Stretch box (marching ants) and scale / rotation handles (for all selection: strokes,
      // images and text).
      if (!controller.selectionBoundsAll.isEmpty) {
        final h = controller.selectionHandles;
        drawMarchingAnts(canvas, h.frame, scale);
        final fill = Paint()..color = _strokeSelectionColor;
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 / scale
          ..color = Colors.white;
        canvas.drawCircle(h.scale, h.radius, fill);
        canvas.drawCircle(h.scale, h.radius, ring);
        canvas.drawLine(h.frame.topCenter, h.rotate,
            Paint()..color = _strokeSelectionColor..strokeWidth = 2 / scale);
        canvas.drawCircle(h.rotate, h.radius, fill);
        canvas.drawCircle(h.rotate, h.radius, ring);
      }
    }

    // Image selection (Redimensioner and Rotation).
    final selectedId = controller.selectedImageId;
    // While it is being cropped the crop overlay draws its own frame.
    if (selectedId != null && controller.croppingImageId == null) {
      for (final item in controller.page.images) {
        if (item.id != selectedId) continue;
        // The frame and its handles turn with the picture, from the same geometry the touch
        // test uses.
        final c = item.corners;
        final frame = Path()..addPolygon(c, true);
        final line = Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 2.5 / scale
          ..color = kAccentColor;
        canvas.drawPath(frame, line);
        if (item.locked) break;
        final r = 11 / scale;
        final fill = Paint()..color = kAccentColor;
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 / scale
          ..color = Colors.white;
        final rotHandle = item.rotateHandle(r * 3);
        canvas.drawLine(item.topCenter, rotHandle, line..strokeWidth = 2 / scale);
        for (final handle in [item.resizeHandle, rotHandle]) {
          canvas.drawCircle(handle, r, fill);
          canvas.drawCircle(handle, r, ring);
        }
        break;
      }
    }

    // - - Magnetic guides (snap) - in world space.
    if (controller.snapVerticalGuides.isNotEmpty ||
        controller.snapHorizontalGuides.isNotEmpty) {
      final guidePaint = Paint()
        ..color = kAccentColor.withValues(alpha: 0.6)
        ..strokeWidth = 1.5 / scale
        ..style = PaintingStyle.stroke;
      for (final x in controller.snapVerticalGuides) {
        canvas.drawLine(Offset(x, -10000), Offset(x, 10000), guidePaint);
      }
      for (final y in controller.snapHorizontalGuides) {
        canvas.drawLine(Offset(-10000, y), Offset(10000, y), guidePaint);
      }
    }

    canvas.restore();

    // ---- Virtual rule (drawn from screen space with its own save / restore) ----
    if (controller.rulerEnabled) {
      canvas.save();
      drawRuler(canvas, controller, size);
      canvas.restore();
    }

    // ---- Lupa (drawn from screen space with its own save / restore) ----
    if (controller.magnifierEnabled && controller.isDrawing) {
      canvas.save();
      drawMagnifier(canvas, controller, size, imageCache);
      canvas.restore();
    }

    // ---- Draft Cursor (screen space, constant size) ----
    if (eraserPath.isNotEmpty) {
      final last = eraserPath.last;
      final screen = last * scale + translate;
      final radius = controller.eraserRadius * scale;
      canvas.drawCircle(screen, radius, _eraserCursorFillPaint);
      canvas.drawCircle(screen, radius, _eraserCursorStrokePaint);
    } else if (active != null && active.points.isNotEmpty) {
      // A small cursor that shows the current thickness of the tip.
      final last = active.points.last.offset;
      final screen = last * scale + translate;
      final r = (active.size * scale) / 2;
      _cursorPaint.color = active.color.withValues(alpha: 0.25);
      canvas.drawCircle(screen, r, _cursorPaint);
    }
  }

  @override
  bool shouldRepaint(ActiveLayerPainter oldDelegate) => true;

  static final Paint _laserGlow = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
  static final Paint _laserCore = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  /// Draw the laser stamp: each segment with opacity depending on its age.
  static void _paintLaser(Canvas canvas, CanvasController c, double scale) {
    final trail = c.laserTrail;
    if (trail.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final fade = CanvasController.laserFade.inMilliseconds;
    _laserGlow.strokeWidth = 14 / scale;
    _laserCore.strokeWidth = 5 / scale;
    for (var i = 1; i < trail.length; i++) {
      final age = (now - trail[i].t).clamp(0, fade);
      final alpha = 1 - age / fade;
      if (alpha <= 0) continue;
      _laserGlow.color = const Color(0xFFFF1744).withValues(alpha: 0.35 * alpha);
      _laserCore.color = const Color(0xFFFF5252).withValues(alpha: alpha);
      canvas.drawLine(trail[i - 1].point, trail[i].point, _laserGlow);
      canvas.drawLine(trail[i - 1].point, trail[i].point, _laserCore);
    }
  }
}

/// ------------------------------------------------------------------- LIENZO
///
/// Events architecture: - A [Listener] Fairy gets ALL the pointer events and decides if
///   draw (stylus, mouse or finger if activated) or ignore them (palm rejection: any `touch` while
///   a stylus is in contact it's completely discarded).
/// - A [GestureDetector] with scale callbacks manages ONLY the zoom / bread
///   with two fingers. Never interferes with the writing: it's ignored while the stylus's active or
///   with a single finger.
/// ---------------------------------------------------------------------------
class DrawingCanvas extends StatefulWidget {
  final CanvasController controller;
  final ImageService imageService;

  /// Night write mode: inverts light from the canvas (keeps tone) only on screen and export does
  /// not change.
  final bool nightMode;

  /// Open "Go to Page" (shortcut Ctrl + G). Optional.
  final VoidCallback? onGoToPage;
  final VoidCallback? onSearch;

  const DrawingCanvas({
    super.key,
    required this.controller,
    required this.imageService,
    this.nightMode = false,
    this.onGoToPage,
    this.onSearch,
  });

  @override
  State<DrawingCanvas> createState() => _DrawingCanvasState();
}

class _DrawingCanvasState extends State<DrawingCanvas> {
  Size _viewport = Size.zero;

  // Stretch status.
  int? _drawingPointer;

  /// A currently occurring bread / zoom gift. It's a notifier for the confirmed layer to change to
  /// the instant (and get back to clear at drop) without rebuilding the whole screen.
  final ValueNotifier<bool> _viewGesture = ValueNotifier(false);
  bool get _transforming => _viewGesture.value;
  set _transforming(bool value) => _viewGesture.value = value;

  /// Instantaneous layer confirmed during bread / zoom.
  final ViewSnapshot _viewSnapshot = ViewSnapshot();

  @override
  void dispose() {
    _viewGesture.dispose();
    _viewSnapshot.clear();
    super.dispose();
  }

  /// Palm Rejection (supported / close pencil, big contact).
  final PalmRejection _palm = PalmRejection();

  /// Fingers currently on the page, on any layer.
  final Set<int> _fingers = {};
  final ValueNotifier<Set<int>> _fingersDown = ValueNotifier(const {});

  void _fingerUp(int pointer) {
    _fingerAt.remove(pointer);
    if (_fingers.remove(pointer)) _fingersDown.value = {..._fingers};
    if (!_splitPinch && _splitPinching) {
      _splitPinching = false;
      _transforming = false;
    }
  }

  /// Where each finger on the page is, whichever layer it landed on.
  final Map<int, Offset> _fingerAt = {};

  /// Two fingers pinch, but only one of them landed here: the other is on a point or a line of
  /// a construction, which belongs to the geometry layer above. Neither layer sees a pinch then,
  /// so it is carried out from here, where both fingers are known.
  bool get _splitPinch =>
      _fingerAt.length == 2 &&
      _touchPointers.length == 1 &&
      _rejectedPointers.isEmpty &&
      _rulerPointers.isEmpty &&
      !_palm.stylusDown;
  bool _splitPinching = false;

  void _fingerDown(PointerDownEvent e) {
    if (e.kind != PointerDeviceKind.touch) return;
    _fingers.add(e.pointer);
    _fingerAt[e.pointer] = e.localPosition;
    _fingersDown.value = {..._fingers};
    if (!_splitPinch) return;
    // What the one finger here had begun on its own (a dot of ink, a scroll, a picture being
    // moved) is not what two fingers mean.
    final c = widget.controller;
    if (c.isDrawing && _touchPointers.contains(_drawingPointer)) {
      c.cancelStroke();
      _drawingPointer = null;
    }
    if (_movingImage || _resizingImage || _rotatingImage) _cancelImageGesture();
    if (_movingStrokes) _cancelStrokeMove();
    _tapStart = null;
    _twoFingerStartTime = null;
  }

  void _fingerMove(PointerMoveEvent e) {
    final before = _fingerAt[e.pointer];
    if (before == null) return;
    if (!_splitPinch) {
      _fingerAt[e.pointer] = e.localPosition;
      return;
    }
    final other = _fingerAt.entries.firstWhere((f) => f.key != e.pointer).value;
    _fingerAt[e.pointer] = e.localPosition;
    final span = (before - other).distance;
    if (span < 1) return;
    final c = widget.controller;
    if (!_splitPinching) {
      _splitPinching = true;
      _beginTransform(2);
    }
    final zoom = (c.scale * (e.localPosition - other).distance / span).clamp(kMinZoom, kMaxZoom);
    // The point of the page between the fingers stays between them.
    final focus = c.viewportToWorld((before + other) / 2, _viewport);
    c.setView(zoom, (e.localPosition + other) / 2 - focus * zoom);
  }

  /// Finger's knickers and clawks as a palm.
  final Set<int> _touchPointers = {};
  final Set<int> _rejectedPointers = {};

  /// Fingers that are manipulating the rule (on-screen).
  final Map<int, Offset> _rulerPointers = {};
  Map<int, Offset> _rulerGrab = {};
  Offset _rulerGrabCenter = Offset.zero;
  double _rulerGrabAngle = 0;

  // Reprocessing gesture (zoom / bread).
  double _startScale = 1;
  Offset _startTranslate = Offset.zero;
  DateTime? _transformStartTime;
  int _gesturePointerCount = 0;
  double _prevGestureScale = 1;

  // Image interaction (select tool).
  bool _movingImage = false;
  bool _resizingImage = false;
  bool _rotatingImage = false;
  ImageItem? _imageGestureOriginal;
  Offset _imageGestureStartWorld = Offset.zero;
  Rect _imageGestureStartRect = Rect.zero;
  double _imageGestureStartRotation = 0;

  // shortcut: touch with two fingers = undo
  DateTime? _twoFingerStartTime;
  bool _twoFingerMoved = false;

  // -- -- Transform selection -- --
  bool _scalingSelection = false;
  bool _rotatingSelection = false;
  double _transformStartDist = 1;
  double _transformStartAngle = 0;
  Rect _transformSelectionBounds = Rect.zero;
  List<Stroke> _transformStrokesBefore = [];

  // ---- To move select strokes (select tool) ----
  bool _movingStrokes = false;
  Offset _strokeMoveStartWorld = Offset.zero;
  List<Stroke> _strokesBeforeMove = [];

  /// The complete move of the gesture to move selection currently under way.
  Offset _strokeMoveDelta = Offset.zero;

  /// First finger supported (to recognize a short touch).
  ({int pointer, Offset pos, DateTime at})? _tapStart;

  /// The pencil's point floating (coordinates of the vision) and if it would erase.

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _viewport = constraints.biggest;
        widget.controller.viewportSize = _viewport;
        if (widget.controller.viewNeedsInit) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              widget.controller.ensureViewInitialized(_viewport);
            }
          });
        }
        _ensureImagesDecoded();

        return Semantics(
          label: Localizations.of<AppLocalizations>(context, AppLocalizations)
              ?.canvasSemantics,
          container: true,
          child: Focus(
          autofocus: true,
          onKeyEvent: (node, event) => EditorShortcuts.handle(
            event,
            widget.controller,
            onGoToPage: widget.onGoToPage,
            onSearch: widget.onSearch,
          ),
          // The text overlay is HERMANO of Listen.Otherwise, the touches at his bar / field would
          // also get to the canvas.
          // Counts every finger on the page, whichever layer it landed on, so the geometry layer
          // notices a second finger that went to the canvas (a pinch that began on a point).
          child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: _fingerDown,
          onPointerMove: _fingerMove,
          onPointerUp: (e) => _fingerUp(e.pointer),
          onPointerCancel: (e) => _fingerUp(e.pointer),
          child: Stack(
            fit: StackFit.expand,
            children: [
          MouseRegion(
          opaque: false,
          child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onPointerDown,
          onPointerHover: _onPointerHover,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerUp,
          onPointerCancel: _onPointerCancel,
          onPointerSignal: _onPointerSignal,
          onPointerPanZoomStart: (_) => _lastPanZoomScale = 1,
          onPointerPanZoomUpdate: _onPanZoomUpdate,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            onScaleEnd: (_) => _transforming = false,
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Reported plate, pitted by RepaintBoundary.
                  RepaintBoundary(
                    child: ListenableBuilder(
                      listenable: Listenable.merge([widget.controller, _viewGesture]),
                      builder: (context, _) {
                        return CustomPaint(
                          size: Size.infinite,
                          painter: CanvasPainter(
                            viewGesture: _viewGesture.value,
                            snapshot: _viewSnapshot,
                            devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                            neighbors: widget.controller.stackedNeighbors,
                            page: widget.controller.page,
                            contentVersion: widget.controller.contentVersion,
                            replayUntil: widget.controller.replayUntil,
                            sheetSize: widget.controller.sheetSize,
                            imageCache: widget.imageService.cache,
                            imageCacheVersion: widget.imageService.cache.version,
                            scale: widget.controller.scale,
                            translate: widget.controller.translate,
                            // The dark page turns every colour it paints, so it starts from the light desk.
                            isDark: !widget.nightMode && Theme.of(context).brightness == Brightness.dark,
                            darkPage: widget.nightMode,
                          ),
                        );
                      },
                    ),
                  ),
                  // Active layer (currently in place, cursor, selection).
                  ListenableBuilder(
                    listenable: widget.controller,
                    builder: (context, _) => CustomPaint(
                      size: Size.infinite,
                      painter: ActiveLayerPainter(
                        controller: widget.controller,
                        imageCache: widget.imageService.cache,
                        darkPage: widget.nightMode,
                      ),
                    ),
                  ),
                ],
              ),  // Stack
            ),    // ClipRect
          ),      // GestureDetector
          ),      // Listener
          ),      // MouseRegion
              ListenableBuilder(listenable: widget.controller, builder: (_, _) => ConstructionTools(
                key: ValueKey((widget.controller, widget.controller.toolRevision)), controller: widget.controller,
                palm: _palm, fingersDown: _fingersDown)),
              ClipRect(child: TextEditOverlay(controller: widget.controller)),
            ],
          ),      // Stack
          ),      // Listener
        ));
      },
    );
  }

  /// Decodifies (once) the images of the page and template to be padded. At the end, it reprints.
  void _ensureImagesDecoded() {
    final c = widget.controller;
    for (final page in [c.page, for (final n in c.stackedNeighbors) n.page]) {
      final cache = widget.imageService.cache;
      for (final item in page.images) {
        if (cache.containsKey(item.localPath)) continue;
        widget.imageService.ensureCached(item.localPath).then((_) {
          if (mounted) setState(() {});
        });
      }
      final template = page.template.imagePath;
      if (template != null && !cache.containsKey(template)) {
        widget.imageService.ensureCached(template).then((_) {
          if (mounted) setState(() {});
        });
      }
    }
  }

  // ------------------------------------------------------------------------------------- Stylus
  // detection and palm rejection
  // ---------------------------------------------------------------------------------------------------
  // ---

  void _onPointerHover(PointerHoverEvent event) {
    // S-Pen / Apple Pencil report about 1 cm from the screen: we know that the pencil comes before
    // the palm back up.
    if (!PalmRejection.isStylusKind(event.kind)) return;
    _palm.stylusHoverEvent();
  }

  // Desk: wheel (shift) with ctrl zoom), trackpad gesture and central button dragged (move). Mouse
  // with main button draws.
  int? _mousePanPointer;
  double _lastPanZoomScale = 1;

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final c = widget.controller;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed) {
      c.zoomAt(exp(-event.scrollDelta.dy / 300), event.localPosition, _viewport);
    } else {
      var d = -event.scrollDelta;
      if (keyboard.isShiftPressed && d.dx == 0) d = Offset(d.dy, 0);
      c.panBy(d);
    }
  }

  void _onPanZoomUpdate(PointerPanZoomUpdateEvent event) {
    final c = widget.controller;
    if (event.scale != _lastPanZoomScale) {
      c.zoomAt(event.scale / _lastPanZoomScale, event.localPosition, _viewport);
      _lastPanZoomScale = event.scale;
    }
    c.panBy(event.localPanDelta);
  }

  void _onPointerDown(PointerDownEvent event) {
    final kind = event.kind;
    final c = widget.controller;
    if (kind == PointerDeviceKind.mouse && (event.buttons & kMiddleMouseButton) != 0) {
      _mousePanPointer = event.pointer;
      return;
    }
    final world = c.viewportToWorld(event.localPosition, _viewport);

    if (PalmRejection.isStylusKind(kind) || kind == PointerDeviceKind.mouse) {
      if (PalmRejection.isStylusKind(kind)) {
        _palm.stylusDownEvent(event.pointer);
        c.onStylusDetected();
        _rejectPalmInProgress();
      }
      _drawingPointer = event.pointer;
      // Use the eraser for an inverted stylus or a configured mouse or pen button.
      final eraserButton = kind == PointerDeviceKind.invertedStylus ||
          // A right-click erases with the mouse.
          (kind == PointerDeviceKind.mouse && (event.buttons & kSecondaryMouseButton) != 0) ||
          (kind == PointerDeviceKind.stylus &&
              // Some pencils (e.g. Lenovo) report the side button as primary and sometimes as
              // secondary.
              (event.buttons & (kPrimaryStylusButton | kSecondaryStylusButton)) != 0);
      final pressure = PalmRejection.isStylusKind(kind) ? c.curvePressure(event.pressure) : event.pressure;
      if (eraserButton) {
        c.beginStroke(world, pressure, tool: ToolType.eraser);
      } else if (c.tool == ToolType.select) {
        _handleSelectDown(event.localPosition, world, event.pointer);
      } else {
        c.beginStroke(world, pressure, tool: c.tool);
      }
      return;
    }

    if (kind != PointerDeviceKind.touch) return;

    // Palm Rejection: a supported / close / newly lifted pencil, or far too big contact → The touch
    // is completely ignored. The lover only blocks if the finger can write / edit and if you just
    // navigate (just a pencil), move and zoom continue to work with a floating pencil (# 11),
    // unless the strict way is requested.
    final fingerEdits = c.fingerDrawingEnabled ||
        c.tool == ToolType.select ||
        c.tool == ToolType.text;
    if (_palm.rejectTouch(
        radiusMajor: event.radiusMajor,
        hoverBlocks: fingerEdits || c.strictPalmRejection)) {
      _rejectedPointers.add(event.pointer);
      return;
    }
    // The rule: a finger about her scatters her and a second finger breaks her.
    if (c.rulerEnabled && (_rulerPointers.isNotEmpty || c.hitsRuler(world))) {
      _rulerPointers[event.pointer] = event.localPosition;
      _restartRulerGesture();
      return;
    }
    _touchPointers.add(event.pointer);
    _tapStart = _touchPointers.length == 1
        ? (pointer: event.pointer, pos: event.localPosition, at: DateTime.now())
        : null;
    if (_touchPointers.length == 2) {
      _twoFingerStartTime = DateTime.now();
      _twoFingerMoved = false;
    }
    if (_touchPointers.length > 1) {
      // Second finger = gesture (zoom / bread / undo): cancel first step.
      if (c.isDrawing && _touchPointers.contains(_drawingPointer)) {
        c.cancelStroke();
        _drawingPointer = null;
      }
      return;
    }
    if (c.tool == ToolType.select) {
      _handleSelectDown(event.localPosition, world, event.pointer);
    } else if (_beginImageGesture(world, event.pointer, pick: false)) {
      // A finger handles what it picked (the pen keeps writing): the picture or its handles.
    } else if (c.fingerDrawingEnabled || c.tool == ToolType.text) {
      // (text tool answers to finger if "only pencil")
      _drawingPointer = event.pointer;
      c.beginStroke(world, event.pressure, tool: c.tool);
    }
    // If you do not draw with your finger, GestureDetector move the page.
  }

  /// A pencil just leaked up: what a finger was doing at that time was almost secure the palm →
  /// will be ruled out (sign or move).
  void _rejectPalmInProgress() {
    final c = widget.controller;
    if (_drawingPointer != null && _touchPointers.contains(_drawingPointer)) {
      c.cancelStroke();
      _drawingPointer = null;
    }
    if (_transforming) {
      final start = _transformStartTime;
      if (start != null &&
          DateTime.now().difference(start) < const Duration(milliseconds: 600)) {
        c.setView(_startScale, _startTranslate); // deshace el pan de la palma
      }
      _transforming = false;
    }
    _rejectedPointers.addAll(_touchPointers);
    _touchPointers.clear();
    _twoFingerStartTime = null;
  }

  /// A finger tap at [world] with a drawing tool in hand: picks the picture under it, or lets go
  /// of the picked one when it lands elsewhere. False when the tap has nothing to do with pictures.
  bool _tapPicksPicture(Offset world) {
    final c = widget.controller;
    if (c.tool == ToolType.select || c.tool == ToolType.text || _selectGestureActive) return false;
    final hit = c.imageAt(world);
    if (hit == null) {
      if (c.selectedImageId == null) return false;
      c.selectImage(null);
      return true;
    }
    c.selectImage(hit.id);
    return true;
  }

  bool get _selectGestureActive =>
      _movingImage ||
      _resizingImage ||
      _rotatingImage ||
      _movingStrokes ||
      _scalingSelection ||
      _rotatingSelection;

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer == _mousePanPointer) {
      widget.controller.panBy(event.localDelta);
      return;
    }
    if (_rulerPointers.containsKey(event.pointer)) {
      _rulerPointers[event.pointer] = event.localPosition;
      _updateRulerGesture();
      return;
    }
    if (event.pointer != _drawingPointer) return;
    if (_selectGestureActive) {
      _handleSelectMove(event.localPosition);
      return;
    }
    final world = widget.controller.viewportToWorld(
      event.localPosition,
      _viewport,
    );
    widget.controller.addStrokePoint(world,
        PalmRejection.isStylusKind(event.kind) ? widget.controller.curvePressure(event.pressure) : event.pressure);
  }

  void _onPointerUp(PointerUpEvent event) {
    if (event.pointer == _mousePanPointer) _mousePanPointer = null;
    // Always before any return: otherwise, the "supported pencil" status was jammed and the screen
    // stopped responding to the touch.
    if (PalmRejection.isStylusKind(event.kind)) _palm.stylusUpEvent(event.pointer);
    _rejectedPointers.remove(event.pointer);
    if (_rulerPointers.remove(event.pointer) != null) {
      _restartRulerGesture();
      return;
    }
    final wasTouch = _touchPointers.remove(event.pointer);

    // A short finger tap is an interaction, not ink: a tape, a link, or a picture to pick.
    final tap = _tapStart;
    if (wasTouch && tap != null && tap.pointer == event.pointer) {
      _tapStart = null;
      final c = widget.controller;
      if (_touchPointers.isEmpty &&
          (event.localPosition - tap.pos).distance < 12 &&
          DateTime.now().difference(tap.at) < const Duration(milliseconds: 300)) {
        final w = c.viewportToWorld(event.localPosition, _viewport);
        var handled = !c.fingerDrawingEnabled &&
            ((c.onCanvasTap?.call(w) ?? false) || c.toggleTapeAt(w) || c.followLinkAt(w));
        if (!handled && _tapPicksPicture(w)) {
          // The dot a drawing finger left under the tap is not wanted.
          if (event.pointer == _drawingPointer) {
            c.cancelStroke();
            _drawingPointer = null;
          }
          handled = true;
        }
        if (handled && event.pointer != _drawingPointer) return;
      }
    }

    // --shortcut: quick touch with two fingers = undo --
    if (wasTouch && _touchPointers.isEmpty && _twoFingerStartTime != null) {
      final elapsed = DateTime.now().difference(_twoFingerStartTime!);
      _twoFingerStartTime = null;
      if (widget.controller.twoFingerUndo &&
          elapsed.inMilliseconds < 300 && !_twoFingerMoved && !_palm.stylusNearby) {
        widget.controller.undo();
        return;
      }
    }

    if (event.pointer != _drawingPointer) return;
    _drawingPointer = null;

    if (_scalingSelection || _rotatingSelection) {
      widget.controller.commitTransformSelection(_transformStrokesBefore);
      _scalingSelection = false;
      _rotatingSelection = false;
      return;
    }
    if (_movingStrokes) {
      _commitStrokeMove();
      return;
    }
    if (_movingImage || _resizingImage || _rotatingImage) {
      _commitImageGesture();
      return;
    }
    widget.controller.endStroke();
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (event.pointer == _mousePanPointer) _mousePanPointer = null;
    if (PalmRejection.isStylusKind(event.kind)) _palm.stylusUpEvent(event.pointer);
    _rejectedPointers.remove(event.pointer);
    if (_rulerPointers.remove(event.pointer) != null) {
      _restartRulerGesture();
      return;
    }
    _touchPointers.remove(event.pointer);
    if (event.pointer != _drawingPointer) return;
    if (_movingStrokes) {
      _cancelStrokeMove();
      return;
    }
    if (_movingImage || _resizingImage || _rotatingImage) {
      _cancelImageGesture();
      return;
    }
    if (_scalingSelection || _rotatingSelection) {
      widget.controller.commitTransformSelection(_transformStrokesBefore);
      _scalingSelection = false;
      _rotatingSelection = false;
      _drawingPointer = null;
      return;
    }
    _drawingPointer = null;
    widget.controller.cancelStroke();
  }

  // ------------------------------------------------------------------------------------- Zoom /
  // bread (two fingers) or a finger with "pencil only" mode
  // ---------------------------------------------------------------------------------------------------
  // ---

  /// In pencil only mode, a finger moves the page (as GoodNotes).
  bool get _oneFingerPans =>
      !widget.controller.fingerDrawingEnabled &&
      widget.controller.tool != ToolType.select;

  bool get _gestureBlocked =>
      _palm.stylusDown ||
      _rejectedPointers.isNotEmpty ||
      _rulerPointers.isNotEmpty ||
      // The pinch is being carried out for both layers at once (see [_splitPinch]).
      _splitPinch ||
      // A finger that holds a picture moves the picture, not the page.
      _movingImage ||
      _resizingImage ||
      _rotatingImage;

  // ------------------------------------------------------------------------------------- Rule:
  // drag (1 finger) and rotate (2 finger)
  // -------------------------------------------------------------------------------------------------------------------
  // ---

  /// It refers to the current position of his fingers and his rule (as his finger enters or goes
  /// out, so that his fingers do not leapt).
  void _restartRulerGesture() {
    _rulerGrab = Map.of(_rulerPointers);
    _rulerGrabCenter = widget.controller.rulerCenter;
    _rulerGrabAngle = widget.controller.rulerAngle;
  }

  void _updateRulerGesture() {
    final c = widget.controller;
    final ids = _rulerGrab.keys.where(_rulerPointers.containsKey).take(2).toList();
    if (ids.isEmpty) return;
    if (ids.length == 1) {
      final delta = (_rulerPointers[ids[0]]! - _rulerGrab[ids[0]]!) / c.scale;
      c.setRulerTransform(_rulerGrabCenter + delta, _rulerGrabAngle);
      return;
    }
    final a0 = _rulerGrab[ids[0]]!, b0 = _rulerGrab[ids[1]]!;
    final a1 = _rulerPointers[ids[0]]!, b1 = _rulerPointers[ids[1]]!;
    final dAngle = (b1 - a1).direction - (b0 - a0).direction;
    // Turn around the midpoint of your fingers and follow them as you move.
    final m0 = c.viewportToWorld((a0 + b0) / 2, _viewport);
    final m1 = c.viewportToWorld((a1 + b1) / 2, _viewport);
    final rel = _rulerGrabCenter - m0;
    final rotated = Offset(
      rel.dx * cos(dAngle) - rel.dy * sin(dAngle),
      rel.dx * sin(dAngle) + rel.dy * cos(dAngle),
    );
    c.setRulerTransform(m1 + rotated, _rulerGrabAngle + dAngle);
  }

  void _onScaleStart(ScaleStartDetails details) {
    if (_gestureBlocked) return;
    if (details.pointerCount >= 2 || _oneFingerPans) _beginTransform(details.pointerCount);
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (_gestureBlocked) {
      _transforming = false;
      return;
    }
    if (details.pointerCount >= 2 &&
        ((details.scale - 1).abs() > 0.05 || details.focalPointDelta.distance > 3)) {
      _twoFingerMoved = true;
    }
    if (!_transforming) {
      if (details.pointerCount >= 2 || _oneFingerPans) {
        _beginTransform(details.pointerCount);
      } else {
        return;
      }
    }
    // When a finger enters and goes out, the recognizer restarts his scale: it's taken as a new
    // reference rather than a zoom leap.
    if (details.pointerCount != _gesturePointerCount) {
      _gesturePointerCount = details.pointerCount;
      _prevGestureScale = details.scale;
      return;
    }
    final controller = widget.controller;
    final factor = _prevGestureScale == 0 ? 1.0 : details.scale / _prevGestureScale;
    _prevGestureScale = details.scale;
    final newScale = (controller.scale * factor).clamp(kMinZoom, kMaxZoom);
    final ratio = newScale / controller.scale;
    final focal = details.localFocalPoint;
    // Keep the point under his fingers and apply his scroll.
    final newTranslate =
        focal - (focal - controller.translate) * ratio + details.focalPointDelta;
    controller.setView(newScale, newTranslate);
  }

  void _beginTransform(int pointerCount) {
    // If a finger's been put up and put into action, it's cancelled at the start of the gesture.
    if (widget.controller.isDrawing && _touchPointers.contains(_drawingPointer)) {
      widget.controller.cancelStroke();
      _drawingPointer = null;
    }
    _transforming = true;
    _transformStartTime = DateTime.now();
    _gesturePointerCount = pointerCount;
    _prevGestureScale = 1.0;
    _startScale = widget.controller.scale;
    _startTranslate = widget.controller.translate;
  }

  // ------------------------------------------------------------------------------------- Select
  // tool: move / resize
  // ------------------------------------------------------------------------------------------------------------------Images

  void _handleSelectDown(Offset local, Offset world, int pointer) {
    _drawingPointer = pointer;
    final controller = widget.controller;
    final selectedId = controller.selectedImageId;
    final selectedStrokes = controller.selectedStrokes;
    final handleWorld = 30 / controller.scale;

    // 0) Are there a selection of the loop? Detect handles or move.
    if (controller.hasLassoSelection && selectedId == null) {
      final bounds = controller.selectionBoundsAll;
      _transformSelectionBounds = bounds;
      final handles = controller.selectionHandles;
      final handleSize = controller.hasSelectedGeometry ? handles.radius * 1.5 : handleWorld * 1.5;

      // Do you touch the rotation handle (above the upper centre)?
      // A press on selected geometry grabs it even near a resize handle.
      if (bounds.contains(world) && controller.hitsSelectedGeometry(world, 8 / controller.scale)) {
        _movingStrokes = true;
        _strokeMoveStartWorld = world;
        _strokesBeforeMove = List<Stroke>.from(selectedStrokes);
        return;
      }
      if ((world - handles.rotate).distance <= handleSize) {
        _rotatingSelection = true;
        _transformStartAngle = (world - bounds.center).direction;
        _transformStrokesBefore = List<Stroke>.from(selectedStrokes);
        return;
      }
      // Do you play the scale handle (lower right corner)?
      if ((world - handles.scale).distance <= handleSize) {
        _scalingSelection = true;
        _transformStartDist = (world - bounds.center).distance;
        _transformStrokesBefore = List<Stroke>.from(selectedStrokes);
        return;
      }
      // Touch within the boundaries of selection → move all.
      final inflated = bounds.inflate(handleSize);
      if (inflated.contains(world)) {
        _movingStrokes = true;
        _strokeMoveStartWorld = world;
        _strokesBeforeMove = List<Stroke>.from(selectedStrokes);
        return;
      }
      // Toca fuera → deseleccionar y continuar.
      controller.clearLassoSelection();
    }

    // 1) A handle of the picked picture, or 2) a picture (the topmost wins).
    if (_beginImageGesture(world, pointer, pick: true)) return;

    // 3) A point of a construction, a stroke, or any other construction object: select it and
    //    let it be moved.
    if (controller.selectGeometryAt(world, pointsOnly: true) ||
        controller.selectStrokeAt(world) ||
        controller.selectGeometryAt(world)) {
      _movingStrokes = true;
      _strokeMoveStartWorld = world;
      _strokesBeforeMove = List<Stroke>.from(controller.selectedStrokes);
      return;
    }

    // 4) A locked picture, once nothing drawn over it was under the press: picked so that its
    //    menu can unlock it, and left where it is.
    final locked = controller.imageAt(world);
    if (locked != null) {
      controller.clearLassoSelection();
      controller.selectImage(locked.id);
      return;
    }

    // 5) Nothing was touched: to deselect everything.
    controller.selectImage(null);
    controller.clearLassoSelection();
  }

  /// Starts turning, resizing or moving a picture from a press at [world], and says whether the
  /// press was taken. The handles of the picked picture come first, then the picture itself. With
  /// [pick], a press on any other picture picks it; without, only the picked one answers (a finger
  /// while a drawing tool is in hand).
  bool _beginImageGesture(Offset world, int pointer, {required bool pick}) {
    final controller = widget.controller;
    final handleWorld = 30 / controller.scale;
    void begin(ImageItem item, Offset startWorld) {
      _drawingPointer = pointer;
      _imageGestureOriginal = item;
      _imageGestureStartWorld = startWorld;
      _imageGestureStartRect = item.rect;
      _imageGestureStartRotation = item.rotation;
    }

    final selected = controller.selectedImage;
    if (selected != null && !selected.locked) {
      // Same stem as the painter: three handle radii (11 px) above the top edge.
      if ((world - selected.rotateHandle(33 / controller.scale)).distance <= handleWorld) {
        _rotatingImage = true;
        begin(selected, world);
        return true;
      }
      if ((world - selected.resizeHandle).distance <= handleWorld) {
        _resizingImage = true;
        // Keeps the handle under the pointer where it was grabbed.
        begin(selected, world - selected.resizeHandle);
        return true;
      }
    }
    final hit = controller.imageAt(world);
    if (hit == null || (!pick && hit.id != selected?.id)) return false;
    // A locked picture stays where it is, and what is drawn over it can still be reached: the
    // press goes on to ink, geometry, panning or drawing.
    if (hit.locked) return false;
    controller.selectImage(hit.id);
    _movingImage = true;
    begin(hit, world);
    return true;
  }

  void _handleSelectMove(Offset local) {
    final world = widget.controller.viewportToWorld(local, _viewport);

    // Transform tripple selection (incremental tipboard / tipboard).
    if (_scalingSelection || _rotatingSelection) {
      final pivot = _transformSelectionBounds.center;
      if (_scalingSelection) {
        final currentDist = (world - pivot).distance;
        if (_transformStartDist > 1 && currentDist > 0) {
          // Retirement factor: only the difference from the last frame.
          final incrementalFactor = currentDist / _transformStartDist;
          widget.controller.transformSelectedStrokes(
            scaleFactor: incrementalFactor,
            rotationAngle: 0,
            pivotPoint: pivot,
          );
          _transformStartDist = currentDist;
        }
      } else if (_rotatingSelection) {
        final currentAngle = (world - pivot).direction;
        final delta = currentAngle - _transformStartAngle;
        widget.controller.transformSelectedStrokes(
          scaleFactor: 1,
          rotationAngle: delta,
          pivotPoint: pivot,
        );
        // The pivot (centre at first) remains fixed: if recalculated at each frame, the rotated
        // selection "would result."
        _transformStartAngle = currentAngle;
      }
      return;
    }

    // To move select strokes (total delta from the start).
    if (_movingStrokes) {
      final delta = world - _strokeMoveStartWorld;
      _strokeMoveDelta = delta;
      widget.controller.moveSelectedStrokes(delta, before: _strokesBeforeMove);
      return;
    }

    final original = _imageGestureOriginal;
    if (original == null) return;

    if (_rotatingImage) {
      // Rotation: computes the angle from the centre of the image.
      final center = _imageGestureStartRect.center;
      final startAngle = (world - center).direction -
          (_imageGestureStartWorld - center).direction;
      widget.controller.updateImageLive(
        original.copyWith(
          rotation: _imageGestureStartRotation + startAngle,
        ),
      );
    } else if (_resizingImage) {
      // The corner opposite the handle stays put and the handle follows the pointer along the
      // picture's own diagonal, whichever way the picture is turned.
      final anchor = original.corners[0];
      final toPointer = original.toLocal(world - _imageGestureStartWorld) -
          original.toLocal(anchor);
      final diagonal = Offset(original.width, original.height);
      final factor = max(
        40.0 / original.width,
        (toPointer.dx * diagonal.dx + toPointer.dy * diagonal.dy) / diagonal.distanceSquared,
      );
      final resized = original.copyWith(
        width: original.width * factor,
        height: original.height * factor,
      );
      // Moving the centre keeps the anchored corner where it was.
      final shift = anchor - resized.corners[0];
      widget.controller.updateImageLive(
        resized.copyWith(x: resized.x + shift.dx, y: resized.y + shift.dy),
      );
    } else if (_movingImage) {
      final delta = world - _imageGestureStartWorld;
      final candidateCenter = Offset(
        _imageGestureStartRect.center.dx + delta.dx,
        _imageGestureStartRect.center.dy + delta.dy,
      );
      // Snapping: Returns guides if you are close.
      final snap = SnapGuides.compute(
        candidateCenter: candidateCenter,
        candidateBounds: original.bounds,
        strokes: widget.controller.page.strokes,
        images: widget.controller.page.images,
        sheetSize: widget.controller.page.template.isFinite
            ? widget.controller.sheetSize
            : null,
        excludeImageId: original.id,
      );
      widget.controller.setSnapGuides(snap.verticalGuides, snap.horizontalGuides);
      // hasSnap (No `!= Offset.zero`): To be put into centre (0.0) is a valid snap.
      final adjusted = snap.hasSnap ? snap.snappedPoint : candidateCenter;
      widget.controller.updateImageLive(
        original.copyWith(
          x: adjusted.dx,
          y: adjusted.dy,
        ),
      );
    }
  }

  void _commitImageGesture() {
    final original = _imageGestureOriginal;
    final moved = _movingImage || _resizingImage || _rotatingImage;
    _movingImage = false;
    _resizingImage = false;
    _rotatingImage = false;
    _imageGestureOriginal = null;
    _drawingPointer = null;
    widget.controller.clearSnapGuides();
    if (original == null) return;

    // Find the current item (modified live) to confirm the change.
    ImageItem? current;
    for (final i in widget.controller.page.images) {
      if (i.id == original.id) {
        current = i;
        break;
      }
    }
    final changed = current != null &&
        (current.x != original.x ||
            current.y != original.y ||
            current.width != original.width ||
            current.rotation != original.rotation);
    // A press that moved nothing (a tap on the picture) leaves no undo step.
    if (moved && changed) widget.controller.commitImageChange(original, current);
  }

  void _cancelImageGesture() {
    // Back to where it was before the gesture.
    final original = _imageGestureOriginal;
    if (original != null) widget.controller.updateImageLive(original);
    widget.controller.clearSnapGuides();
    _movingImage = false;
    _resizingImage = false;
    _rotatingImage = false;
    _imageGestureOriginal = null;
    _drawingPointer = null;
  }

  void _commitStrokeMove() {
    // Just record Undo if there was actual movement.
    if (_strokeMoveDelta.distance > 0.5) {
      widget.controller.commitMoveStrokes(_strokesBeforeMove);
    }
    _movingStrokes = false;
    _strokeMoveDelta = Offset.zero;
    _strokesBeforeMove = [];
    _drawingPointer = null;
  }

  void _cancelStrokeMove() {
    widget.controller.restoreStrokeSelection(_strokesBeforeMove);
    _movingStrokes = false;
    _strokeMoveDelta = Offset.zero;
    _strokesBeforeMove = [];
    _drawingPointer = null;
  }


}
