// SPDX-License-Identifier: GPL-3.0-or-later
part of 'canvas_controller.dart';

/// Selection of [CanvasController]: link (strokes, images and text), clipboard, move / scale /
/// rotate and select by touch.
/// What handwriting that is being circled is turned into as soon as the loop closes.
enum InkCapture { function, geometry }

mixin _CanvasSelection on _CanvasCore {
  /// The lasso is in hand to turn what it circles into a graph or a construction at once (see
  /// [CanvasController.beginInkCapture]), and the graph the function is to be added to, if any.
  InkCapture? _inkCapture;
  int? _inkCaptureGraph;
  InkCapture? get inkCapture => _inkCapture;
  int? get inkCaptureGraph => _inkCaptureGraph;

  /// A loop was closed while [inkCapture] is on. The strokes it took are the selection; none
  /// when it went around nothing written.
  void Function(InkCapture kind, int? graph)? onInkCaptured;

  // ---- Loan selection -- --
  List<Offset> _lassoPath = [];
  Set<int> _selectedGeometry = {};
  // What was copied is kept for the whole app, not for one open note: it is pasted into another
  // note or notebook as readily as into the page it came from.
  static List<Construction> _clipboardGeometry = [];

  /// The page the clipboard was copied from; pasted anywhere else it is put in view.
  static Object? _clipboardPage;
  List<Construction>? _gestureGeometry;
  bool get hasSelectedGeometry => _selectedGeometry.isNotEmpty;

  /// The graphs that are all there is in the selection, or empty when anything else is selected
  /// too: a graph is styled and edited as a graph, not as a figure of points and lines.
  List<int> get selectedGraphs {
    if (_selectedGeometry.isEmpty ||
        _selectedStrokes.isNotEmpty ||
        _selectedImageIds.isNotEmpty ||
        _selectedTextIds.isNotEmpty) {
      return const [];
    }
    final nodes = page.geometry;
    if (_selectedGeometry.any((i) => i >= nodes.length || nodes[i].kind != GeoKind.graph)) {
      return const [];
    }
    return _selectedGeometry.toList()..sort();
  }

  /// The tool in hand before the lasso was picked up, and whether the move tool is only active
  /// because a lasso selection exists. Letting the selection go returns to that tool.
  ToolType _toolBeforeLasso = ToolType.pen;
  bool _selectToolIsLasso = false;

  void _holdSelection() {
    if (!hasLassoSelection) return;
    if (_tool != ToolType.select) {
      if (_tool != ToolType.lasso) _toolBeforeLasso = _tool;
      _selectToolIsLasso = true;
    }
    _tool = ToolType.select;
  }
  GeoStyle get selectedGeometryStyle => page.geometry[_selectedGeometry.first].style;
  Set<int> get selectedGeometryIndices => {..._selectedGeometry};

  /// A selection within one locked figure can unlock it. Other selections can
  /// form a new group, including figures joined at an existing locked point.
  String? get selectedGeometryLock {
    if (_selectedGeometry.isEmpty) return null;
    for (final id in page.geometry[_selectedGeometry.first].locks) {
      if (_selectedGeometry.every((i) => page.geometry[i].locks.contains(id))) return id;
    }
    return null;
  }

  void toggleGeometryLock() {
    if (!hasSelectedGeometry) return;
    final before = page.geometry;
    final existing = selectedGeometryLock;
    final members = existing == null
        ? definingGeometry(before, _selectedGeometry, stopAtPoints: true)
        : geometryGroupMembers(before, [existing]);
    final id = existing ?? newId('geo');
    page.geometry = [
      for (var i = 0; i < before.length; i++)
        if (!members.contains(i)) before[i]
        else before[i].edit(locks: existing == null
            ? [...before[i].locks, id]
            : before[i].locks.where((lock) => lock != id).toList()),
    ];
    _selectedGeometry = members;
    _undoStack.push(CanvasAction(geometryBefore: before, geometryAfter: page.geometry));
    _touch();
  }

  void styleSelectedGeometry(GeoStyle style) {
    if (!hasSelectedGeometry) return;
    final before = page.geometry;
    page.geometry = [for (var i=0; i<before.length; i++)
      if (_selectedGeometry.contains(i)) before[i].edit(style:style) else before[i]];
    _undoStack.push(CanvasAction(geometryBefore:before,geometryAfter:page.geometry));
    _touch();
  }

  Iterable<Offset> get selectedGeometryPoints sync* {
    if (_selectedGeometry.isEmpty) return;
    final figures = resolveGeometry(page.geometry);
    for (final i in _selectedGeometry) {
      final f = figures[i];
      if (f != null && f.point) yield f.p;
    }
  }

  bool hitsSelectedGeometry(Offset world, double reach) {
    if (!hasSelectedGeometry) return false;
    final figures = resolveGeometry(page.geometry);
    return _selectedGeometry.any((i) {
      final f = figures[i];
      if (f == null) return false;
      // A selected graph is held anywhere inside its box; its rim is left to the selection handles.
      if (f.kind == GeoKind.graph) return f.box.deflate(reach * 2).contains(world);
      return f.distance(world, sides: page.geometry[i].sides) <= reach;
    });
  }

  List<Stroke> _selectedStrokes = [];

  // ---- Pig paper (copy / past) -- --
  static List<Stroke> _clipboardStrokes = [];
  static List<ImageItem> _clipboardImages = [];
  static List<TextItem> _clipboardTexts = [];

  List<Offset> get lassoPath => List.unmodifiable(_lassoPath);
  List<Stroke> get selectedStrokes => List.unmodifiable(_selectedStrokes);

  // ---- Retiring: images and text boxes ---- They are saved by id: their instances are replaced by
  // moving them.
  Set<String> _selectedImageIds = {};
  Set<String> _selectedTextIds = {};

  /// Images selected with the link (current instances of the page).
  List<ImageItem> get selectedImages =>
      page.images.where((i) => _selectedImageIds.contains(i.id)).toList();

  /// Selected text boxes with the loop.
  List<TextItem> get selectedTexts =>
      page.textItems.where((t) => _selectedTextIds.contains(t.id)).toList();

  /// The total number of elements selected with the loop.
  int get selectionCount =>
      _selectedGeometry.length + _selectedStrokes.length + _selectedImageIds.length + _selectedTextIds.length;

  bool get hasLassoSelection => selectionCount > 0;

  /// A rectangle that engulfs all selection (strokes, images and texts).
  Rect get selectionBoundsAll {
    Rect? r = _selectedStrokes.isEmpty ? null : selectionBounds(_selectedStrokes);
    if (hasSelectedGeometry) {
      final figures = resolveGeometry(page.geometry);
      for (final i in _selectedGeometry) {
        final f = figures[i];
        if (f == null) continue;
        final bounds = switch (f.kind) {
          GeoKind.circle => Rect.fromCircle(center: f.p, radius: f.v.distance),
          GeoKind.polygon => polygonBounds(f.polygonVertices(page.geometry[i].sides).toList()),
          GeoKind.ellipse || GeoKind.region => polygonBounds(f.outline),
          GeoKind.graph => f.box,
          _ when f.line => Rect.fromPoints(f.p + f.v * (f.lo.isFinite ? f.lo : 0),
              f.p + f.v * (f.hi.isFinite ? f.hi : 1)),
          _ => Rect.fromCircle(center: f.p, radius: 0),
        };
        final padded = bounds.inflate(6 / _scale);
        r = r == null ? padded : r.expandToInclude(padded);
      }
    }
    for (final i in selectedImages) {
      r = r == null ? i.bounds : r.expandToInclude(i.bounds);
    }
    for (final t in selectedTexts) {
      r = r == null ? t.rect : r.expandToInclude(t.rect);
    }
    return r ?? Rect.zero;
  }

  void _clearItemSelection() {
    _selectedGeometry = {};
    _gestureGeometry = null;
    _selectedImageIds = {};
    _selectedTextIds = {};
    _moveImagesBefore = null;
    _moveTextsBefore = null;
  }

  /// Image status / text as you start to move the selection.
  List<ImageItem>? _moveImagesBefore;
  List<TextItem>? _moveTextsBefore;

  /// Image status / text as you start climbing and rotating the selection.
  List<ImageItem>? _transformImagesBefore;
  List<TextItem>? _transformTextsBefore;

  /// Ases of selection box at world coordinates: scale (lower right corner) and rotation (above top
  /// centre). ** The only source ** to paint and detect touch.
  ({Rect frame, Offset scale, Offset rotate, double radius}) get selectionHandles {
    final frame = selectionBoundsAll.inflate(8 / _scale);
    final r = 11 / _scale;
    return (
      frame: frame,
      scale: frame.bottomRight,
      rotate: Offset(frame.center.dx, frame.top - r * 3),
      radius: r,
    );
  }

  // ------------------------------------------------------------------ Selection with
  // --------------------------------------------------------------------------------------------------

  void beginLasso(Offset worldPoint) {
    _lassoPath = [worldPoint];
    _selectedStrokes = [];
    notifyListeners();
  }

  void addLassoPoint(Offset worldPoint) {
    if (_lassoPath.isEmpty) return;
    _lassoPath.add(worldPoint);
    notifyListeners();
  }

  /// Finish the loop and select the strokes that fall inside.
  ///
  /// Use a 3 level strategy for an exact selection: 1. ** Section inside **: at least one point
  /// of the pull is inside the tidal range. 2. ** Cross border **: the contour of the pull
  /// crosses the edge of the loop. 3. ** Bounding box **: the tipping rectangle of the pull is
  /// completely
  ///    inside the loop (for large strokes that have no points inside).
  void endLasso() {
    if (_lassoPath.length < 3) {
      _lassoPath = [];
      notifyListeners();
      return;
    }
    final lassoPolygon = _lassoPath;
    final lassoBounds = polygonBounds(lassoPolygon);

    final figures = resolveGeometry(page.geometry);
    _selectedGeometry = {};
    for (var i = 0; i < figures.length; i++) {
      final f = figures[i];
      final node = page.geometry[i];
      final box = f != null && f.kind == GeoKind.graph ? f.box : null;
      if ((f != null && f.point && pointInPolygon(f.p, lassoPolygon)) ||
          // A graph is picked up by a loop that takes in any part of its frame.
          (box != null &&
              lassoBounds.overlaps(box) &&
              lassoTakesFrame([box.topLeft, box.topRight, box.bottomRight, box.bottomLeft], lassoPolygon)) ||
          (node.parents.isNotEmpty && node.parents.every(_selectedGeometry.contains))) {
        _selectedGeometry.add(i);
      }
    }
    // A loop across a segment or rim can pick it up between its defining points.
    // A loop around just one endpoint still picks that endpoint independently.
    if (_selectedGeometry.isEmpty) {
      final crossed = <int>{};
      for (var i = 0; i < figures.length; i++) {
        final f = figures[i];
        if (f != null && (f.kind == GeoKind.segment || f.kind == GeoKind.circle) &&
            curveCrossesLasso(f, lassoPolygon)) {
          crossed.add(i);
        }
      }
      _selectedGeometry = definingGeometry(page.geometry, crossed, stopAtPoints: true);
    }
    if (selectedGeometryLock case final id?) {
      _selectedGeometry = geometryGroupMembers(page.geometry, [id]);
    }
    _selectedStrokes = page.strokes.where((stroke) {
      // Ignore traces of hidden layers.
      if (stroke.layerIndex < page.layers.length &&
          !page.layers[stroke.layerIndex].visible) {
        return false;
      }
      // Ignorar herramientas especiales.
      if (stroke.tool == ToolType.eraser ||
          stroke.tool == ToolType.select ||
          stroke.tool == ToolType.lasso) {
        return false;
      }
      return isStrokeInLasso(stroke, lassoPolygon, lassoBounds);
    }).toList();

    // Pictures and text boxes come in when the loop takes in any part of their frame, or their
    // middle (hidden or blocked layers are ignored).
    bool selectable(int layer) => _isLayerVisible(layer) && !_isLayerLocked(layer);
    bool taken(Offset centre, List<Offset> frame) =>
        pointInPolygon(centre, lassoPolygon) || lassoTakesFrame(frame, lassoPolygon);
    _selectedImageIds = {
      for (final i in page.images)
        if (selectable(i.layerIndex) && !i.locked && taken(Offset(i.x, i.y), i.corners)) i.id,
    };
    _selectedTextIds = {
      for (final t in page.textItems)
        if (selectable(t.layerIndex) &&
            taken(Offset(t.x, t.y), [t.rect.topLeft, t.rect.topRight, t.rect.bottomRight, t.rect.bottomLeft]))
          t.id,
    };

    _lassoPath = [];
    final capture = _inkCapture;
    if (capture != null) {
      // Only what was written is wanted: a graph or a picture the loop ran over stays out of it.
      _selectedGeometry = {};
      _selectedImageIds = {};
      _selectedTextIds = {};
    }
    // Auto-shift to select tool to be able to move / resize.
    _holdSelection();
    _notifyToolContext();
    _notifyBottomBarContext();
    notifyListeners();
    if (capture != null) onInkCaptured?.call(capture, _inkCaptureGraph);
  }

  /// Select all visible and unlocked from the page (Ctrl + A).
  void selectAll() {
    _selectedGeometry = {for (var i=0; i<page.geometry.length; i++) i};
    bool ok(int layer) => _isLayerVisible(layer) && !_isLayerLocked(layer);
    _selectedStrokes = [
      for (final s in page.strokes)
        if (ok(s.layerIndex) &&
            s.tool != ToolType.eraser &&
            s.tool != ToolType.select &&
            s.tool != ToolType.lasso)
          s,
    ];
    _selectedImageIds = {for (final i in page.images) if (ok(i.layerIndex) && !i.locked) i.id};
    _selectedTextIds = {for (final t in page.textItems) if (ok(t.layerIndex)) t.id};
    _holdSelection();
    _notifyToolContext();
    _notifyBottomBarContext();
    notifyListeners();
  }

  /// Cut: copies and removes selection (a single unbeatable action).
  void cutSelectedStrokes() {
    copySelectedStrokes();
    deleteSelectedStrokes();
  }

  void clearLassoSelection() {
    _selectedStrokes = [];
    _clearItemSelection();
    _lassoPath = [];
    if (_selectToolIsLasso && _tool == ToolType.select) {
      // The selection is done with: back to what was in hand before the lasso.
      _tool = _toolBeforeLasso;
      _notifyToolContext();
      _notifyBottomBarContext();
    }
    _selectToolIsLasso = false;
    notifyListeners();
  }

  /// Returns select strokes to their original (unmoved) status.
  ///
  /// It's used by canceling a gesture of movement.
  void restoreStrokeSelection(List<Stroke> originals) {
    for (final original in originals) {
      final idx = page.strokes.indexWhere((s) => s.id == original.id);
      if (idx >= 0) {
        page.strokes[idx] = original;
      }
    }
    if (_gestureGeometry != null) page.geometry = _gestureGeometry!;
    _gestureGeometry = null;
    _selectedStrokes = List<Stroke>.from(originals);
    // Images and texts come back to where they were at the start of their moves.
    for (final img in _moveImagesBefore ?? const <ImageItem>[]) {
      final idx = page.images.indexWhere((i) => i.id == img.id);
      if (idx >= 0) page.images[idx] = img;
    }
    for (final txt in _moveTextsBefore ?? const <TextItem>[]) {
      final idx = page.textItems.indexWhere((t) => t.id == txt.id);
      if (idx >= 0) page.textItems[idx] = txt;
    }
    _moveImagesBefore = null;
    _moveTextsBefore = null;
    _touch();
  }

  /// Eliminates select strokes with a strap (to undo possible). Eliminates all selection of the
  /// strap (strokes, images and text) in a single unbeatable action. The blocked layers are not
  /// touched.
  /// Replaces hand-drawn strokes by the construction read from them, as one undo step.
  /// [added] uses indices relative to itself.
  void replaceStrokesWithGeometry(List<Stroke> consumed, List<Construction> added) {
    if (added.isEmpty) return;
    final removable = Set<Stroke>.identity()
      ..addAll(consumed.where((s) => !_isLayerLocked(s.layerIndex)));
    final geometryBefore = page.geometry;
    final start = geometryBefore.length;
    page.geometry = [
      ...geometryBefore,
      for (final n in added) n.reindex((i) => start + i),
    ];
    final before = List<Stroke>.of(page.strokes);
    page.strokes.removeWhere(removable.contains);
    final diff = CanvasAction.strokeDiff(before, page.strokes);
    _undoStack.push(CanvasAction(
      strokesRemoved: diff.strokesRemoved,
      strokesRemovedAt: diff.strokesRemovedAt,
      geometryBefore: geometryBefore,
      geometryAfter: page.geometry,
    ));
    clearLassoSelection();
    _notifyBottomBarContext();
    _touch();
  }

  /// Turns the selected construction back into ink and text: every line, circle and arc becomes
  /// an exact pen stroke in its own colour (so corners still meet), every point a dot, every
  /// fill a filled outline, and every name or measurement a text box where it stood.
  void convertSelectedGeometryToInk() {
    if (!hasSelectedGeometry) return;
    final nodes = page.geometry;
    final figures = resolveGeometry(nodes);
    final chosen = _selectedGeometry.toList()..sort();
    Stroke ink(List<Offset> outline, int color, {double size = 2.4, int? fill}) => Stroke(
      id: newId('st'),
      points: [for (final p in outline) StrokePoint.fromOffset(p, 0.5)],
      tool: ToolType.pen,
      colorValue: color,
      size: size,
      fillColorValue: fill,
      layerIndex: _activeLayerIndex,
      // No smoothing: the stroke runs through exactly these points, end to end.
      thinning: 0,
      smoothing: 0,
      streamline: 0,
    );
    final strokes = <Stroke>[];
    for (final i in chosen) {
      final f = figures[i];
      if (f == null) continue;
      final color = nodes[i].style.color;
      if (f.kind == GeoKind.region) {
        strokes.add(ink([...f.outline, f.outline.first], nodes[i].fill, size: 0.6, fill: nodes[i].fill));
      } else if (f.point) {
        strokes.add(ink([f.p, f.p + const Offset(0.05, 0)], color, size: 8));
      } else if (nodes[i].graph case final spec? when f.kind == GeoKind.graph) {
        // Axes in the graph's own colour, every curve in its own.
        final origin = graphToBox(spec, 0, 0);
        if (origin.dy >= 0 && origin.dy <= spec.size.height) {
          strokes.add(ink([
            for (var k = 0; k <= 16; k++) f.p + Offset(spec.size.width * k / 16, origin.dy),
          ], color, size: 1.4));
        }
        if (origin.dx >= 0 && origin.dx <= spec.size.width) {
          strokes.add(ink([
            for (var k = 0; k <= 16; k++) f.p + Offset(origin.dx, spec.size.height * k / 16),
          ], color, size: 1.4));
        }
        for (var k = 0; k < spec.functions.length; k++) {
          for (final outline in graphCurveOutlines(spec, f.p, k)) {
            strokes.add(ink(outline, spec.functions[k].style.color));
          }
        }
      } else {
        for (final outline in geometryOutlines(nodes, {i})) {
          strokes.add(ink(outline, color, fill: nodes[i].fill == 0 ? null : nodes[i].fill));
        }
      }
    }
    // Names and sizes, placed as they were shown (text metrics are estimated here).
    final words = [
      for (var i = 0; i < nodes.length; i++)
        figures[i] == null ? '' : geometryLabelText(nodes[i], figures[i]!),
    ];
    Size box(String text) => Size(text.length * 9.2 + 2, 20);
    final spots = layoutGeometryLabels(nodes, figures, [
      for (final w in words) w.isEmpty ? null : box(w),
    ]);
    final texts = [
      for (final i in chosen)
        if (spots[i] case final spot?)
          TextItem(
            id: newId('txt'),
            x: spot.dx + box(words[i]).width / 2,
            y: spot.dy + box(words[i]).height / 2,
            width: box(words[i]).width + 10,
            text: words[i],
            fontSize: 16,
            colorValue: nodes[i].style.color,
            layerIndex: _activeLayerIndex,
          ),
    ];
    page.geometry = deleteConstructions(nodes, _selectedGeometry);
    _selectedGeometry = {};
    page.strokes.addAll(strokes);
    page.textItems.addAll(texts);
    _undoStack.push(CanvasAction(
      strokesAdded: strokes,
      textItemsAdded: texts,
      geometryBefore: nodes,
      geometryAfter: page.geometry,
    ));
    clearLassoSelection();
    _notifyBottomBarContext();
    _touch();
  }

  void deleteSelectedStrokes() {
    if (!hasLassoSelection) return;
    final removable = Set<Stroke>.identity()
      ..addAll(_selectedStrokes.where((s) => !_isLayerLocked(s.layerIndex)));
    final images = selectedImages.where((i) => !i.locked && !_isLayerLocked(i.layerIndex)).toList();
    final texts = selectedTexts.where((t) => !_isLayerLocked(t.layerIndex)).toList();
    if (removable.isEmpty && images.isEmpty && texts.isEmpty && !hasSelectedGeometry) return;
    final geometryBefore = hasSelectedGeometry ? page.geometry : null;
    if (geometryBefore != null) page.geometry = deleteConstructions(geometryBefore, _selectedGeometry);
    _selectedGeometry = {};
    final before = List<Stroke>.of(page.strokes);
    page.strokes.removeWhere(removable.contains);
    _selectedStrokes.removeWhere(removable.contains);
    final imageIds = {for (final i in images) i.id};
    final textIds = {for (final t in texts) t.id};
    page.images.removeWhere((i) => imageIds.contains(i.id));
    page.textItems.removeWhere((t) => textIds.contains(t.id));
    _selectedImageIds.removeAll(imageIds);
    _selectedTextIds.removeAll(textIds);
    final diff = CanvasAction.strokeDiff(before, page.strokes);
    _undoStack.push(CanvasAction(
      strokesRemoved: diff.strokesRemoved,
      strokesRemovedAt: diff.strokesRemovedAt,
      geometryBefore: geometryBefore,
      geometryAfter: geometryBefore == null ? null : page.geometry,
      imagesRemoved: images,
      textItemsRemoved: texts,
    ));
    _notifyBottomBarContext();
    _touch();
  }

  /// Copy selection (prints, images and texts) to internal clipboard.
  static bool _renameClipboardPoints = false;

  static void _emptyClipboard() {
    _clipboardGeometry = [];
    _clipboardStrokes = [];
    _clipboardImages = [];
    _clipboardTexts = [];
    _clipboardPage = null;
  }

  void copySelectedStrokes({bool renamePoints = false}) {
    if (!hasLassoSelection) return;
    _clipboardGeometry = copyConstructions(page.geometry, _selectedGeometry);
    _renameClipboardPoints = renamePoints;
    _clipboardStrokes = List<Stroke>.from(_selectedStrokes);
    _clipboardImages = selectedImages;
    _clipboardTexts = selectedTexts;
    _clipboardPage = page;
    _notifyBottomBarContext();
  }

  /// Fits clipboard at the current page (in the active layer), moved [kPasteOffset] That's how we
  /// select what's glued.
  ///
  /// With [at] (a place that was held on the page) what is pasted is centred there instead.
  void pasteStrokes({Offset? at}) {
    if (!hasClipboard) return;
    // Filling into a blocked layer doesn't make sense.
    if (_isLayerLocked(_activeLayerIndex)) {
      _onLayerBlocked?.call();
      return;
    }
    var offset = const Offset(kPasteOffset, kPasteOffset);
    // On another page than it came from, where it lay there may be far outside what is shown:
    // it goes to the middle of the view.
    if (at == null && !identical(_clipboardPage, page)) at = _viewCentre;
    if (at != null) {
      final places = <Offset>[
        for (final s in _clipboardStrokes)
          for (final p in s.points) Offset(p.x, p.y),
        for (final i in _clipboardImages) Offset(i.x, i.y),
        for (final t in _clipboardTexts) Offset(t.x, t.y),
        for (final n in _clipboardGeometry)
          if (n.kind == GeoKind.point)
            n.position
          else if (n.graph != null)
            n.position + n.graph!.size.center(Offset.zero),
      ];
      if (places.isNotEmpty) offset = at - polygonBounds(places).center;
    }
    // They preserve color, fill, figure and settings and stick them to the active layer.
    final strokes = [
      for (final s in _clipboardStrokes)
        s.translated(offset).copyWith(id: newId('st'), layerIndex: _activeLayerIndex),
    ];
    final images = [
      for (final i in _clipboardImages)
        i.copyWith(
          id: newId('img'),
          x: i.x + offset.dx,
          y: i.y + offset.dy,
          layerIndex: _activeLayerIndex,
        ),
    ];
    final texts = [
      for (final t in _clipboardTexts)
        t.copyWith(
          id: newId('txt'),
          x: t.x + offset.dx,
          y: t.y + offset.dy,
          layerIndex: _activeLayerIndex,
        ),
    ];
    final geometryBefore = _clipboardGeometry.isEmpty ? null : page.geometry;
    _selectedGeometry = {};
    if (geometryBefore != null) {
      final pasted = [...geometryBefore];
      final start = pasted.length;
      final used = {for (final n in [...geometryBefore, ..._clipboardGeometry]) n.label};
      final lockIds = <String, String>{};
      for (final n in _clipboardGeometry) {
        final label = _renameClipboardPoints && n.isPoint && n.label.isNotEmpty ? nextPointName(used) : n.label;
        used.add(label);
        _selectedGeometry.add(pasted.length);
        pasted.add(n.reindex((i) => start + i).edit(
          position: n.position + offset,
          label: label,
          locks: [for (final id in n.locks) lockIds.putIfAbsent(id, () => newId('geo'))],
        ));
      }
      page.geometry = pasted;
    }
    page.strokes.addAll(strokes);
    page.images.addAll(images);
    page.textItems.addAll(texts);
    _undoStack.push(CanvasAction(
      geometryBefore: geometryBefore,
      geometryAfter: geometryBefore == null ? null : page.geometry,
      strokesAdded: strokes,
      imagesAdded: images,
      textItemsAdded: texts,
    ));
    _selectedStrokes = strokes;
    _selectedImageIds = {for (final i in images) i.id};
    _selectedTextIds = {for (final t in texts) t.id};
    _notifyBottomBarContext();
    _touch();
  }

  bool get hasClipboard =>
      _clipboardGeometry.isNotEmpty ||
      _clipboardStrokes.isNotEmpty ||
      _clipboardImages.isNotEmpty ||
      _clipboardTexts.isNotEmpty;

  /// The color of the selected (unbeatable) strokes changes. The stuffed strokes retain their
  /// fill and only the ink changes.
  void recolorSelection(Color color) {
    _editSelection((s) => s.copyWith(colorValue: color.toARGB32()));
  }

  /// Multiples the thickness of the selected strokes (unbeatable).
  void scaleSelectionThickness(double factor) {
    _editSelection((s) => s.copyWith(size: (s.size * factor).clamp(0.5, 120.0)));
  }

  /// Apply [edit] to each select step (with the exception of blocked layers), replacing them at
  /// their place and registering a single action to undo them.
  void _editSelection(Stroke Function(Stroke) edit) {
    if (_selectedStrokes.isEmpty) return;
    final positions = <String, int>{
      for (var i = 0; i < page.strokes.length; i++) page.strokes[i].id: i,
    };
    final before = <Stroke>[]; // originales editados
    final edited = <Stroke>[]; // sus reemplazos (mismo id, mismo orden)
    final newSelection = <Stroke>[];
    for (final original in _selectedStrokes) {
      final idx = positions[original.id];
      if (idx == null || _isLayerLocked(original.layerIndex)) {
        newSelection.add(original);
        continue;
      }
      final replacement = edit(original);
      page.strokes[idx] = replacement;
      before.add(original);
      edited.add(replacement);
      newSelection.add(replacement);
    }
    if (before.isEmpty) return;
    _selectedStrokes = newSelection;
    // The ids → Undo / Redo misplace (z-order intact).
    _undoStack.push(CanvasAction(strokesRemoved: before, strokesAdded: edited));
    _touch();
  }

  /// Replace select strokes with a text box with [text] (result of the write recognition), at the
  /// same place and with a letter size consistent with the height of the letter. A single action to
  /// get rid of.
  void convertSelectionToText(String text) {
    final removable = _selectedStrokes
        .where((s) => !_isLayerLocked(s.layerIndex))
        .toList();
    if (removable.isEmpty || text.trim().isEmpty) return;
    final bounds = selectionBounds(removable);
    final lines = '\n'.allMatches(text.trim()).length + 1;
    final fontSize = (bounds.height / lines * 0.75).clamp(12.0, 96.0);
    final item = TextItem(
      id: newId('txt'),
      x: bounds.center.dx,
      y: bounds.center.dy,
      width: bounds.width.clamp(120.0, 4000.0),
      text: text.trim(),
      fontSize: fontSize,
      colorValue: removable.first.colorValue,
      layerIndex: removable.first.layerIndex,
    );
    final before = List<Stroke>.of(page.strokes);
    final removeSet = Set<Stroke>.identity()..addAll(removable);
    page.strokes.removeWhere(removeSet.contains);
    page.textItems.add(item);
    final diff = CanvasAction.strokeDiff(before, page.strokes);
    _undoStack.push(CanvasAction(
      strokesRemoved: diff.strokesRemoved,
      strokesRemovedAt: diff.strokesRemovedAt,
      textItemsAdded: [item],
    ));
    _selectedStrokes = [];
    _touch();
  }

  /// Double selection (copy + stick moved) without touching the user's clipboard.
  void duplicateSelectedStrokes({bool renamePoints = false}) {
    if (!hasLassoSelection) return;
    final saved = (_clipboardStrokes, _clipboardImages, _clipboardTexts, _clipboardGeometry, _renameClipboardPoints);
    final savedPage = _clipboardPage;
    copySelectedStrokes(renamePoints: renamePoints);
    pasteStrokes();
    _clipboardStrokes = saved.$1;
    _clipboardImages = saved.$2;
    _clipboardTexts = saved.$3;
    _clipboardGeometry = saved.$4;
    _renameClipboardPoints = saved.$5;
    _clipboardPage = savedPage;
    _notifyBottomBarContext();
  }

  // ------------------------------------------------------------------ Transform selection (scale /
  // rotate)
  // --------------------------------------------------------------------------------------------------

  /// Apply an incremental ** transformation to selection: [scaleFactor] and [rotationAngle]
  /// (radiants) about [pivotPoint].
  ///
  /// - Stretch: their points (and their thickness with scale) are transformed. - Images: centre,
  /// size and rotation. - Texts: position, width and letter size are held up.
  ///   (a text box does not have rotation).
  ///
  /// The initial status is saved first time so that [commitTransformSelection] I have been trying
  /// to get a single undone action.
  void transformSelectedStrokes({
    required double scaleFactor,
    required double rotationAngle,
    required Offset pivotPoint,
    Offset translate = Offset.zero,
  }) {
    if (!hasLassoSelection) return;
    final cosA = cos(rotationAngle);
    final sinA = sin(rotationAngle);
    Offset map(double x, double y) {
      final dx = (x - pivotPoint.dx) * scaleFactor;
      final dy = (y - pivotPoint.dy) * scaleFactor;
      return Offset(
        dx * cosA - dy * sinA + pivotPoint.dx + translate.dx,
        dx * sinA + dy * cosA + pivotPoint.dy + translate.dy,
      );
    }

    if (!_mapSelectedPoints((p) => map(p.dx, p.dy), incremental: true, scale: scaleFactor)) return;
    for (final original in List<Stroke>.from(_selectedStrokes)) {
      if (_isLayerLocked(original.layerIndex)) continue;
      final newPoints = [
        for (final p in original.points)
          StrokePoint.fromOffset(map(p.x, p.y), p.pressure),
      ];
      // copyWith preserves layer, figure, fill and adjustments.
      final newStroke = original.copyWith(
        points: newPoints,
        size: original.size * scaleFactor,
      );
      // Replace the figure onto the page (same place = same z-order).
      final idx = page.strokes.indexWhere((s) => s.id == original.id);
      if (idx >= 0) page.strokes[idx] = newStroke;
      final selIdx = _selectedStrokes.indexOf(original);
      if (selIdx >= 0) _selectedStrokes[selIdx] = newStroke;
    }

    _transformImagesBefore ??=
        selectedImages.where((i) => !i.locked && !_isLayerLocked(i.layerIndex)).toList();
    _transformTextsBefore ??=
        selectedTexts.where((t) => !_isLayerLocked(t.layerIndex)).toList();
    final imageIds = {for (final i in _transformImagesBefore!) i.id};
    final textIds = {for (final t in _transformTextsBefore!) t.id};
    for (var i = 0; i < page.images.length; i++) {
      final img = page.images[i];
      if (!imageIds.contains(img.id)) continue;
      final c = map(img.x, img.y);
      page.images[i] = img.copyWith(
        x: c.dx,
        y: c.dy,
        width: max(4.0, img.width * scaleFactor),
        height: max(4.0, img.height * scaleFactor),
        rotation: img.rotation + rotationAngle,
      );
    }
    for (var i = 0; i < page.textItems.length; i++) {
      final t = page.textItems[i];
      if (!textIds.contains(t.id)) continue;
      final c = map(t.x, t.y);
      page.textItems[i] = t.copyWith(
        x: c.dx,
        y: c.dy,
        width: max(24.0, t.width * scaleFactor),
        fontSize: (t.fontSize * scaleFactor).clamp(6.0, 400.0),
      );
    }
    _touchLive();
  }

  /// Confirm the transformation of selection: a single action to undo with strokes, images and
  /// texts.
  void commitTransformSelection(List<Stroke> before) {
    final imagesBefore = _transformImagesBefore ?? const <ImageItem>[];
    final textsBefore = _transformTextsBefore ?? const <TextItem>[];
    _transformImagesBefore = null;
    _transformTextsBefore = null;
    if (!hasLassoSelection) return;
    final imageIds = {for (final i in imagesBefore) i.id};
    final textIds = {for (final t in textsBefore) t.id};
    _undoStack.push(
      CanvasAction(
        geometryBefore: _gestureGeometry,
        geometryAfter: _gestureGeometry == null ? null : page.geometry,
        strokesRemoved: before,
        strokesAdded: List<Stroke>.from(_selectedStrokes),
        imagesRemoved: imagesBefore,
        imagesAdded: page.images.where((i) => imageIds.contains(i.id)).toList(),
        textItemsRemoved: textsBefore,
        textItemsAdded:
            page.textItems.where((t) => textIds.contains(t.id)).toList(),
      ),
    );
    _gestureGeometry = null;
    _touch();
  }

  // ------------------------------------------------------------------ Select hyt-Test (select
  // tool) ----------------------------------------------------------------------------------

  /// Select the nearest step to [worldPoint].
  ///
  /// It's used with select tool: when you play a tap, select (if there's no other select) or add /
  /// remove from selection. Returns true if some pull was selected.
  /// Picks the construction object under [worldPoint] with the move tool, together with the
  /// points it is built from, so that dragging it moves it. Returns whether something was hit.
  bool selectGeometryAt(Offset worldPoint, {bool pointsOnly = false}) {
    final nodes = page.geometry;
    if (nodes.isEmpty) return false;
    final best = hitConstruction(nodes, worldPoint, 18 / _scale, pointsOnly: pointsOnly);
    if (best == null) return false;
    final picked = nodes[best].locks.isEmpty
        ? definingGeometry(nodes, {best})
        : geometryGroupMembers(nodes, nodes[best].locks);
    _selectedImageId = null;
    _selectedStrokes = [];
    _selectedGeometry = picked;
    _notifyBottomBarContext();
    notifyListeners();
    return true;
  }

  bool selectStrokeAt(Offset worldPoint) {
    final hit = StrokeEngine.findStrokeAt(
      worldPoint,
      page.strokes,
      maxDistance: 20.0 / _scale,
    );
    if (hit == null) return false;
    _selectedImageId = null;
    if (_selectedStrokes.contains(hit)) {
      _selectedStrokes.remove(hit);
    } else {
      _selectedStrokes = [hit];
    }
    _touch();
    return true;
  }

  /// Retiring all the strokes select by a [delta] total from [before].
  ///
  /// [before] is the original state of the strokes before starting to move. Each original tripple
  /// is moved by the complete (non incremental) delta to avoid accumulation while trawling.
  ///
  /// The figure of `page.strokes` by ** id ** (but not by instance) because after the first frame
  /// the originals have been replaced and `indexOf` I'll have to get back -1.
  bool _mapSelectedPoints(Offset Function(Offset) map, {required bool incremental, double scale = 1}) {
    if (!hasSelectedGeometry) return true;
    final source = incremental ? page.geometry : _gestureGeometry ?? page.geometry;
    final next = transformConstructions(source, _selectedGeometry, map, scale);
    if (identical(next, source)) return false;
    _gestureGeometry ??= page.geometry;
    page.geometry = next;
    return true;
  }

  void moveSelectedStrokes(Offset delta, {required List<Stroke> before}) {
    if (!_mapSelectedPoints((p) => p + delta, incremental: false)) return;
    // Images and text from the loop: they move from their initial status.
    _moveImagesBefore ??=
        selectedImages.where((i) => !i.locked && !_isLayerLocked(i.layerIndex)).toList();
    _moveTextsBefore ??=
        selectedTexts.where((t) => !_isLayerLocked(t.layerIndex)).toList();
    for (final img in _moveImagesBefore!) {
      final idx = page.images.indexWhere((i) => i.id == img.id);
      if (idx >= 0) page.images[idx] = img.copyWith(x: img.x + delta.dx, y: img.y + delta.dy);
    }
    for (final txt in _moveTextsBefore!) {
      final idx = page.textItems.indexWhere((t) => t.id == txt.id);
      if (idx >= 0) {
        page.textItems[idx] = txt.copyWith(x: txt.x + delta.dx, y: txt.y + delta.dy);
      }
    }
    // Filtering strokes into blocked layers: these do not move.
    final movable = before.where((s) => !_isLayerLocked(s.layerIndex)).toList();
    if (movable.isEmpty) {
      _touchLive();
      return;
    }
    // Index by id of the page (a passing, no indexWhere by step).
    final positions = <String, int>{
      for (var i = 0; i < page.strokes.length; i++) page.strokes[i].id: i,
    };
    _selectedStrokes = [];
    for (final original in movable) {
      final newStroke = original.translated(delta);
      // Search for id (not by identity)) after the first frame, the original object is no longer at
      // page.strok.
      final idx = positions[original.id];
      if (idx != null) page.strokes[idx] = newStroke;
      _selectedStrokes.add(newStroke);
    }
    // During trawl: Untidy repainting (saved at release).
    _touchLive();
  }

  /// Confirm the movement of select strokes (push action to undo). Confirm the movement: a single
  /// action with strokes, images and text (same ids → undo them back to their place without
  /// changing their order).
  void commitMoveStrokes(List<Stroke> before) {
    if (!hasLassoSelection) return;
    final movedIds = {for (final s in _selectedStrokes) s.id};
    final imagesBefore = _moveImagesBefore ?? const <ImageItem>[];
    final textsBefore = _moveTextsBefore ?? const <TextItem>[];
    final imageIds = {for (final i in imagesBefore) i.id};
    final textIds = {for (final t in textsBefore) t.id};
    _undoStack.push(
      CanvasAction(
        geometryBefore: _gestureGeometry,
        geometryAfter: _gestureGeometry == null ? null : page.geometry,
        strokesRemoved: before.where((s) => movedIds.contains(s.id)).toList(),
        strokesAdded: List<Stroke>.from(_selectedStrokes),
        imagesRemoved: imagesBefore,
        imagesAdded: page.images.where((i) => imageIds.contains(i.id)).toList(),
        textItemsRemoved: textsBefore,
        textItemsAdded: page.textItems.where((t) => textIds.contains(t.id)).toList(),
      ),
    );
    _moveImagesBefore = null;
    _moveTextsBefore = null;
    _gestureGeometry = null;
    _touch();
  }
}
