// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../constants.dart';
import '../../l10n/l10n.dart';
import '../../logic/canvas_controller.dart';
import '../../models/image_item.dart';
import '../../services/image_service.dart';
import '../theme/tokens.dart';
import '../widgets/floating_bar.dart';

/// Crop mode for one picture. The whole source picture is shown where it lies on the page, with
/// everything outside the crop frame dimmed. Dragging a corner resizes the frame, dragging inside
/// it slides it. Nothing is cut from the file: the picture only remembers which part to show, so
/// a crop can always be widened again.
class ImageCropOverlay extends StatefulWidget {
  const ImageCropOverlay({super.key, required this.canvas, required this.imageService});

  final CanvasController canvas;
  final ImageService imageService;

  @override
  State<ImageCropOverlay> createState() => _ImageCropOverlayState();
}

/// The geometry of a crop session: the whole source picture in the item's own axes.
class CropFrame {
  CropFrame(this.item)
      : _old = item.crop ?? ImageItem.fullCrop,
        fullWidth = item.width / (item.crop ?? ImageItem.fullCrop).width,
        fullHeight = item.height / (item.crop ?? ImageItem.fullCrop).height;

  final ImageItem item;
  final Rect _old;
  final double fullWidth;
  final double fullHeight;

  /// The whole source picture, in the item's own axes (from its centre).
  Rect get full => Rect.fromLTWH(
        -item.width / 2 - _old.left * fullWidth,
        -item.height / 2 - _old.top * fullHeight,
        fullWidth,
        fullHeight,
      );

  /// [crop] (fractions of the source) in the item's own axes.
  Rect local(Rect crop) {
    final f = full;
    return Rect.fromLTRB(
      f.left + crop.left * fullWidth,
      f.top + crop.top * fullHeight,
      f.left + crop.right * fullWidth,
      f.top + crop.bottom * fullHeight,
    );
  }

  /// [crop] with [corner] (0 top left, 1 top right, 2 bottom right, 3 bottom left) moved by
  /// [delta] world units, or the whole frame slid when [corner] is null. The frame stays inside
  /// the picture and never gets smaller than [minWorld] a side.
  Rect drag(Rect crop, int? corner, Offset delta, {required double minWorld}) {
    // Along the picture's own axes, as fractions of the source.
    final d = item.toLocal(Offset(item.x, item.y) + delta);
    final dx = d.dx / fullWidth, dy = d.dy / fullHeight;
    if (corner == null) {
      final sx = dx.clamp(-crop.left, 1 - crop.right);
      final sy = dy.clamp(-crop.top, 1 - crop.bottom);
      return crop.shift(Offset(sx, sy));
    }
    final minW = min(1.0, minWorld / fullWidth), minH = min(1.0, minWorld / fullHeight);
    var l = crop.left, t = crop.top, r = crop.right, b = crop.bottom;
    if (corner == 0 || corner == 3) {
      l = (l + dx).clamp(0.0, r - minW);
    } else {
      r = (r + dx).clamp(l + minW, 1.0);
    }
    if (corner == 0 || corner == 1) {
      t = (t + dy).clamp(0.0, b - minH);
    } else {
      b = (b + dy).clamp(t + minH, 1.0);
    }
    return Rect.fromLTRB(l, t, r, b);
  }
}

class _ImageCropOverlayState extends State<ImageCropOverlay> {
  late final CropFrame _frame;
  late Rect _crop;

  /// The pointer that holds the frame, the corner it holds (null: the whole frame) and where it
  /// was last seen.
  int? _pointer;
  int? _corner;
  Offset _last = Offset.zero;

  CanvasController get _c => widget.canvas;

  @override
  void initState() {
    super.initState();
    final item = _c.selectedImage!;
    _frame = CropFrame(item);
    _crop = item.crop ?? ImageItem.fullCrop;
    // On a dark page only the turned copy may be decoded; the overlay shows the picture itself.
    widget.imageService.ensureCached(item.localPath).then((_) {
      if (mounted) setState(() => _image = widget.imageService.cache[item.localPath]);
    });
  }

  ui.Image? _image;

  Offset _toScreen(Offset local) => _frame.item.toWorld(local) * _c.scale + _c.translate;

  List<Offset> get _corners {
    final r = _frame.local(_crop);
    return [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft].map(_toScreen).toList();
  }

  void _down(PointerDownEvent e) {
    if (_pointer != null) return;
    final corners = _corners;
    int? nearest;
    var best = Sizes.minTouch * 0.75;
    for (var i = 0; i < 4; i++) {
      final d = (corners[i] - e.localPosition).distance;
      if (d < best) {
        best = d;
        nearest = i;
      }
    }
    final world = (e.localPosition - _c.translate) / _c.scale;
    final inside = _frame.local(_crop).contains(_frame.item.toLocal(world));
    if (nearest == null && !inside) return;
    setState(() {
      _pointer = e.pointer;
      _corner = nearest;
      _last = e.localPosition;
    });
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    final delta = (e.localPosition - _last) / _c.scale;
    _last = e.localPosition;
    setState(() {
      _crop = _frame.drag(_crop, _corner, delta, minWorld: Sizes.minTouch / _c.scale);
    });
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    setState(() => _pointer = null);
  }

  @override
  Widget build(BuildContext context) {
    final image = _image ?? widget.imageService.cache[_frame.item.localPath];
    return Stack(
      fit: StackFit.expand,
      children: [
        Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _up,
          child: ListenableBuilder(
            listenable: _c,
            builder: (context, _) => CustomPaint(
              painter: _CropPainter(
                frame: _frame,
                crop: _crop,
                image: image,
                scale: _c.scale,
                translate: _c.translate,
                held: _pointer == null ? null : (_corner ?? -1),
              ),
            ),
          ),
        ),
        Positioned(
          top: Spacing.md,
          left: 0,
          right: 0,
          child: Center(
            child: FloatingBar(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.xs, vertical: Spacing.xxs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => _c.endImageCrop(),
                    child: Text(context.l10n.commonCancel),
                  ),
                  FloatingBarAction(
                    icon: Icons.crop_free,
                    label: context.l10n.imgCropReset,
                    onTap: _crop == ImageItem.fullCrop
                        ? null
                        : () => setState(() => _crop = ImageItem.fullCrop),
                  ),
                  FilledButton(
                    onPressed: () => _c.endImageCrop(_crop),
                    child: Text(context.l10n.imgCropDone),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CropPainter extends CustomPainter {
  _CropPainter({
    required this.frame,
    required this.crop,
    required this.image,
    required this.scale,
    required this.translate,
    required this.held,
  });

  final CropFrame frame;
  final Rect crop;
  final ui.Image? image;
  final double scale;
  final Offset translate;

  /// The corner being dragged, -1 for the whole frame, null for none.
  final int? held;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final item = frame.item;
    canvas.save();
    canvas.translate(translate.dx, translate.dy);
    canvas.scale(scale);
    canvas.translate(item.x, item.y);
    canvas.rotate(item.rotation);

    final full = frame.full;
    final kept = frame.local(crop);
    final img = image;
    if (img != null) {
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        full,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    // Everything but the kept part steps back: the rest of the picture and the page around it.
    final far = 1e5 / scale;
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Rect.fromCircle(center: Offset.zero, radius: far)),
        Path()..addRect(kept),
      ),
      Paint()..color = const Color(0x99000000),
    );

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 / scale
      ..color = Colors.white;
    canvas.drawRect(kept, line);
    // Thirds, only while the frame is held: a guide for composing, not decoration.
    if (held != null) {
      final thin = Paint()
        ..strokeWidth = 1 / scale
        ..color = const Color(0x80FFFFFF);
      for (var i = 1; i < 3; i++) {
        final x = kept.left + kept.width * i / 3, y = kept.top + kept.height * i / 3;
        canvas.drawLine(Offset(x, kept.top), Offset(x, kept.bottom), thin);
        canvas.drawLine(Offset(kept.left, y), Offset(kept.right, y), thin);
      }
    }
    final corners = [kept.topLeft, kept.topRight, kept.bottomRight, kept.bottomLeft];
    for (var i = 0; i < 4; i++) {
      // The held corner swells under the finger.
      final r = (held == i ? 14 : 11) / scale;
      canvas.drawCircle(corners[i], r, Paint()..color = kAccentColor);
      canvas.drawCircle(corners[i], r, line);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      old.crop != crop ||
      old.image != image ||
      old.scale != scale ||
      old.translate != translate ||
      old.held != held;
}
