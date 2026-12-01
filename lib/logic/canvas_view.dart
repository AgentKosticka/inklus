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
    _rememberViewSoon();
    final strip = page.template.strip;
    if (strip != null && !viewportSize.isEmpty) {
      // A long page: the view stays on its paper, and the paper grows as its end comes near.
      final end = page.template.extent == PageExtent.wide
          ? (viewportSize.width - translate.dx) / _scale
          : (viewportSize.height - translate.dy) / _scale;
      _translate = CanvasController.clampToWorldRect(translate, _scale, _grown(strip, end), viewportSize);
      notifyListeners();
      return;
    }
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
    if (zoomLocked) return;
    final newScale = (_scale * factor).clamp(kMinZoom, kMaxZoom);
    final scaleChange = newScale / _scale;
    // Keep the place of the world at low level [focal].
    final newTranslate = focal - (focal - _translate) * scaleChange;
    _setView(newScale, newTranslate);
  }

  // ---- Two fingers: moving the page, and zooming it only when that is meant ----

  double _pinchSpread = 1;
  bool _pinchZooming = false;

  /// Two fingers have come down on the page.
  void beginPinch() {
    _pinchSpread = 1;
    _pinchZooming = false;
  }

  /// How much to zoom for a frame in which the fingers moved apart by the factor [step].
  ///
  /// Two fingers that only mean to scroll never keep their distance exactly, and the page would
  /// creep to another size with every scroll. So the page only moves until the fingers have
  /// spread or closed by [pinchSlack] since they landed; from then on it zooms with them, without
  /// a jump. With the zoom locked it never does.
  double pinchFactor(double step) {
    if (zoomLocked || !step.isFinite || step <= 0) return 1;
    if (_pinchZooming) return step;
    _pinchSpread *= step;
    if ((_pinchSpread - 1).abs() > pinchSlack) _pinchZooming = true;
    return 1;
  }

  static const pinchSlack = 0.08;

  /// The two fingers of the gesture in progress have zoomed, not only scrolled.
  bool get pinchZooming => _pinchZooming;

  /// The scale at which the page fits the screen, for the pages that have a size.
  double? get fitScale {
    if (viewportSize.isEmpty) return null;
    final t = page.template;
    if (t.strip case final strip?) return _stripScale(strip);
    if (!t.isFinite) return null;
    return min(min(viewportSize.width / sheetSize.width, viewportSize.height / sheetSize.height) * 0.95, 1.5);
  }

  /// The scale at which a page that grows fits the screen across the direction it grows in.
  double _stripScale(Rect strip) => page.template.extent == PageExtent.wide
      ? min(viewportSize.height / (strip.height + 48), 1.5)
      : min(viewportSize.width / (strip.width + 48), 1.5);

  /// The fingers have lifted after a pinch around [focal]: a zoom that ended close to 100% or to
  /// the size at which the page fits settles there, so those two are easy to get back to.
  void endPinch(Offset focal) {
    if (!_pinchZooming) return;
    _pinchZooming = false;
    for (final target in [1.0, ?fitScale]) {
      if ((_scale / target - 1).abs() <= zoomSnap && _scale != target) {
        zoomAt(target / _scale, focal, viewportSize);
        return;
      }
    }
  }

  static const zoomSnap = 0.06;

  /// Bread for a screen delta.
  void panBy(Offset delta) {
    _setView(_scale, _translate + delta);
  }

  /// Retiring the light to the contents: Fingered or 100% zoom for infinite canvas.
  void fitView(Size viewportSize) {
    if (viewportSize.isEmpty) return;
    final t = page.template;
    if (t.strip case final strip?) {
      // A page that grows: as large as the screen allows across it, its start at the edge.
      this.viewportSize = viewportSize;
      final scale = _stripScale(strip);
      _viewInitialized = true;
      _setView(
        scale,
        t.extent == PageExtent.wide
            ? Offset(24 - strip.left * scale, viewportSize.height / 2 - strip.center.dy * scale)
            : Offset(viewportSize.width / 2, 24 - strip.top * scale),
      );
      return;
    }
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
    if (_viewInitialized) return;
    fitView(viewportSize);
    _restoreView();
  }
}
