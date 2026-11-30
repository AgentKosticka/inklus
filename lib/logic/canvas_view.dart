// SPDX-License-Identifier: GPL-3.0-or-later
part of 'canvas_controller.dart';

/// Reformation of vision (zoom / bread) from [CanvasController]The strokes live at world
/// coordinates and this only decides how they look.
mixin _CanvasView on _CanvasCore {
  // ---- Reformation of vision -- --
  @override
  double _scale = kDefaultZoom;
  Offset _translate = Offset.zero;
  bool _viewInitialized = false;

  /// View size of the canvas (updated by the view at each layout).
  Size viewportSize = Size.zero;

  double get scale => _scale;
  Offset get translate => _translate;
  bool get viewNeedsInit => !_viewInitialized;

  // ------------------------------------------------------------------ Zoom / bread)
  // --------------------------------------------------------------------------------------------------

  void _setView(double scale, Offset translate) {
    _scale = scale.clamp(kMinZoom, kMaxZoom);
    if (!page.template.isFinite || viewportSize.isEmpty) {
      _translate = translate;
      notifyListeners();
      return;
    }
    // Fixed sheet: The vision does not leave the sheet and its steamed neighbours (continuous
    // displacement).
    var world = Rect.fromCenter(
        center: Offset.zero, width: sheetSize.width, height: sheetSize.height);
    final prev = _neighbor(-1), next = _neighbor(1);
    if (prev != null) {
      world = world.expandToInclude(Rect.fromCenter(
          center: Offset(0, prev.dy),
          width: prev.page.template.sheetSize.width,
          height: prev.page.template.sheetSize.height));
    }
    if (next != null) {
      world = world.expandToInclude(Rect.fromCenter(
          center: Offset(0, next.dy),
          width: next.page.template.sheetSize.width,
          height: next.page.template.sheetSize.height));
    }
    _translate = CanvasController.clampToWorldRect(translate, _scale, world, viewportSize);
    // If the centre of the screen's already on a neighbor, it's the current one.
    final centerY = (viewportSize.height / 2 - _translate.dy) / _scale;
    final half = sheetSize.height / 2 + CanvasController.pageGap / 2;
    if (next != null && centerY > half) {
      _enterNeighborPage(1);
    } else if (prev != null && centerY < -half) {
      _enterNeighborPage(-1);
    }
    notifyListeners();
  }

  /// It directly applying a transformation (used by the pinch gesture).
  void setView(double scale, Offset translate) => _setView(scale, translate);

  /// It uses zoom around a point of the screen (in terms of viewing coordinates). Used by the pinch
  /// gesture and by the zoom buttons.
  void zoomAt(double factor, Offset focal, Size viewportSize) {
    final newScale = (_scale * factor).clamp(kMinZoom, kMaxZoom);
    final scaleChange = newScale / _scale;
    // Keep the place of the world at low level [focal].
    final newTranslate = focal - (focal - _translate) * scaleChange;
    _setView(newScale, newTranslate);
  }

  /// Bread for a screen delta.
  void panBy(Offset delta) {
    _setView(_scale, _translate + delta);
  }

  /// Retiring the light to the contents: Fingered or 100% zoom for infinite canvas.
  void fitView(Size viewportSize) {
    if (viewportSize.isEmpty) return;
    final t = page.template;
    if (t.isFinite) {
      final s = sheetSize;
      final fit = min(
        viewportSize.width / s.width,
        viewportSize.height / s.height,
      );
      final scale = min(fit * 0.95, 1.5);
      // The sheet is drawn CENTRADA at the origin of the world (see paintWorld:
      // Reg.fromCenter(center: Offset.zero)), so the origin should fall into the centre of the
      // Viewport. (Before it was treated as if the upper left corner was at the source and the leaf
      // was moved.)
      _setView(
        scale,
        Offset(viewportSize.width / 2, viewportSize.height / 2),
      );
    } else {
      _setView(1.0, Offset.zero);
    }
    _viewInitialized = true;
  }

  /// Convert a viewing point to world coordinates.
  Offset viewportToWorld(Offset local, Size viewportSize) =>
      (local - _translate) / _scale;

  /// Convert world coordinates to Viewport.
  Offset worldToViewport(Offset world, Size viewportSize) =>
      world * _scale + _translate;

  /// Call after first canvas Layout to frame his vision.
  void ensureViewInitialized(Size viewportSize) {
    if (!_viewInitialized) fitView(viewportSize);
  }
}
