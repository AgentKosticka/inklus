// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants.dart';
import '../models/document.dart';
import '../models/id.dart';
import '../models/flashcard.dart';
import '../models/note.dart';
import '../models/construction.dart';
import '../models/function_graph.dart';
import 'function_plot.dart';
import 'geometry_labels.dart';
import 'geometry_transform.dart';
import 'sketch_to_geometry.dart';
import '../models/image_item.dart';
import '../models/page.dart';
import '../models/stroke.dart';
import '../models/template.dart';
import '../models/text_item.dart';
import '../services/error_log.dart';
import '../services/storage_service.dart';
import '../utils/geometry_utils.dart';
import 'bucket_fill.dart';
import 'eraser.dart';
import 'lasso.dart';
import 'ruler.dart';
import 'shape_detector.dart';
import 'stroke_engine.dart';
import 'undo_stack.dart';

part 'canvas_layers.dart';
part 'canvas_selection.dart';
part 'canvas_view.dart';

/// The central light and light light light and light light light.
///
/// Management: current document, tool / color / thickness, transformation (zoom / bread), figure in
/// progress, selection of images and Undo / Redo. The whole mutable state lives here and views are
/// subscribed to with `ListenableBuilder`The coordinates of the strokes are "world" (independent of
/// the zoom) and the transformation only affects the sight. Status and utilities share with the
/// parts of the controller ([_CanvasLayers], [_CanvasView], [_CanvasSelection]) and implements it
/// [CanvasController].
abstract class _CanvasCore extends ChangeNotifier {
  Page get page;
  Size get sheetSize;
  UndoStack get _undoStack;
  ToolType get _tool;
  set _tool(ToolType value);
  set _selectedImageId(String? value);
  VoidCallback? get _onLayerBlocked;

  // From [_CanvasLayers].
  int get _activeLayerIndex;
  bool _isLayerLocked(int layerIndex);
  bool _isLayerVisible(int layerIndex);

  // From [_CanvasView].
  double get _scale;

  // Continuous movement between fixed leaves (implemented at [CanvasController]).
  ({Page page, double dy})? _neighbor(int delta);
  void _enterNeighborPage(int delta);
  bool get continuousScroll;

  /// Retirement of contents: Repaint and saved schedule.
  void _touch();

  /// Live change (drag): only reprints and keeps them at confirmation.
  void _touchLive();
  void _notifyToolContext();
  void _notifyBottomBarContext();

  /// The point of the page in the middle of what is shown, or null before anything is.
  Offset? get _viewCentre;

  bool get zoomLocked;

  /// Notes down, a moment later, how the note is being looked at.
  void _rememberViewSoon();

  /// Puts the view back where the note was left.
  void _restoreView();

  /// The paper of a page that grows, grown if the view has reached its end: [viewEnd] is the
  /// bottom of the view on a long page, its right edge on a wide one.
  Rect _grown(Rect strip, double viewEnd);
}

/// The information from the canvas that IU translates and displays.
enum ControllerNotice { stylusDetected, pageDeleted }

class CanvasController extends _CanvasCore
    with _CanvasLayers, _CanvasView, _CanvasSelection {
  final StorageService _storage;

  // ignore: prefer_final_fields (replaced when an earlier version is restored)
  Note _note;
  String _notebookId;
  int _pageIndex = 0;

  // ---- Herramientas ----
  @override
  ToolType _tool = ToolType.pen;
  Color _color = kDefaultStrokeColor;
  final Map<ToolType, double> _toolSizes = Map.of(kDefaultToolSizes);
  bool _fingerDrawingEnabled = true;
  ShapeMode _shapeMode = ShapeMode.hold;

  // ---- Pressure / Streamline adjustments per tool -- -- --
  final Map<ToolType, double> _thinning = Map.of(kDefaultThinning);

  /// Pencil sensitibility per tool (-1 firm)
  final Map<ToolType, double> _pressureCurve = {};
  final Map<ToolType, double> _smoothing = Map.of(kDefaultSmoothing);
  final Map<ToolType, double> _streamline = Map.of(kDefaultStreamline);

  // ---- Track in progress -- -- The active figure shares this mutifiable list: add an item to an O
  // (1) (earlier the whole list was copied at each event → O (N) by figure).
  List<StrokePoint> _activePoints = [];
  Stroke? _activeStroke;
  List<Offset> _activeEraserPath = [];
  bool _isDrawing = false;

  // ---- Image selection -- --
  @override
  String? _selectedImageId;

  // -- -- magnetic guides (snap) -- --
  List<double> _snapVerticalGuides = [];
  List<double> _snapHorizontalGuides = [];
  List<double> get snapVerticalGuides => _snapVerticalGuides;
  List<double> get snapHorizontalGuides => _snapHorizontalGuides;

  void setSnapGuides(List<double> vertical, List<double> horizontal) {
    _snapVerticalGuides = vertical;
    _snapHorizontalGuides = horizontal;
    notifyListeners();
  }

  void clearSnapGuides() {
    _snapVerticalGuides = [];
    _snapHorizontalGuides = [];
  }

  // -- -- Virtual rule -- --
  bool _rulerEnabled = false;
  RulerType _rulerType = RulerType.straight;
  Offset _rulerCenter = Offset.zero;
  double _rulerAngle = 0; // radianes

  /// Loan / bow to which the currently occurring figure is attached (null = free).
  RulerSnap? _rulerSnap;

  // ---- Lupa ----
  bool _magnifierEnabled = false;
  Offset _magnifierPosition = Offset.zero;
  double _magnifierZoom = kMagnifierDefaultZoom;

  /// History of breaking up ** by page **: changing the page (by hand or by continuous movement)
  /// no longer lose what could be broken up.
  final Map<String, UndoStack> _undoStacks = {};
  @override
  UndoStack get _undoStack =>
      _undoStacks.putIfAbsent(page.id, () => UndoStack(maxDepth: kMaxUndoDepth));

  // ---- Granular Notists -- -- They allow the editor's bar and his popovers to be rebuilt only
  // after what really matters to them changes, rather than at every stage.
  /// It changes when: tool, rulerEnabled, magnifierEnabled.
  final ValueNotifier<int> _toolContextNotifier = ValueNotifier<int>(0);
  ValueListenable<int> get toolContextNotifier => _toolContextNotifier;

  /// It changes when: tool, color, toolSize, shapeDetection, fingerDrawing, selectedStrokes,
  /// hasClipboard.
  final ValueNotifier<int> _bottomBarContextNotifier = ValueNotifier<int>(0);
  ValueListenable<int> get bottomBarContextNotifier => _bottomBarContextNotifier;

  int _toolContextVersion = 0;
  int _bottomBarContextVersion = 0;

  /// Notifies only to the users of the tool rail.
  @override
  void _notifyToolContext() {
    _toolContextNotifier.value = ++_toolContextVersion;
  }

  /// Notititidate only to the list people at the bottom bar.
  @override
  void _notifyBottomBarContext() {
    _bottomBarContextNotifier.value = ++_bottomBarContextVersion;
  }

  int? _lastToolKey;
  int? _lastBottomBarKey;

  /// In addition to tipping out general listeners, notify granular notify ** only if they have
  /// been changing what they have shown **. Thus the tool rail and the bottom bar are held up and
  /// they have to be rebuilt at every point of the figure.
  @override
  void notifyListeners() {
    final toolKey = Object.hash(_tool, _rulerEnabled, _rulerType, _magnifierEnabled);
    if (toolKey != _lastToolKey) {
      _lastToolKey = toolKey;
      _notifyToolContext();
    }
    final bottomKey = Object.hash(
      _tool,
      _color,
      toolSize,
      _shapeMode,
      _fingerDrawingEnabled,
      selectionCount,
      hasClipboard,
    );
    if (bottomKey != _lastBottomBarKey) {
      _lastBottomBarKey = bottomKey;
      _notifyBottomBarContext();
    }
    super.notifyListeners();
  }

  /// The confirmed layer of the canvas uses the contents (strokes / images / template) to figure
  /// out how to really repaint.
  int _contentVersion = 0;
  int get contentVersion => _contentVersion;

  /// Presentation Mode / slate: Hide all bars.
  bool _presentationMode = false;
  bool get presentationMode => _presentationMode;

  /// Filling and tipping (subtle vibration).
  bool _hapticEnabled = true;
  bool get hapticEnabled => _hapticEnabled;

  /// Callback called as an attempt to edit into a blocked layer.
  @override
  VoidCallback? _onLayerBlocked;

  /// Record the locked layer callback.
  set onLayerBlocked(VoidCallback? cb) => _onLayerBlocked = cb;

  Timer? _saveTimer;

  CanvasController(this._storage, {Note? initial, String? notebookId})
      : _note = initial ?? Note.newBlank(),
        _notebookId = notebookId ?? '' {
    _loadInputPrefs();
    _restoreViewPending = true;
  }

  /// Wait after last change before saving onto disk. It's short at first: before it was
  /// configurable (up to 30 min) and as each step restarts the waiting, an unexpected closure could
  /// lose minutes of work.
  Duration get autosaveDebounce => kSaveDebounce;

  /// It challenges a ** fixed sheet ** (focused on the world's origin) to avoid missing its
  /// sight: if the on-screen sheet is bigger than the Viewport, its edges cannot be more than as
  /// far as [margin] px; if minor, moves freely but without leaving the Viewport.
  @visibleForTesting
  static Offset clampSheetTranslate(
    Offset translate,
    double scale,
    Size sheet,
    Size viewport, {
    double margin = 48,
  }) =>
      clampToWorldRect(
        translate,
        scale,
        Rect.fromCenter(center: Offset.zero, width: sheet.width, height: sheet.height),
        viewport,
        margin: margin,
      );

  /// How [clampSheetTranslate] for any rectangle of the world (the current leaf and its neighbours
  /// in continuous displacement).
  static Offset clampToWorldRect(
    Offset translate,
    double scale,
    Rect world,
    Size viewport, {
    double margin = 48,
  }) {
    double axis(double t, double lo, double hi, double viewLen) {
      final a = margin - lo * scale; // borde inicial en el margen
      final b = viewLen - margin - hi * scale; // borde final en el margen
      return t.clamp(min(a, b), max(a, b));
    }

    return Offset(
      axis(translate.dx, world.left, world.right, viewport.width),
      axis(translate.dy, world.top, world.bottom, viewport.height),
    );
  }

  // ------------------------------------------------------------------ Continuous displacement
  // between fixed sheets
  // --------------------------------------------------------------------------------------------------

  /// Separation (world) between stacked leaves.
  static const double pageGap = 48;

  static const _prefContinuousScroll = 'continuous_scroll';
  bool _continuousScroll = true;

  /// The fixed leaves are stacked up vertically and moved from one to another (as GoodNotes/
  /// Notability).
  @override
  bool get continuousScroll => _continuousScroll;

  static const _prefTwoFingerUndo = 'two_finger_undo';
  static const _prefZoomLocked = 'zoom_locked';
  bool _zoomLocked = false;

  /// The zoom stays as it is: two fingers only move the page. For writing without the page
  /// jumping to another size under a resting hand.
  @override
  bool get zoomLocked => _zoomLocked;

  void setZoomLocked(bool value) {
    if (value == _zoomLocked) return;
    _zoomLocked = value;
    notifyListeners();
    SharedPreferences.getInstance()
        .then((p) => p.setBool(_prefZoomLocked, value))
        .catchError((_) => false);
  }

  /// Opens the menu of the construction object [index], which was touched at [world] ([global]
  /// on screen). Set by the layer that owns those menus, for the others to ask.
  void Function(int index, Offset world, Offset global)? showObjectMenu;

  /// Lets the page run on after a flick at [velocity] (screen units a second). Set by the
  /// canvas, which owns the clock; used by every layer that scrolls the page.
  void Function(Offset velocity)? onFling;

  /// The pen has just come down. Whatever a finger was doing at that moment was the hand
  /// settling on the page: every layer takes it back.
  final penLanded = ValueNotifier<int>(0);
  static const _prefEraserAutoRevert = 'eraser_auto_revert';
  static const _prefStrictPalm = 'strict_palm_rejection';
  bool _twoFingerUndo = false;
  bool _strictPalmRejection = false;
  bool _eraserAutoRevert = true;
  ToolType _toolBeforeEraser = ToolType.pen;

  /// Touch quickly with two fingers = Undo (default off: by scrolling the page, the last step was
  /// deleted).
  bool get twoFingerUndo => _twoFingerUndo;

  /// With the pencil floating around, the finger does nothing (nor does it move or zoom). Fold by
  /// default: just the finger navigate.
  bool get strictPalmRejection => _strictPalmRejection;

  void setStrictPalmRejection(bool value) {
    if (value == _strictPalmRejection) return;
    _strictPalmRejection = value;
    notifyListeners();
    SharedPreferences.getInstance()
        .then((p) => p.setBool(_prefStrictPalm, value))
        .catchError((_) => false);
  }

  /// Following a pint of draft, it goes back to the earlier tool.
  bool get eraserAutoRevert => _eraserAutoRevert;

  void setTwoFingerUndo(bool value) {
    if (value == _twoFingerUndo) return;
    _twoFingerUndo = value;
    notifyListeners();
    SharedPreferences.getInstance()
        .then((p) => p.setBool(_prefTwoFingerUndo, value))
        .catchError((_) => false);
  }

  void setEraserAutoRevert(bool value) {
    if (value == _eraserAutoRevert) return;
    _eraserAutoRevert = value;
    notifyListeners();
    SharedPreferences.getInstance()
        .then((p) => p.setBool(_prefEraserAutoRevert, value))
        .catchError((_) => false);
  }

  void setContinuousScroll(bool value) {
    if (value == _continuousScroll) return;
    _continuousScroll = value;
    notifyListeners();
    SharedPreferences.getInstance()
        .then((p) => p.setBool(_prefContinuousScroll, value))
        .catchError((_) => false);
  }

  /// Neighbor's page ([delta] = ± 1) and its vertical (world) displacement relative to the current,
  /// or null if there isn't or isn't some as a fixed sheet.
  @override
  ({Page page, double dy})? _neighbor(int delta) {
    if (!_continuousScroll || !page.template.isFinite) return null;
    final i = _pageIndex + delta;
    if (i < 0 || i >= pageCount) return null;
    final other = _note.pages[i];
    if (!other.template.isFinite) return null;
    final dy = page.template.sheetSize.height / 2 +
        pageGap +
        other.template.sheetSize.height / 2;
    return (page: other, dy: delta > 0 ? dy : -dy);
  }

  /// Visible neighbor sheets to paint them around the current one.
  List<({Page page, double dy})> get stackedNeighbors => [
        ?_neighbor(-1),
        ?_neighbor(1),
      ];

  /// It goes to the neighbor's page and keeps what you see on screen (the view moves as well as the
  /// world's origin).
  @override
  void _enterNeighborPage(int delta) {
    final n = _neighbor(delta);
    if (n == null) return;
    _pageIndex += delta;
    _resetPageState();
    _translate += Offset(0, n.dy * _scale);
    _notifyBottomBarContext();
  }

  /// Yes [world] It's a place to be. It's a place to be. It's a place to be.
  Offset _adoptPageAt(Offset world) {
    for (final delta in const [-1, 1]) {
      final n = _neighbor(delta);
      if (n == null) continue;
      final size = n.page.template.sheetSize;
      final rect = Rect.fromCenter(
          center: Offset(0, n.dy), width: size.width, height: size.height);
      if (rect.contains(world)) {
        _enterNeighborPage(delta);
        notifyListeners();
        return world - Offset(0, n.dy);
      }
    }
    return world;
  }

  // ------------------------------------------------------------------
  // Accesores
  // ------------------------------------------------------------------

  Note get note => _note;
  String get notebookId => _notebookId;

  List<Page> get pages => _note.pages;
  @override
  Page get page => _note.pages[_pageIndex];
  int get pageIndex => _pageIndex;
  int get pageCount => _note.pages.length;

  ToolType get tool => _tool;
  Color get color => _color;
  double get toolSize => _toolSizes[_tool] ?? kDefaultToolSizes[ToolType.pen]!;
  bool get fingerDrawingEnabled => _fingerDrawingEnabled;

  /// true if currently the tool writes ink (pens and non-highlight).
  bool get isInkTool => const {
        ToolType.pen,
        ToolType.pencil,
        ToolType.calligraphy,
        ToolType.brush,
        ToolType.marker,
        ToolType.spray,
      }.contains(_tool);

  /// The range of size allowed for the current tool.
  (double, double) get sizeRange => kToolSizeRanges[_tool] ?? (2, 14);

  Stroke? get activeStroke => _activeStroke;
  bool get isDrawing => _isDrawing;
  List<Offset> get activeEraserPath => _activeEraserPath;
  String? get selectedImageId => _selectedImageId;
  bool get canUndo => _undoStack.canUndo;
  bool get canRedo => _undoStack.canRedo;

  // - rule.
  bool get rulerEnabled => _rulerEnabled;
  RulerType get rulerType => _rulerType;
  Offset get rulerCenter => _rulerCenter;
  double get rulerAngle => _rulerAngle;

  /// Current rule geometry (depending on zoom: fixed size on screen).
  RulerGeometry get rulerGeometry => RulerGeometry(
        type: _rulerType,
        center: _rulerCenter,
        angle: _rulerAngle,
        scale: _scale,
      );

  // ---- Lupa ----
  bool get magnifierEnabled => _magnifierEnabled;
  Offset get magnifierPosition => _magnifierPosition;
  double get magnifierZoom => _magnifierZoom;
  double get magnifierRadius => kMagnifierRadius;

  /// Radio (world) of today's purging circle.
  double get eraserRadius => _toolSizes[ToolType.eraser]! / 2;

  /// Current finite sheet size (sheet or custom without padding).
  @override
  Size get sheetSize => page.template.sheetSize;

  // ------------------------------------------------------------------
  // Herramientas
  // ------------------------------------------------------------------

  /// Geometry tool in use, or null while any ordinary tool (pen, eraser, lasso…) has the page.
  GeoTool? _geoTool;
  GeoTool? get geoTool => _geoTool;
  bool get geometryToolsActive => _geoTool != null;

  /// Functions tool in use, or null while anything else has the page. Never set together with
  /// [geoTool]: the two bars take each other's place.
  GraphTool? _graphTool;
  GraphTool? get graphTool => _graphTool;
  /// The paper of a page that grows, a sheet longer when the view has come within half a sheet
  /// of its end. It grows only while there is something written near enough to that end: an
  /// empty page does not run away from whoever scrolls along it.
  @override
  Rect _grown(Rect strip, double viewEnd) {
    final wide = page.template.extent == PageExtent.wide;
    final sheet = wide ? PageTemplate.sheetWidth : PageTemplate.sheetHeight;
    final start = wide ? strip.left : strip.top;
    if (viewEnd < (wide ? strip.right : strip.bottom) - sheet * 0.5) return strip;
    final written = _farthestContent(start, wide);
    final most = max(sheet, written - start + sheet * 2);
    final length = min(page.template.scrollLength + sheet, most);
    if (length <= page.template.scrollLength) return strip;
    page.template = page.template.copyWith(scrollLength: length);
    _touchLive();
    return page.template.strip!;
  }

  int _farthestVersion = -1;
  bool _farthestWide = false;
  double _farthest = 0;

  /// How far along the page anything has been put, down it or (with [wide]) across it;
  /// [fallback] on an empty page.
  double _farthestContent(double fallback, bool wide) {
    if (_farthestVersion == _contentVersion && _farthestWide == wide) return _farthest;
    var far = fallback;
    for (final s in page.strokes) {
      for (final p in s.points) {
        final v = wide ? p.x : p.y;
        if (v > far) far = v;
      }
    }
    for (final i in page.images) {
      far = max(far, wide ? i.bounds.right : i.bounds.bottom);
    }
    for (final t in page.textItems) {
      far = max(far, wide ? t.rect.right : t.rect.bottom);
    }
    final figures = resolveGeometry(page.geometry);
    for (final f in figures) {
      if (f == null) continue;
      far = max(
        far,
        f.kind == GeoKind.graph
            ? (wide ? f.box.right : f.box.bottom)
            : (wide ? f.p.dx : f.p.dy),
      );
    }
    _farthestVersion = _contentVersion;
    _farthestWide = wide;
    return _farthest = far;
  }

  // ---- Where each note was left ----

  /// For every note, the page that was open and how it was seen: [page, scale, x, y].
  static Map<String, List<double>>? _views;
  static Future<void>? _viewsLoading;
  static const _viewsKey = 'note_views_v1';
  bool _viewMoved = false;

  /// The view is to be put back where the note was left, once it is first laid out.
  bool _restoreViewPending = false;

  static Future<void> _loadViews() => _viewsLoading ??= () async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = jsonDecode(prefs.getString(_viewsKey) ?? '{}');
      _views = {
        if (stored is Map<String, dynamic>)
          for (final e in stored.entries)
            if (e.value case final List<dynamic> v
                when v.length == 4 && v.every((n) => n is num && n.isFinite))
              e.key: [for (final n in v) (n as num).toDouble()],
      };
    } catch (_) {
      _views = {};
    }
  }();

  @override
  void _rememberViewSoon() {
    // Written down with the next save, and when the note is closed: no timer of its own.
    if (_viewInitialized && !_restoreViewPending) _viewMoved = true;
  }

  /// Writes down where this note is being left.
  void _flushViewMemory() {
    final views = _views;
    if (views == null || !_viewInitialized || !_viewMoved) return;
    _viewMoved = false;
    views.remove(note.id);
    views[note.id] = [pageIndex.toDouble(), _scale, _translate.dx, _translate.dy];
    // The notes opened longest ago are forgotten first.
    while (views.length > 300) {
      views.remove(views.keys.first);
    }
    SharedPreferences.getInstance().then((p) => p.setString(_viewsKey, jsonEncode(views))).ignore();
  }

  /// Puts the view back where the note was left the last time, if it was.
  @override
  void _restoreView() {
    if (!_restoreViewPending) return;
    final views = _views;
    if (views == null) {
      // Not read yet: done as soon as it is, unless the user has moved meanwhile.
      final was = (_scale, _translate, pageIndex);
      _loadViews().then((_) {
        if (!_disposed && _restoreViewPending && was == (_scale, _translate, pageIndex)) _restoreView();
      });
      return;
    }
    _restoreViewPending = false;
    final saved = views[note.id];
    if (saved == null) return;
    final index = saved[0].round();
    if (index != pageIndex) {
      if (index < 0 || index >= pageCount) return;
      goToPage(index);
      fitView(viewportSize);
    }
    _setView(saved[1], Offset(saved[2], saved[3]));
  }

  /// Empties the clipboard, which belongs to the whole app: for tests, which otherwise hand it
  /// on to each other.
  @visibleForTesting
  static void clearClipboard() => _CanvasSelection._emptyClipboard();

  @override
  Offset? get _viewCentre =>
      viewportSize.isEmpty ? null : viewportToWorld(viewportSize.center(Offset.zero), viewportSize);

  /// The one tool for objects, whichever bar it was picked from: tap to select, drag to move.
  bool get cursorActive => _geoTool == GeoTool.edit;

  /// A tool of the functions bar is in hand: placing a graph, or the cursor picked from that bar.
  bool get functionToolsActive => _graphTool != null || (_graphBarOpen && cursorActive);

  /// A geometry or functions tool has the page instead of the pen, eraser or lasso.
  bool get overlayToolActive => _geoTool != null || _graphTool != null;

  /// The functions bar is on screen. Like the geometry bar it stays while the pen has the page.
  bool _graphBarOpen = false;
  bool get graphBarOpen => _graphBarOpen;

  /// One of the two bars that sit above the page is up.
  bool get overlayBarOpen => _geoBarOpen || _graphBarOpen;

  /// Puts the lasso in hand to turn what it circles into [kind] at once: one step instead of
  /// lasso, then the action of the selection. The bar it was picked from stays. With [graph],
  /// the function that is read is added to that graph.
  void beginInkCapture(InkCapture kind, {int? graph}) {
    commitEditingText();
    if (hasLassoSelection) clearLassoSelection();
    _selectedImageId = null;
    if (overlayToolActive) toolRevision++;
    _geoTool = null;
    _graphTool = null;
    if (_tool != ToolType.lasso && _tool != ToolType.select) _toolBeforeLasso = _tool;
    _selectToolIsLasso = false;
    _tool = ToolType.lasso;
    _inkCapture = kind;
    _inkCaptureGraph = graph;
    _notifyToolContext();
    _notifyBottomBarContext();
    notifyListeners();
  }

  /// Gives the page back to the tool that was in hand before [beginInkCapture].
  void endInkCapture() {
    if (_inkCapture == null) return;
    _dropInkCapture();
    if (hasLassoSelection) clearLassoSelection();
    _notifyToolContext();
    _notifyBottomBarContext();
    notifyListeners();
  }

  void _dropInkCapture() {
    if (_inkCapture == null) return;
    _inkCapture = null;
    _inkCaptureGraph = null;
    if (_tool == ToolType.lasso) _tool = _toolBeforeLasso;
  }

  /// What was circled has been dealt with. The lasso stays for the next piece of writing when
  /// nothing came of this one, or when tools are kept ([geoKeepTool]); a function meant for one
  /// graph is a single errand.
  void inkCaptureHandled({required bool converted}) {
    if (_inkCapture == null) return;
    if (converted && (!_geoKeepTool || _inkCaptureGraph != null)) {
      endInkCapture();
      return;
    }
    if (hasLassoSelection) clearLassoSelection();
    _selectToolIsLasso = false;
    _tool = ToolType.lasso;
    _notifyToolContext();
    _notifyBottomBarContext();
    notifyListeners();
  }

  void closeFunctions() {
    _dropInkCapture();
    if (!_graphBarOpen && _graphTool == null) {
      notifyListeners();
      return;
    }
    final cursor = _graphBarOpen && cursorActive;
    _graphBarOpen = false;
    if (_graphTool != null || cursor) toolRevision++;
    _graphTool = null;
    if (cursor) _geoTool = null;
    _notifyToolContext();
    notifyListeners();
  }

  /// [GraphTool.edit] is the cursor geometry has too ([GeoTool.edit]), under the functions bar.
  void setGraphTool(GraphTool? tool) {
    final cursor = tool == GraphTool.edit;
    if (cursor ? (cursorActive && _graphBarOpen) : (_graphTool == tool && (tool == null || _graphBarOpen) && !(_graphBarOpen && cursorActive))) {
      return;
    }
    if (tool != null) {
      _dropInkCapture();
      _graphBarOpen = true;
      _geoBarOpen = false;
      commitEditingText();
      if (hasLassoSelection) clearLassoSelection();
      _selectedImageId = null;
    }
    // Leaving the cursor of this bar, or taking it.
    if (cursor || _graphBarOpen) _geoTool = cursor ? GeoTool.edit : null;
    _graphTool = cursor ? null : tool;
    toolRevision++;
    _notifyToolContext();
    notifyListeners();
  }

  /// How far the selection has been turned by the gesture in progress, in degrees; null when
  /// nothing is being turned. Shown next to it.
  double? _turnReadout;
  double? get turnReadout => _turnReadout;
  void setTurnReadout(double? degrees) {
    if (_turnReadout == degrees) return;
    _turnReadout = degrees;
    notifyListeners();
  }

  /// [radians] pulled to the nearest eighth of a turn (0°, 45°, 90° …) when it is close to one.
  static double snapTurn(double radians) {
    const eighth = pi / 4, pull = 3.5 * pi / 180;
    final nearest = (radians / eighth).roundToDouble() * eighth;
    return (radians - nearest).abs() <= pull ? nearest : radians;
  }

  /// [radians] as the degrees shown for a turn: -180 to 180, to a tenth.
  static double turnDegrees(double radians) {
    var degrees = radians * 180 / pi % 360;
    if (degrees > 180) degrees -= 360;
    final tenth = (degrees * 10).roundToDouble() / 10;
    return tenth == 0 ? 0 : tenth;
  }

  /// An object is being dragged by the layer above the page; a second finger then scales and
  /// turns it instead of moving the page.
  bool objectDragActive = false;

  /// Two fingers have a graph's view or a selected object: the page stays where it is.
  bool twoFingerObjectGesture = false;

  /// The functions tool finished a graph.
  void graphObjectFinished() {
    if (!_geoKeepTool && _graphTool == GraphTool.create) setGraphTool(null);
  }

  /// Colour of the axes, numbers and frame of a new graph: quiet next to its curves.
  static const graphFrameStyle = GeoStyle(color: 0xFF5B6472);

  /// Puts a new graph with [box] on the page and returns its index.
  int addGraph(Rect box, {List<GraphFunction> functions = const []}) {
    final size = Size(
      max(GraphSpec.minSize.width, box.width),
      max(GraphSpec.minSize.height, box.height),
    );
    // Equal units on both axes, so a circle would look like one and slopes read true.
    const spec = GraphSpec();
    final half = (spec.xMax - spec.xMin) / 2 * size.height / size.width;
    setGeometry([
      ...page.geometry,
      Construction(
        GeoKind.graph,
        style: graphFrameStyle,
        position: box.topLeft,
        graph: spec.copyWith(size: size, yMin: -half, yMax: half, functions: functions),
      ),
    ]);
    return page.geometry.length - 1;
  }

  /// The style the next curve of a graph gets: the current geometry style first, then the
  /// toolbar colours nobody in the graph uses yet.
  GeoStyle nextFunctionStyle(Iterable<GraphFunction> existing) {
    final used = {for (final f in existing) f.style.color};
    if (!used.contains(_geoStyle.color)) return _geoStyle;
    for (final color in _palette) {
      if (!used.contains(color) && color != 0xFFFFFFFF) {
        return GeoStyle(color: color, pattern: _geoStyle.pattern);
      }
    }
    return _geoStyle;
  }

  /// What the toolbar's geometry button re-opens.
  GeoTool _lastGeoTool = GeoTool.segment;
  GeoTool get lastGeoTool => _lastGeoTool;

  /// Tools the user keeps in the geometry bar. Everything else lives in "More tools".
  static const _prefGeoPinned = 'geo_pinned_tools';
  Set<GeoTool> _geoPinned = {...GeoTool.basic};
  List<GeoTool> get geoPinned => [
    for (final t in GeoTool.values)
      if (_geoPinned.contains(t)) t,
  ];
  bool isGeoPinned(GeoTool tool) => _geoPinned.contains(tool);

  void toggleGeoPinned(GeoTool tool) {
    _geoPinned = {..._geoPinned};
    if (!_geoPinned.remove(tool)) _geoPinned.add(tool);
    _notifyToolContext();
    notifyListeners();
    SharedPreferences.getInstance()
        .then((p) => p.setStringList(_prefGeoPinned, [for (final t in geoPinned) t.name]))
        .catchError((Object _) => false);
  }

  Future<void> _loadGeoPinned() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getStringList(_prefGeoPinned);
      if (saved == null || _disposed) return;
      _geoPinned = {
        for (final t in GeoTool.values)
          if (saved.contains(t.name)) t,
      };
      _notifyToolContext();
      notifyListeners();
    } catch (_) {}
  }

  /// Bumped whenever the geometry tool changes so half-finished constructions are dropped.
  int toolRevision = 0;

  GeoStyle _geoStyle = const GeoStyle();
  GeoStyle get geoStyle => _geoStyle;
  int _geoSides = 3;
  int get geoSides => _geoSides;

  /// Off: a construction tool hands the page back to the pen once its object is finished, so
  /// writing can simply continue. On: it stays until another tool is picked.
  bool _geoKeepTool = false;
  bool get geoKeepTool => _geoKeepTool;

  /// The geometry bar (tools, quick settings, exit) is on screen. It stays while the pen has the
  /// page back between two objects, so the next tool is one tap away, until it is closed.
  bool _geoBarOpen = false;
  bool get geoBarOpen => _geoBarOpen;

  void closeGeometry() {
    _dropInkCapture();
    if (!_geoBarOpen && _geoTool == null) {
      notifyListeners();
      return;
    }
    _geoBarOpen = false;
    if (_geoTool != null) toolRevision++;
    _geoTool = null;
    _notifyToolContext();
    notifyListeners();
  }

  void setGeoTool(GeoTool? tool) {
    if (_geoTool == tool && (tool == null || _geoBarOpen)) return;
    if (tool != null) {
      _dropInkCapture();
      _geoBarOpen = true;
      _graphBarOpen = false;
      _graphTool = null;
      commitEditingText();
      if (hasLassoSelection) clearLassoSelection();
      _selectedImageId = null;
      _lastGeoTool = tool;
    }
    _geoTool = tool;
    toolRevision++;
    _notifyToolContext();
    notifyListeners();
    if (tool != null) _saveEditorPrefs('geo');
  }

  void setGeoStyle(GeoStyle style) {
    _geoStyle = style;
    _notifyToolContext();
    notifyListeners();
    _saveEditorPrefs('geo');
  }

  void setGeoSides(int sides) {
    _geoSides = sides.clamp(3, 12);
    _notifyToolContext();
    notifyListeners();
    _saveEditorPrefs('geo');
  }

  void setGeoKeepTool(bool keep) {
    _geoKeepTool = keep;
    _notifyToolContext();
    notifyListeners();
    _saveEditorPrefs('geo');
  }

  // The palette, shared by pens, text, fills and geometry. It starts as the default colours and
  // becomes the user's own: a colour can be changed or pinned by hand, and a custom colour that
  // keeps being used takes the place of the unpinned colour used least.
  static final List<int> _defaultPaletteColors = [
    for (final c in [kAccentColor, ...kDefaultPalette]) c.toARGB32(),
  ];
  List<int> _palette = {...kToolbarColors, ..._defaultPaletteColors}.toList();
  Set<int> _geoPinnedColors = {};
  Map<int, int> _geoColorUse = {};

  List<int> get palette => List.unmodifiable(_palette);
  bool isPaletteColorPinned(int color) =>
      _palette.take(kToolbarColors.length).contains(color) || _geoPinnedColors.contains(color);

  void togglePaletteColorPinned(int color) {
    if (_palette.indexOf(color) < kToolbarColors.length) return;
    if (!_geoPinnedColors.remove(color)) _geoPinnedColors.add(color);
    _paletteChanged();
  }

  /// Moves a swatch to a final palette index. The toolbar slots stay at the front.
  void movePaletteColor(int color, int to) {
    final from = _palette.indexOf(color);
    if (from < kToolbarColors.length || to < kToolbarColors.length ||
        to >= _palette.length || from == to) {
      return;
    }
    _palette.removeAt(from);
    _palette.insert(to, color);
    _paletteChanged();
  }

  /// Editing a toolbar slot to an existing colour exchanges the two swatches.
  /// Editing an ordinary swatch to an existing colour merges it as before.
  void replacePaletteColor(int previous, int next) {
    final slot = _palette.indexOf(previous);
    if (slot < 0 || previous == next) return;
    final other = _palette.indexOf(next);
    if (other >= 0 && slot >= kToolbarColors.length) {
      _palette.removeAt(slot);
    } else {
      _palette[slot] = next;
      if (other >= 0) {
        _palette[other] = previous;
        if (_geoPinnedColors.remove(next)) _geoPinnedColors.add(previous);
      }
    }
    if (slot >= kToolbarColors.length && _geoPinnedColors.remove(previous) &&
        !_palette.take(kToolbarColors.length).contains(next)) {
      _geoPinnedColors.add(next);
    }
    if (_geoStyle.color == previous) {
      _geoStyle = GeoStyle(color: next, pattern: _geoStyle.pattern);
      _saveEditorPrefs('geo');
    }
    if (_color.toARGB32() == previous) {
      _color = Color(next);
      _saveEditorPrefs('color');
    }
    _notifyBottomBarContext();
    _paletteChanged();
  }

  void _paletteChanged() {
    _notifyToolContext();
    notifyListeners();
    _saveEditorPrefs('palette');
  }

  /// Counts a colour as used for a new object and lets the palette follow the habit: a colour
  /// outside the palette moves in once it has been used more than the least-used unpinned one.
  void _notePaletteUse(int color) {
    _geoColorUse = {..._geoColorUse, color: (_geoColorUse[color] ?? 0) + 1};
    if (!_palette.contains(color)) {
      int? weakest;
      for (final c in _palette.skip(kToolbarColors.length)) {
        if (_geoPinnedColors.contains(c) || c == _geoStyle.color || c == _color.toARGB32()) {
          continue;
        }
        if (weakest == null || (_geoColorUse[c] ?? 0) < (_geoColorUse[weakest] ?? 0)) {
          weakest = c;
        }
      }
      if (weakest != null && _geoColorUse[color]! > (_geoColorUse[weakest] ?? 0) + 1) {
        _palette = [..._palette]..[_palette.indexOf(weakest)] = color;
        _geoColorUse = {..._geoColorUse}..remove(weakest);
      }
    }
    _saveEditorPrefs('palette');
  }

  /// A construction tool finished its object.
  void geometryObjectFinished() {
    if (!_geoKeepTool && _geoTool != null && _geoTool != GeoTool.edit) setGeoTool(null);
  }

  void setTool(ToolType tool) {
    final capturing = _inkCapture != null;
    // Picking a tool by hand ends the errand the lasso was on.
    _inkCapture = null;
    _inkCaptureGraph = null;
    if (_tool == tool && _geoTool == null && _graphTool == null) {
      if (capturing) notifyListeners();
      return;
    }
    if (overlayToolActive) toolRevision++;
    _geoTool = null;
    _graphTool = null;
    if (tool == ToolType.eraser) _toolBeforeEraser = _tool;
    // What the page goes back to once a lasso selection is let go.
    if (tool == ToolType.lasso && _tool != ToolType.lasso && _tool != ToolType.select) {
      _toolBeforeLasso = _tool;
    }
    _selectToolIsLasso = false;
    _tool = tool;
    _selectedImageId = null;
    _notifyToolContext();
    _notifyBottomBarContext();
    notifyListeners();
    _saveEditorPrefs('tool');
  }

  void setColor(Color color) {
    _color = color;
    _notifyBottomBarContext();
    notifyListeners();
    _saveEditorPrefs('color');
  }

  // ------------------------------------------------------------------
  // Preferences that outlive the notebook and the app
  // ------------------------------------------------------------------
  //
  // How the user left the tools is how they find them again, in any notebook: the pen in hand
  // with its colour and sizes, the eraser's kind, shape straightening, haptics and the geometry
  // defaults. One small JSON value keeps them together.

  static const _prefEditor = 'editor_prefs_v1';
  static const _rememberedTools = {
    ToolType.pen,
    ToolType.pencil,
    ToolType.highlighter,
    ToolType.calligraphy,
    ToolType.brush,
    ToolType.marker,
    ToolType.spray,
  };
  bool _editorPrefsLoaded = false;

  /// Settings changed before the saved ones arrived: what was just chosen wins over what was
  /// stored.
  final Set<String> _setBeforeLoad = {};

  void _saveEditorPrefs(String setting) {
    // Nothing is written before the saved values were read, or defaults would replace them.
    if (!_editorPrefsLoaded) _setBeforeLoad.add(setting);
    if (!_editorPrefsLoaded || _disposed || _editorPrefsQueued) return;
    // Several settings usually change together (a pen preset sets tool, colour and size):
    // one write at the end of the turn carries the final state.
    _editorPrefsQueued = true;
    scheduleMicrotask(_writeEditorPrefs);
  }

  bool _editorPrefsQueued = false;

  void _writeEditorPrefs() {
    _editorPrefsQueued = false;
    if (_disposed) return;
    final data = jsonEncode({
      'tool': _tool.name,
      'color': _color.toARGB32(),
      'sizes': {for (final e in _toolSizes.entries) e.key.name: e.value},
      'eraser': _eraserMode.name,
      'shapes': _shapeMode.name,
      'haptic': _hapticEnabled,
      'geoColor': _geoStyle.color,
      'geoPattern': _geoStyle.pattern.name,
      'geoSides': _geoSides,
      'geoKeep': _geoKeepTool,
      'geoTool': _lastGeoTool.name,
      'sharedPalette': _palette,
      'geoPinnedColors': _geoPinnedColors.toList(),
      'geoColorUse': {for (final e in _geoColorUse.entries) '${e.key}': e.value},
    });
    SharedPreferences.getInstance()
        .then((p) => p.setString(_prefEditor, data))
        .catchError((Object _) => false);
  }

  void _loadEditorPrefs(SharedPreferences prefs) {
    var migrated = false;
    try {
      final raw = prefs.getString(_prefEditor);
      final data = raw == null ? <String, dynamic>{} : jsonDecode(raw) as Map<String, dynamic>;
      T? named<T extends Enum>(List<T> values, Object? name) {
        for (final v in values) {
          if (v.name == name) return v;
        }
        return null;
      }

      bool open(String setting) => !_setBeforeLoad.contains(setting);
      final tool = named(ToolType.values, data['tool']);
      if (open('tool') && tool != null && _rememberedTools.contains(tool)) _tool = tool;
      if (data['color'] case final int color when open('color')) _color = Color(color);
      if (data['sizes'] case final Map<String, dynamic> sizes when open('sizes')) {
        for (final t in ToolType.values) {
          final range = kToolSizeRanges[t];
          if (sizes[t.name] case final num size when range != null) {
            _toolSizes[t] = size.toDouble().clamp(range.$1, range.$2);
          }
        }
      }
      if (open('eraser')) _eraserMode = named(EraserMode.values, data['eraser']) ?? _eraserMode;
      if (open('shapes')) _shapeMode = named(ShapeMode.values, data['shapes']) ?? _shapeMode;
      if (data['haptic'] case final bool haptic when open('haptic')) _hapticEnabled = haptic;
      if (open('geo')) {
        _geoStyle = GeoStyle(
          color: data['geoColor'] as int? ?? _geoStyle.color,
          pattern: named(GeoPattern.values, data['geoPattern']) ?? _geoStyle.pattern,
        );
        if (data['geoSides'] case final int sides) _geoSides = sides.clamp(3, 12);
        if (data['geoKeep'] case final bool keep) _geoKeepTool = keep;
        _lastGeoTool = named(GeoTool.values, data['geoTool']) ?? _lastGeoTool;
      }
      if (!open('palette')) return;
      if (data['sharedPalette'] case final List<dynamic> saved) {
        final colors = saved.whereType<int>().toSet();
        if (colors.length < kToolbarColors.length) colors.addAll(kToolbarColors);
        _palette = colors.toList();
      } else {
        migrated = raw != null || prefs.containsKey('pen_presets_v1');
        final old = data['palette'];
        _palette = {
          ..._legacyToolbarColors(prefs),
          if (old is List && old.isNotEmpty) ...old.whereType<int>() else ..._defaultPaletteColors,
        }.toList();
      }
      if (data['geoPinnedColors'] case final List<dynamic> pinned) {
        _geoPinnedColors = _palette.skip(kToolbarColors.length).where(pinned.contains).toSet();
      }
      if (data['geoColorUse'] case final Map<String, dynamic> use) {
        _geoColorUse = {
          for (final e in use.entries)
            if (int.tryParse(e.key) case final colour? when e.value is int) colour: e.value as int,
        };
      }
    } catch (e) {
      debugPrint('CanvasController._loadEditorPrefs: $e');
    } finally {
      _editorPrefsLoaded = true;
      if (migrated || _setBeforeLoad.isNotEmpty) {
        _saveEditorPrefs('palette');
      }
    }
  }

  /// Before the palette was shared, toolbar colours lived with the pen presets.
  static Iterable<int> _legacyToolbarColors(SharedPreferences prefs) {
    final raw = prefs.getString('pen_presets_v1');
    if (raw != null) {
      try {
        final penPrefs = jsonDecode(raw);
        if (penPrefs is! Map<String, dynamic>) return kToolbarColors;
        if (penPrefs['colors'] case final List<dynamic> colors
            when colors.length == kToolbarColors.length) {
          return {...colors.whereType<int>(), ...kToolbarColors}.take(kToolbarColors.length);
        }
        if (penPrefs['pens'] case final List<dynamic> pens when pens.length > 1) {
          return {
            for (final pen in pens)
              if (pen case {'color': final int color}) color,
            ...kToolbarColors,
          }.take(kToolbarColors.length);
        }
      } on FormatException {
        return kToolbarColors;
      }
    }
    return kToolbarColors;
  }

  void setToolSize(double size) {
    final range = kToolSizeRanges[_tool];
    if (range != null) {
      _toolSizes[_tool] = size.clamp(range.$1, range.$2);
    }
    _notifyBottomBarContext();
    notifyListeners();
    _saveEditorPrefs('sizes');
  }

  /// Finger-tipped / tipped. If the user changes ([byUser]), his choice is remembered and his
  /// automatic detection of his pencil stops touching his pencil.
  void setFingerDrawing(bool enabled, {bool byUser = true}) {
    _fingerDrawingEnabled = enabled;
    if (byUser) _fingerDrawingUserSet = true;
    _notifyBottomBarContext();
    notifyListeners();
    _saveInputPrefs();
  }

  static const _prefFingerDrawing = 'finger_drawing';
  static const _prefFingerDrawingUserSet = 'finger_drawing_user_set';
  bool _fingerDrawingUserSet = false;

  /// Information messages for IU (e. g. "Reported pencil").
  void Function(ControllerNotice notice)? onNotice;

  /// The canvas calls it as a pencil. The first time (if the user did not choose anything else)
  /// goes as * just a pencil *: his finger moves his page and his palm cannot scrape. It's his
  /// conduct and his GoodNotes/ Notability.
  void onStylusDetected() {
    if (_fingerDrawingUserSet || !_fingerDrawingEnabled) return;
    _fingerDrawingEnabled = false;
    _fingerDrawingUserSet = true; // solo una vez; luego manda el usuario
    _notifyBottomBarContext();
    notifyListeners();
    _saveInputPrefs();
    onNotice?.call(ControllerNotice.stylusDetected);
  }

  Future<void> _loadInputPrefs() async {
    unawaited(_loadGeoPinned());
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return;
      _fingerDrawingUserSet = prefs.getBool(_prefFingerDrawingUserSet) ?? false;
      _continuousScroll = prefs.getBool(_prefContinuousScroll) ?? true;
      _twoFingerUndo = prefs.getBool(_prefTwoFingerUndo) ?? false;
      _zoomLocked = prefs.getBool(_prefZoomLocked) ?? false;
      _strictPalmRejection = prefs.getBool(_prefStrictPalm) ?? false;
      _eraserAutoRevert = prefs.getBool(_prefEraserAutoRevert) ?? true;
      _loadStrokeSettings(prefs);
      _loadEditorPrefs(prefs);
      _notifyToolContext();
      _notifyBottomBarContext();
      final saved = prefs.getBool(_prefFingerDrawing);
      if (saved != null) _fingerDrawingEnabled = saved;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _saveInputPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefFingerDrawing, _fingerDrawingEnabled);
      await prefs.setBool(_prefFingerDrawingUserSet, _fingerDrawingUserSet);
    } catch (_) {}
  }

  ShapeMode get shapeMode => _shapeMode;

  /// Compatibility: true if figure's put up with some form of direction.
  bool get shapeDetectionEnabled => _shapeMode != ShapeMode.off;

  void setShapeMode(ShapeMode mode) {
    _shapeMode = mode;
    notifyListeners();
    _saveEditorPrefs('shapes');
  }

  /// Compatibilidad: true = [ShapeMode.always], false = [ShapeMode.off].
  void setShapeDetection(bool enabled) =>
      setShapeMode(enabled ? ShapeMode.always : ShapeMode.off);

  // Keep to straighten
  Timer? _holdTimer;
  Offset? _holdAnchor;
  String? _heldShapeType; // figura aplicada al mantener (trazo en curso)

  /// A while at the end of the figure to straighten out the figure.
  static const holdToShapeDelay = Duration(milliseconds: 900);

  /// Minimum length (px on screen) to be able to straighten: small writing with pause should not
  /// become figure.
  static const holdToShapeMinLength = 60.0;

  void _trackHold(Offset worldPoint) {
    if (_shapeMode != ShapeMode.hold || _heldShapeType != null) return;
    final anchor = _holdAnchor;
    // Reactual movement (> ~ 3 px on screen): Reboot account.
    if (anchor == null || (worldPoint - anchor).distance * _scale > 3) {
      _holdAnchor = worldPoint;
      _holdTimer?.cancel();
      _holdTimer = Timer(holdToShapeDelay, _onHold);
    }
  }

  void _onHold() {
    final active = _activeStroke;
    if (!_isDrawing || active == null || _heldShapeType != null) return;
    if (_activePoints.length < 10) return;
    if (pathLength(_activePoints) * _scale < holdToShapeMinLength) return;
    final shape = ShapeDetector.detect(_activePoints,
        lineOnly: active.tool == ToolType.highlighter);
    if (shape == null) return;
    _activePoints
      ..clear()
      ..addAll(shape.normalizedPoints);
    _heldShapeType = shape.type.name;
    if (_hapticEnabled) HapticFeedback.lightImpact();
    notifyListeners();
  }

  void _resetHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _holdAnchor = null;
    _heldShapeType = null;
  }

  // -- -- laser pointer -- --
  bool _laserMode = false;
  bool get laserMode => _laserMode;

  /// Laser Stele: points with its instant (ms). Fades by itself.
  final List<({Offset point, int t})> _laserTrail = [];
  List<({Offset point, int t})> get laserTrail => _laserTrail;
  Timer? _laserTicker;

  /// Laser stele duration.
  static const laserFade = Duration(milliseconds: 750);

  void toggleLaser() {
    _laserMode = !_laserMode;
    if (!_laserMode) _laserTrail.clear();
    notifyListeners();
  }

  void _addLaserPoint(Offset p) {
    _laserTrail.add((point: p, t: DateTime.now().millisecondsSinceEpoch));
    _laserTicker ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      final cutoff = DateTime.now().millisecondsSinceEpoch - laserFade.inMilliseconds;
      _laserTrail.removeWhere((e) => e.t < cutoff);
      if (_laserTrail.isEmpty && !_isDrawing) {
        _laserTicker?.cancel();
        _laserTicker = null;
      }
      if (!_disposed) notifyListeners();
    });
  }

  // -- -- Virtual rule -- --

  /// It shows / preserves the rule. When shown it is placed at the centre of the view, horizontal.
  void toggleRuler() {
    _rulerEnabled = !_rulerEnabled;
    if (_rulerEnabled) _placeRulerAtViewCenter();
    _notifyToolContext();
    notifyListeners();
  }

  /// Bartle button: turned off → rule → carrier → turned off.
  void cycleRuler() {
    if (!_rulerEnabled) {
      _rulerType = RulerType.straight;
      _rulerEnabled = true;
      _placeRulerAtViewCenter();
    } else if (_rulerType == RulerType.straight) {
      _rulerType = RulerType.protractor;
    } else {
      _rulerEnabled = false;
    }
    _notifyToolContext();
    notifyListeners();
  }

  /// Compatibility: changes the type (activates if turned off).
  void cycleRulerType() => cycleRuler();

  void _placeRulerAtViewCenter() {
    _rulerCenter = viewportToWorld(
      Offset(viewportSize.width / 2, viewportSize.height / 2),
      viewportSize,
    );
    _rulerAngle = 0;
  }

  /// The angle has 45 ° magnet at multiple.
  void setRulerTransform(Offset center, double angle) {
    _rulerCenter = center;
    _rulerAngle = RulerGeometry.snapAngle(angle);
    notifyListeners();
  }

  /// Log / arch to which the currently currently currently currently currently attached (to be
  /// highlighted) and null if there are no with rule.
  RulerSnap? get activeRulerSnap => _isDrawing ? _rulerSnap : null;

  /// True if [worldPoint] It goes down onto the visible rule (to drag them).
  bool hitsRuler(Offset worldPoint) =>
      _rulerEnabled && rulerGeometry.hitTest(worldPoint);

  // ---- Lupa ----

  void toggleMagnifier() {
    _magnifierEnabled = !_magnifierEnabled;
    _notifyToolContext();
    notifyListeners();
  }

  /// Updating the place of the magnifying glass (called at every frame of the stylus).
  void updateMagnifierPosition(Offset worldPoint) {
    _magnifierPosition = worldPoint;
    notifyListeners();
  }

  void setMagnifierZoom(double zoom) {
    _magnifierZoom = zoom.clamp(kMagnifierMinZoom, kMagnifierMaxZoom);
    notifyListeners();
  }

  // -- -- Pressure adjustments / Streamline -- --

  double get thinning => _thinning[_tool] ?? 0;
  double get smoothing => _smoothing[_tool] ?? 0.5;
  double get streamline => _streamline[_tool] ?? 0.5;
  double get pressureCurve => _pressureCurve[_tool] ?? 0;

  /// Apply the current tool's pressure curve to the raw pencil pressure: p ^ (2 ^ -curve). Soft =
  /// more ink with low pressure.
  double curvePressure(double p) {
    final c = pressureCurve;
    if (c == 0 || p <= 0) return p;
    return pow(p.clamp(0.0, 1.0), pow(2, -c)).toDouble();
  }

  void setPressureCurve(double value) {
    if (_tool == ToolType.eraser || _tool == ToolType.select) return;
    _pressureCurve[_tool] = value.clamp(-1, 1);
    notifyListeners();
    _saveStrokeSettings();
  }

  void setThinning(double value) {
    if (_tool == ToolType.eraser || _tool == ToolType.select) return;
    _thinning[_tool] = value.clamp(-1, 1);
    notifyListeners();
    _saveStrokeSettings();
  }

  void setSmoothing(double value) {
    if (_tool == ToolType.eraser || _tool == ToolType.select) return;
    _smoothing[_tool] = value.clamp(0, 1);
    notifyListeners();
    _saveStrokeSettings();
  }

  void setStreamline(double value) {
    if (_tool == ToolType.eraser || _tool == ToolType.select) return;
    _streamline[_tool] = value.clamp(0, 1);
    notifyListeners();
    _saveStrokeSettings();
  }

  /// Returns current tool pressure, smooth and stabilized to its default values.
  void resetStrokeSettings() {
    if (_tool == ToolType.eraser || _tool == ToolType.select) return;
    _thinning[_tool] = kDefaultThinning[_tool] ?? 0;
    _smoothing[_tool] = kDefaultSmoothing[_tool] ?? 0.5;
    _streamline[_tool] = kDefaultStreamline[_tool] ?? 0.5;
    _pressureCurve.remove(_tool);
    notifyListeners();
    _saveStrokeSettings();
  }

  static const _prefStrokeSettings = 'stroke_settings';

  Timer? _strokeSettingsTimer;

  /// The tool settings (JSON {tool: [thin, smooth, stream, curve]]) persist.
  void _saveStrokeSettings() {
    _strokeSettingsTimer?.cancel();
    _strokeSettingsTimer = Timer(const Duration(milliseconds: 300), _writeStrokeSettings);
  }

  void _writeStrokeSettings() {
    final data = {
      for (final t in _thinning.keys)
        t.name: [_thinning[t], _smoothing[t], _streamline[t], _pressureCurve[t] ?? 0],
    };
    SharedPreferences.getInstance()
        .then((p) => p.setString(_prefStrokeSettings, jsonEncode(data)))
        .catchError((_) => false);
  }

  void _loadStrokeSettings(SharedPreferences prefs) {
    final raw = prefs.getString(_prefStrokeSettings);
    if (raw == null) return;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    for (final t in ToolType.values) {
      final v = data[t.name];
      if (v is! List || v.length < 3) continue;
      _thinning[t] = (v[0] as num).toDouble().clamp(-1, 1);
      _smoothing[t] = (v[1] as num).toDouble().clamp(0, 1);
      _streamline[t] = (v[2] as num).toDouble().clamp(0, 1);
      if (v.length > 3) _pressureCurve[t] = (v[3] as num).toDouble().clamp(-1, 1);
    }
  }

  void togglePresentationMode() {
    _presentationMode = !_presentationMode;
    notifyListeners();
  }

  void setHapticEnabled(bool enabled) {
    _hapticEnabled = enabled;
    notifyListeners();
    _saveEditorPrefs('haptic');
  }

  // ------------------------------------------------------------------ Stretch capture (called from
  // the Listing of the canvas)
  // --------------------------------------------------------------------------------------------------

  /// A sign starts at world coordinates.
  ///
  /// [tool] It's usually an active tool but can be overwritten (e. g. `invertedStylus` automatic
  /// draft force).
  void beginStroke(
    Offset worldPoint,
    double pressure, {
    required ToolType tool,
  }) {
    if (tool == ToolType.select) return;
    if (tool != ToolType.text) commitEditingText();
    // To start writing on a visible neighbor's sheet makes it today.
    worldPoint = _adoptPageAt(worldPoint);
    if (tool == ToolType.lasso) {
      beginLasso(worldPoint);
      return;
    }
    if (tool == ToolType.bucket) {
      _bucketFill(worldPoint);
      return;
    }
    if (tool == ToolType.text) {
      final hit = textItemAt(worldPoint);
      if (hit != null) {
        beginEditingText(hit);
      } else {
        commitEditingText();
        addTextItem(worldPoint);
      }
      return;
    }
    // Laser: an ephemeral stele, never keeps or goes through with his disposal.
    if (_laserMode && tool != ToolType.eraser) {
      _isDrawing = true;
      _activeStroke = null;
      _activeEraserPath = [];
      _addLaserPoint(worldPoint);
      return;
    }
    // Fixed sheet: Do not start to write outside paper (an invisible sign, cut by the sheet, would
    // be saved).
    if (tool != ToolType.eraser && page.template.isFinite) {
      final sheet = Rect.fromCenter(
        center: Offset.zero,
        width: sheetSize.width,
        height: sheetSize.height,
      );
      if (!sheet.inflate(4).contains(worldPoint)) return;
    }
    // A long page: the same for its paper.
    if (tool != ToolType.eraser && page.template.strip?.inflate(4).contains(worldPoint) == false) {
      return;
    }
    // To block write if the activated layer is blocked.
    if (_isLayerLocked(_activeLayerIndex) && tool != ToolType.eraser) {
      _onLayerBlocked?.call();
      return;
    }
    _isDrawing = true;
    // Subtle ptics as we start writing.
    if (_hapticEnabled && tool != ToolType.eraser) {
      HapticFeedback.selectionClick();
    }
    _selectedImageId = null;

    // Regulation: The strap is only attached if EMPieza close to an edge (or to the arch of the
    // carrier) and if it isn't drawn freely.
    _rulerSnap = (_rulerEnabled && tool != ToolType.eraser)
        ? rulerGeometry.snapFor(worldPoint)
        : null;
    final constrainedPoint = _rulerSnap != null
        ? rulerGeometry.project(_rulerSnap!, worldPoint)
        : worldPoint;

    if (tool == ToolType.eraser) {
      _activeEraserPath = [worldPoint];
      _activeStroke = null;
      // Retiring live: instant for a single undo while releasing.
      _eraserBefore = List.of(page.strokes);
      _eraseLive([worldPoint]);
    } else {
      _activePoints = [
        StrokePoint.fromOffset(constrainedPoint, _pressure(pressure)),
      ];
      _activeStroke = Stroke(
        id: newId('st'),
        points: _activePoints,
        tool: tool,
        colorValue: _color.toARGB32(),
        size: _toolSizes[tool] ?? 3.5,
        layerIndex: _activeLayerIndex,
        // The settings are only saved if they differ from the default value: so the existing /
        // default strokes do not change form.
        thinning: _customOption(_thinning, kDefaultThinning, tool),
        smoothing: _customOption(_smoothing, kDefaultSmoothing, tool),
        streamline: _customOption(_streamline, kDefaultStreamline, tool),
        ts: recordingStartedAt == null ? null : DateTime.now().millisecondsSinceEpoch,
      );
      _activeEraserPath = [];
    }
    notifyListeners();
  }

  void addStrokePoint(Offset worldPoint, double pressure) {
    if (_lassoPath.isNotEmpty) {
      addLassoPoint(worldPoint);
      return;
    }
    if (!_isDrawing) return;
    if (_laserMode && _activeStroke == null && _activeEraserPath.isEmpty) {
      _addLaserPoint(worldPoint);
      return;
    }
    if (_activeStroke != null) {
      // Figure already straightened as you hold: freezes to release.
      if (_heldShapeType != null) return;
      // If the rule's activated, project the point onto its edge.
      final snap = _rulerSnap;
      final constrained =
          snap != null ? rulerGeometry.project(snap, worldPoint) : worldPoint;
      _activePoints.add(StrokePoint.fromOffset(constrained, _pressure(pressure)));
      if (snap == null) _trackHold(worldPoint);
    } else {
      final last = _activeEraserPath.last;
      _activeEraserPath = [worldPoint]; // Only the cursor remains after erasing.
      // Interpola to avoid leaving gaps if the pencil goes fast.
      final step = eraserRadius;
      final n = ((worldPoint - last).distance / step).ceil().clamp(1, 200);
      _eraseLive([
        for (var i = 1; i <= n; i++) Offset.lerp(last, worldPoint, i / n)!,
      ]);
    }
    // Updating the magnifying position if activated.
    if (_magnifierEnabled) {
      _magnifierPosition = worldPoint;
    }
    notifyListeners();
  }

  void endStroke() {
    if (_lassoPath.isNotEmpty) {
      endLasso();
      return;
    }
    if (!_isDrawing) return;
    _isDrawing = false;
    final heldShape = _heldShapeType;
    _resetHold();
    if (_laserMode && _activeStroke == null && _activeEraserPath.isEmpty) {
      notifyListeners(); // la estela se desvanece sola
      return;
    }
    final active = _activeStroke;
    _activeStroke = null;
    final activePoints = _activePoints;
    _activePoints = [];
    final eraserPath = _activeEraserPath;
    _activeEraserPath = [];

    if (active != null && active.tool == ToolType.tape) {
      final a = activePoints.first.offset, b = activePoints.last.offset;
      if ((b - a).distance < 8 / _scale) {
        toggleTapeAt(a); // un toque con la cinta la destapa / la tapa
      } else {
        // Retich with points each half thickness: the (partial) and the strap treat them as any
        // figure.
        final steps = max(1, ((b - a).distance / (active.size / 2)).ceil());
        final pts = [
          for (var i = 0; i <= steps; i++)
            StrokePoint(a.dx + (b.dx - a.dx) * i / steps, a.dy + (b.dy - a.dy) * i / steps, 0.5),
        ];
        final tape = active.copyWith(points: List<StrokePoint>.unmodifiable(pts));
        page.strokes.add(tape);
        _undoStack.push(CanvasAction(strokesAdded: [tape], strokesAddedAt: [page.strokes.length - 1]));
        _touch();
      }
      return;
    }
    if (active != null && activePoints.length >= 2) {
      // Filling points: from here the figure is immutable.
      Stroke finalStroke = active.copyWith(
        points: List<StrokePoint>.unmodifiable(activePoints),
      );
      // Figures: if you have been straight while keeping, you only have to label them and with
      // "always" mode you have been found at release.
      if (heldShape != null) {
        finalStroke = finalStroke.copyWith(shapeType: heldShape);
      } else if (_shapeMode == ShapeMode.always && active.tool != ToolType.eraser) {
        final shape = ShapeDetector.detect(finalStroke.points,
            lineOnly: active.tool == ToolType.highlighter);
        if (shape != null) {
          // copyWith preserves layer, adjustments and other attributes.
          finalStroke = finalStroke.copyWith(
            points: shape.normalizedPoints,
            shapeType: shape.type.name,
          );
        }
      }
      // What is written with counts towards the palette, like what is constructed with.
      if (active.tool != ToolType.eraser && active.tool != ToolType.tape) {
        _notePaletteUse(finalStroke.colorValue | 0xFF000000);
      }
      page.strokes.add(finalStroke);
      _undoStack.push(CanvasAction(
        strokesAdded: [finalStroke],
        strokesAddedAt: [page.strokes.length - 1],
      ));
    } else if (eraserPath.isNotEmpty) {
      _commitEraser();
    }
    _touch();
    // Barrier's purmer: after the strap goes back to the earlier tool.
    if (_eraserAutoRevert && eraserPath.isNotEmpty && _tool == ToolType.eraser) {
      setTool(_toolBeforeEraser);
    }
  }

  /// Fits or recover the top low tape [world]. Enter into the Undo: the record recognizes the
  /// strokes at once.
  bool toggleTapeAt(Offset world) {
    for (var i = page.strokes.length - 1; i >= 0; i--) {
      final s = page.strokes[i];
      if (s.tool != ToolType.tape || !_isLayerVisible(s.layerIndex)) continue;
      if (!s.paintBounds.contains(world) || !StrokeEngine.pathFor(s).contains(world)) continue;
      final toggled = StrokeEngine.isTapeOpen(s)
          ? s.copyWith(clearShapeType: true)
          : s.copyWith(shapeType: 'tapeOpen');
      page.strokes[i] = toggled;
      _undoStack.push(CanvasAction(strokesRemoved: [s], strokesAdded: [toggled]));
      _touch();
      return true;
    }
    return false;
  }

  /// Linkage the area of the link selection with the page [pageIndex] (replaces the overlapping
  /// links). null = remove the link.
  void linkSelectionTo(int? pageIndex) {
    if (!hasLassoSelection) return;
    // A straight line has high 0: the margin makes it touchable.
    final rect = selectionBoundsAll.inflate(6);
    page.links.removeWhere((l) => l.rect.overlaps(rect));
    if (pageIndex != null && pageIndex >= 0 && pageIndex < pageCount) {
      page.links.add(PageLink(rect, _note.pages[pageIndex].id));
    }
    clearLassoSelection();
    _touch();
  }

  // -- -- Study cards -- --

  /// Question chosen and awaiting your answer (second selection).
  ({String pageId, Rect rect})? _pendingFront;
  bool get hasPendingFlashcard => _pendingFront != null;

  /// First call: selection is the question (remains pending). Second: selection is the answer and
  /// the card is created. Returns true if you created the card.
  bool flashcardFromSelection() {
    if (!hasLassoSelection) return false;
    final rect = selectionBoundsAll.inflate(8);
    clearLassoSelection();
    final front = _pendingFront;
    if (front == null) {
      _pendingFront = (pageId: page.id, rect: rect);
      notifyListeners();
      return false;
    }
    _pendingFront = null;
    _note.flashcards.add(Flashcard(id: newId('card'), pageId: front.pageId, front: front.rect, back: rect));
    _touch();
    return true;
  }

  /// Save the outstanding question as a separate unanswered card (e.g. answer under a tape inside
  /// the same area).
  void finishFlashcardWithoutBack() {
    final front = _pendingFront;
    if (front == null) return;
    _pendingFront = null;
    _note.flashcards.add(Flashcard(id: newId('card'), pageId: front.pageId, front: front.rect));
    _touch();
  }

  void cancelPendingFlashcard() {
    _pendingFront = null;
    notifyListeners();
  }

  int dueFlashcards(DateTime now) => _note.flashcards.where((c) => c.isDue(now)).length;

  void reviewFlashcard(String id, ReviewGrade grade) {
    final i = _note.flashcards.indexWhere((c) => c.id == id);
    if (i < 0) return;
    _note.flashcards[i] = reviewCard(_note.flashcards[i], grade, DateTime.now());
    _touch();
  }

  void removeFlashcard(String id) {
    _note.flashcards.removeWhere((c) => c.id == id);
    _touch();
  }

  /// Follow the low link [world]. true if she's been pounding.
  bool followLinkAt(Offset world) {
    for (final l in page.links.reversed) {
      if (!l.rect.contains(world)) continue;
      final i = _note.pages.indexWhere((p) => p.id == l.toPageId);
      if (i < 0) return false;
      goToPage(i);
      return true;
    }
    return false;
  }

  /// The status of the strokes at the start of the gesture of the draft (null = not by deleting).
  List<Stroke>? _eraserBefore;
  List<Construction>? _eraserGeometryBefore;

  void _trimWithEraser(List<Offset> path) {
    if (_eraserMode == EraserMode.highlighterOnly || page.geometry.isEmpty) return;
    // Every position of the eraser cuts again, so dragging it inwards keeps shortening the line.
    var figures = resolveGeometry(page.geometry);
    for (final at in path) {
      int? hit;
      Construction? trimmed;
      var closest = eraserRadius;
      for (var i=0; i<figures.length; i++) {
        final f = figures[i];
        if (f == null || !f.line || f.distance(at) > closest) continue;
        final candidate = trimExtension(page.geometry[i], f, at, reach: eraserRadius);
        if (candidate == null) continue;
        closest = f.distance(at);
        hit = i;
        trimmed = candidate;
      }
      if (hit != null) {
        _eraserGeometryBefore ??= page.geometry;
        page.geometry = [...page.geometry]..[hit] = trimmed!;
        figures = resolveGeometry(page.geometry);
        _touchLive();
      }
    }
  }

  /// Ride live with [eraserPath] while keeping the order of the strokes (fragments have been put at
  /// the place of the original) and without touching blocked layers.
  void _eraseLive(List<Offset> eraserPath) {
    _trimWithEraser(eraserPath);
    final before = page.strokes;
    final after = <Stroke>[];
    var changed = false;
    final pathBounds = StrokeEraser.bounds(eraserPath); // una vez, no por trazo
    for (final s in before) {
      final skip = _isLayerLocked(s.layerIndex) ||
          (_eraserMode == EraserMode.highlighterOnly &&
              s.tool != ToolType.highlighter);
      if (skip) {
        after.add(s);
        continue;
      }
      var fragments = StrokeEraser.eraseStroke(s, eraserPath, eraserRadius,
          pathBounds: pathBounds);
      // A complete figure: if touched, completely disappears.
      if (fragments != null && _eraserMode == EraserMode.stroke) {
        fragments = const [];
      }
      if (fragments == null) {
        after.add(s);
      } else {
        after.addAll(fragments);
        changed = true;
      }
    }
    if (!changed) return;
    page.strokes
      ..clear()
      ..addAll(after);
    _touchLive();
  }

  /// Untiring: a single action to undo with all that was purified in the gesture.
  void _commitEraser() {
    final before = _eraserBefore;
    _eraserBefore = null;
    if (before == null) return;
    final originalGeometry = _eraserGeometryBefore;
    _eraserGeometryBefore = null;
    final action = CanvasAction.strokeDiff(before, page.strokes,
        geometryBefore: originalGeometry, geometryAfter: originalGeometry == null ? null : page.geometry);
    _undoStack.push(action);
  }

  EraserMode _eraserMode = EraserMode.partial;
  EraserMode get eraserMode => _eraserMode;

  void setEraserMode(EraserMode mode) {
    if (_eraserMode == mode) return;
    _eraserMode = mode;
    notifyListeners();
    _saveEditorPrefs('eraser');
  }

  /// Value of a figure setting only if the user changed it.
  double? _customOption(
    Map<ToolType, double> current,
    Map<ToolType, double> defaults,
    ToolType tool,
  ) {
    final v = current[tool];
    if (v == null || v == defaults[tool]) return null;
    return v;
  }

  void cancelStroke() {
    _resetHold();
    _isDrawing = false;
    _activeStroke = null;
    _activePoints = [];
    _activeEraserPath = [];
    final eraserBefore = _eraserBefore;
    if (eraserBefore != null) {
      if (_eraserGeometryBefore != null) page.geometry = _eraserGeometryBefore!;
      _eraserGeometryBefore = null;
      // Cancelled (e.g. palm): the purified gesture gets rid of.
      _eraserBefore = null;
      page.strokes
        ..clear()
        ..addAll(eraserBefore);
      _touchLive();
    }
    notifyListeners();
  }

  /// Input pressure: mouse / touch do not report actual pressure, so a constant mean pressure (0.5)
  /// is simulated and his steylus reports his.
  double _pressure(double p) => (p <= 0 || p > 1) ? 0.5 : p;

  // ------------------------------------------------------------------ Undo / Redo
  // ----------------------------------------------------------------------------------

  /// Preview from the press snapshot so a shared endpoint moves exactly once.
  void dragGeometry(List<Construction> before, int index, Offset delta) {
    final node = before[index];
    if (node.isPoint && node.kind != GeoKind.point && node.locks.isEmpty) return;
    final picked = node.locks.isEmpty ? {index} : geometryGroupMembers(before, node.locks);
    final next = transformConstructions(before, picked, (p) => p + delta, 1);
    if (!identical(next, before)) setGeometry(next, preview: true);
  }

  void setGeometry(List<Construction> next, {List<Construction>? before, bool preview = false}) {
    if (!preview) {
      // New objects say which colours are really in use.
      final known = (before ?? page.geometry).length;
      final colours = {for (var i = known; i < next.length; i++) next[i].style.color};
      colours.forEach(_notePaletteUse);
    }
    if (!preview) _undoStack.push(CanvasAction(geometryBefore: before ?? page.geometry, geometryAfter: next));
    // Objects went away: what was selected by its place in the list no longer is what it was.
    if (next.length < page.geometry.length && hasSelectedGeometry) clearLassoSelection();
    page.geometry = next;
    if (preview) {
      _touchLive();
    } else {
      _touch();
    }
  }

  void undo() {
    final action = _undoStack.undo();
    if (action == null) return;
    _applyAction(action, undo: true);
    _touch();
  }

  void redo() {
    final action = _undoStack.redo();
    if (action == null) return;
    _applyAction(action, undo: false);
    _touch();
  }

  void _applyAction(CanvasAction action, {required bool undo}) {
    final p = page;
    final geometry = undo ? action.geometryBefore : action.geometryAfter;
    if (geometry != null) {
      if (identical(p, page) && geometry.length < p.geometry.length && hasSelectedGeometry) {
        clearLassoSelection();
      }
      p.geometry = geometry;
    }
    applyOrderedSwap<Stroke>(
      p.strokes,
      remove: undo ? action.strokesAdded : action.strokesRemoved,
      add: undo ? action.strokesRemoved : action.strokesAdded,
      addAt: undo ? action.strokesRemovedAt : action.strokesAddedAt,
      idOf: (s) => s.id,
    );
    applyOrderedSwap<ImageItem>(
      p.images,
      remove: undo ? action.imagesAdded : action.imagesRemoved,
      add: undo ? action.imagesRemoved : action.imagesAdded,
      idOf: (i) => i.id,
    );
    applyOrderedSwap<TextItem>(
      p.textItems,
      remove: undo ? action.textItemsAdded : action.textItemsRemoved,
      add: undo ? action.textItemsRemoved : action.textItemsAdded,
      idOf: (t) => t.id,
    );
    // The selection would aim at instances that no longer exist.
    _selectedStrokes = [];
    _clearItemSelection();
    _selectedImageId = null;
  }

  void setTitle(String title) {
    if (title.trim().isEmpty || title == _note.title) return;
    _note.title = title.trim();
    _touch();
  }

  // ------------------------------------------------------------------
  // ----------------------------------------------------------------------------------

  void addPage() {
    final newPage = Page.blank(
      name: 'Página ${pageCount + 1}',
      template: page.template, // hereda la plantilla actual
    );
    _note.pages.add(newPage);
    _pageIndex = pageCount - 1;
    _resetPageState();
    _viewInitialized = false; // re-ajusta la vista en el siguiente layout
    _touch();
  }

  void goToPage(int index) {
    if (index < 0 || index >= pageCount || index == _pageIndex) return;
    _pageIndex = index;
    _resetPageState();
    _viewInitialized = false;
    notifyListeners();
  }

  /// Cleans status attached to the current page (select, undo, and play an active layer) as you
  /// change your page or note.
  void _resetPageState() {
    _selectedImageId = null;
    _selectedStrokes = [];
    _clearItemSelection();
    _lassoPath = [];
    _editingTextId = null;
    _editingTextBefore = null;
    _activeLayerIndex = 0;
  }

  /// Warning with an action to undo (IU shows as snackbar).
  void Function(ControllerNotice notice, VoidCallback undo)? onUndoableNotice;

  bool get canGoNext => _pageIndex < pageCount - 1;
  bool get canGoPrevious => _pageIndex > 0;

  void nextPage() {
    if (canGoNext) goToPage(_pageIndex + 1);
  }

  void previousPage() {
    if (canGoPrevious) goToPage(_pageIndex - 1);
  }

  /// Fold / Unmark the current page. Title of a page (shown in the pdg index).
  void renamePage(int index, String name) {
    final n = name.trim();
    if (n.isEmpty || index < 0 || index >= pageCount) return;
    _note.pages[index].name = n;
    _touch();
  }

  void toggleBookmark() {
    page.bookmarked = !page.bookmarked;
    _touch();
  }

  void deleteCurrentPage() {
    if (pageCount <= 1) return;
    final index = _pageIndex;
    final removed = _note.pages.removeAt(index);
    _pageIndex = min(_pageIndex, pageCount - 1);
    _resetPageState();
    _viewInitialized = false;
    _touch();
    onUndoableNotice?.call(ControllerNotice.pageDeleted, () => _restorePage(removed, index));
  }

  void _restorePage(Page removed, int index) {
    if (_note.pages.contains(removed)) return;
    _note.pages.insert(index.clamp(0, _note.pages.length), removed);
    _pageIndex = index.clamp(0, _note.pages.length - 1);
    _resetPageState();
    _viewInitialized = false;
    _touch();
  }

  /// Delete all contents of the page. Can be undone (Ctrl + Z / two fingers) as anything else.
  void clearPage() {
    final action = CanvasAction(
      geometryBefore: page.geometry,
      geometryAfter: const [],
      strokesRemoved: List.of(page.strokes),
      strokesRemovedAt: [for (var i = 0; i < page.strokes.length; i++) i],
      imagesRemoved: List.of(page.images),
      textItemsRemoved: List.of(page.textItems),
    );
    _clearItemSelection();
    page.geometry = [];
    page.strokes.clear();
    page.images.clear();
    page.textItems.clear();
    _undoStack.push(action);
    _selectedImageId = null;
    _selectedStrokes = [];
    _editingTextId = null;
    _touch();
  }

  /// Double up and insert the current page right after.
  void duplicatePage() {
    final src = page;
    // Stages, images and texts are immutable: copies of lists are enough. The layers are
    // mutifiable, so they clone.
    final dup = Page(
      id: newId('pg'),
      name: '${src.name} (copia)',
      strokes: List<Stroke>.of(src.strokes),
      images: List<ImageItem>.of(src.images),
      textItems: List<TextItem>.of(src.textItems),
      geometry: List.of(src.geometry),
      layers: [for (final l in src.layers) l.copyWith()],
      template: src.template,
    );
    _note.pages.insert(_pageIndex + 1, dup);
    _pageIndex++;
    _resetPageState();
    _viewInitialized = false;
    _touch();
  }

  /// Inserts pages from an imported PDF (a note page per page of the PDF as a FIX sheet with the
  /// background PDF). They are scaled A4-wide into world units so that the writing will have the
  /// same size as at the rest of the notebook. If the current page is empty, it will be re-used.
  void insertPdfPages(List<({String path, int width, int height})> pdfPages) {
    if (pdfPages.isEmpty) return;
    final pagesToAdd = [
      for (var i = 0; i < pdfPages.length; i++)
        Page.background(
          name: 'PDF ${i + 1}',
          path: pdfPages[i].path,
          width: pdfPages[i].width,
          height: pdfPages[i].height,
        ),
    ];
    final current = page;
    final currentEmpty = current.geometry.isEmpty && current.strokes.isEmpty &&
        current.images.isEmpty &&
        current.textItems.isEmpty;
    if (currentEmpty) {
      current.template = pagesToAdd.first.template;
      current.name = pagesToAdd.first.name;
      _note.pages.insertAll(_pageIndex + 1, pagesToAdd.skip(1));
    } else {
      _note.pages.insertAll(_pageIndex + 1, pagesToAdd);
      _pageIndex++;
    }
    _resetPageState();
    _viewInitialized = false;
    _touch();
  }

  /// Reorder the pages by moving the page at [oldIndex] a [newIndex].
  void reorderPage(int oldIndex, int newIndex) {
    if (oldIndex == newIndex) return;
    if (oldIndex < 0 || oldIndex >= pageCount) return;
    if (newIndex < 0 || newIndex >= pageCount) return;
    final page = _note.pages.removeAt(oldIndex);
    _note.pages.insert(newIndex, page);
    // Updating the index of the activity page to continue to aim at it.
    if (_pageIndex == oldIndex) {
      _pageIndex = newIndex;
    } else if (oldIndex < _pageIndex && newIndex >= _pageIndex) {
      _pageIndex--;
    } else if (oldIndex > _pageIndex && newIndex <= _pageIndex) {
      _pageIndex++;
    }
    _touch();
  }

  // ------------------------------------------------------------------
  // Plantillas
  // ------------------------------------------------------------------

  void setTemplate(PageTemplate template) {
    // A page that grows starts long enough for what is already on it.
    if (template.strip case final strip?) {
      final wide = template.extent == PageExtent.wide;
      final sheet = wide ? PageTemplate.sheetWidth : PageTemplate.sheetHeight;
      final start = wide ? strip.left : strip.top;
      final sheets = ((_farthestContent(start, wide) - start) / sheet + 0.5).ceil().clamp(1, 400);
      if (sheets * sheet > template.scrollLength) {
        template = template.copyWith(scrollLength: sheets * sheet);
      }
    }
    page.template = template;
    _touch();
  }

  // ------------------------------------------------------------------ Images
  // --------------------------------------------------------------------------------------------------

  void addImage(ImageItem item) {
    if (_isLayerLocked(item.layerIndex)) return;
    page.images.add(item);
    _selectedImageId = item.id;
    _undoStack.push(CanvasAction(imagesAdded: [item]));
    _touch();
  }

  void updateImage(ImageItem oldItem, ImageItem newItem) {
    if (_isLayerLocked(oldItem.layerIndex)) return;
    final index = page.images.indexWhere((i) => i.id == oldItem.id);
    if (index < 0) return;
    page.images[index] = newItem;
    _undoStack.push(
      CanvasAction(imagesRemoved: [oldItem], imagesAdded: [newItem]),
    );
    _touch();
  }

  /// Upgrade the position / size of a live image (while trawling) without pushing actions to undo
  /// for each frame.
  void updateImageLive(ImageItem updated) {
    if (_isLayerLocked(updated.layerIndex)) return;
    final index = page.images.indexWhere((i) => i.id == updated.id);
    if (index < 0) return;
    page.images[index] = updated;
    _touchLive();
  }

  /// Confirm an image change at finger release: Replace item and record a single undo action
  /// ([before] → [after]).
  void commitImageChange(ImageItem before, ImageItem after) {
    if (_isLayerLocked(before.layerIndex)) return;
    final index = page.images.indexWhere((i) => i.id == after.id);
    if (index >= 0) page.images[index] = after;
    _undoStack.push(
      CanvasAction(imagesRemoved: [before], imagesAdded: [after]),
    );
    _touch();
  }

  void removeImage(ImageItem item) {
    if (_isLayerLocked(item.layerIndex)) return;
    page.images.removeWhere((i) => i.id == item.id);
    if (_selectedImageId == item.id) _selectedImageId = null;
    _undoStack.push(CanvasAction(imagesRemoved: [item]));
    _touch();
  }

  void selectImage(String? id) {
    if (_selectedImageId == id) return;
    _selectedImageId = id;
    _croppingImageId = null;
    notifyListeners();
  }

  /// The picture picked on its own (a finger tap, or the select tool), with its current values.
  ImageItem? get selectedImage {
    final id = _selectedImageId;
    if (id == null) return null;
    for (final i in page.images) {
      if (i.id == id) return i;
    }
    return null;
  }

  /// The topmost picture under [world] that can be picked: its layer is shown and not locked.
  /// A picture locked from its own menu still counts, so that the menu can unlock it.
  ImageItem? imageAt(Offset world) {
    for (final item in page.images.reversed) {
      if (!_isLayerVisible(item.layerIndex) || _isLayerLocked(item.layerIndex)) continue;
      if (item.contains(world)) return item;
    }
    return null;
  }

  /// Pins [item] to the page or frees it (one undo step).
  void setImageLocked(ImageItem item, bool locked) {
    if (item.locked != locked) updateImage(item, item.copyWith(locked: locked));
  }

  /// A copy of [item] a little down and to the right, picked in its place.
  void duplicateImage(ImageItem item) {
    addImage(item.copyWith(id: newId('img'), x: item.x + 24, y: item.y + 24, locked: false));
  }

  /// The picture whose crop is being adjusted, if any (see `ImageCropOverlay`).
  String? get croppingImageId =>
      _croppingImageId != null && _croppingImageId == _selectedImageId ? _croppingImageId : null;
  String? _croppingImageId;

  void beginImageCrop(ImageItem item) {
    if (item.locked || _isLayerLocked(item.layerIndex)) return;
    _selectedImageId = item.id;
    _croppingImageId = item.id;
    notifyListeners();
  }

  /// Leaves crop mode. With [crop] (fractions of the whole source picture) the picture keeps its
  /// scale on the page and shows only that part; the part stays where it was drawn.
  void endImageCrop([Rect? crop]) {
    final item = selectedImage;
    final cropping = croppingImageId != null;
    _croppingImageId = null;
    if (!cropping || item == null || crop == null) {
      notifyListeners();
      return;
    }
    final old = item.crop ?? ImageItem.fullCrop;
    final next = Rect.fromLTRB(
      crop.left.clamp(0.0, 1.0),
      crop.top.clamp(0.0, 1.0),
      crop.right.clamp(0.0, 1.0),
      crop.bottom.clamp(0.0, 1.0),
    );
    if (next.width < 0.01 || next.height < 0.01 || next == old) {
      notifyListeners();
      return;
    }
    // The whole source picture at the scale it is drawn now.
    final fullW = item.width / old.width, fullH = item.height / old.height;
    final centre = item.toWorld(Offset(
      -item.width / 2 + (next.center.dx - old.left) * fullW,
      -item.height / 2 + (next.center.dy - old.top) * fullH,
    ));
    updateImage(
      item,
      item.copyWith(
        x: centre.dx,
        y: centre.dy,
        width: fullW * next.width,
        height: fullH * next.height,
        crop: next == ImageItem.fullCrop ? null : next,
        clearCrop: next == ImageItem.fullCrop,
      ),
    );
  }

  // ------------------------------------------------------------------ TextItems (text boxes)
  // ----------------------------------------------------------------------------------

  String? _editingTextId;

  /// The status of the box at first (null = new box) and with it we push an action to undo at end,
  /// and we do not have one per key.
  TextItem? _editingTextBefore;

  String? get editingTextId => _editingTextId;

  /// Visible and low editable text box [worldPoint] (above).
  TextItem? textItemAt(Offset worldPoint) {
    for (final t in page.textItems.reversed) {
      if (_isLayerVisible(t.layerIndex) &&
          !_isLayerLocked(t.layerIndex) &&
          t.contains(worldPoint)) {
        return t;
      }
    }
    return null;
  }

  /// He creates an empty box and puts it into editing. He doesn't come into undo till
  /// [commitEditingText] confirm that it has contents.
  void addTextItem(Offset worldPoint) {
    final item = TextItem(
      id: newId('txt'),
      x: worldPoint.dx,
      y: worldPoint.dy,
      width: kDefaultTextWidth,
      text: '',
      colorValue: _color.toARGB32(),
      layerIndex: _activeLayerIndex,
    );
    page.textItems.add(item);
    _editingTextId = item.id;
    _editingTextBefore = null;
    _touch();
  }

  /// Put an existing box in editing.
  void beginEditingText(TextItem item) {
    if (_isLayerLocked(item.layerIndex)) return;
    commitEditingText();
    _editingTextId = item.id;
    _editingTextBefore = item;
    notifyListeners();
  }

  void updateTextItem(TextItem item) {
    final index = page.textItems.indexWhere((t) => t.id == item.id);
    if (index >= 0) {
      page.textItems[index] = item;
      // Reprint and the saved with the regular debounce (and not with a key).
      _touch();
    }
  }

  /// Finish the issue currently under way: an empty box is discarded and the rest push a single
  /// action to undo (add or replace). Unpowerful.
  void commitEditingText() {
    final id = _editingTextId;
    if (id == null) return;
    final before = _editingTextBefore;
    _editingTextId = null;
    _editingTextBefore = null;
    final index = page.textItems.indexWhere((t) => t.id == id);
    if (index < 0) return;
    final current = page.textItems[index];
    if (current.text.trim().isEmpty) {
      page.textItems.removeAt(index);
      if (before != null) _undoStack.push(CanvasAction(textItemsRemoved: [before]));
    } else if (before == null) {
      _undoStack.push(CanvasAction(textItemsAdded: [current]));
    } else if (jsonEncode(before.toJson()) != jsonEncode(current.toJson())) {
      _undoStack.push(CanvasAction(
        textItemsRemoved: [before],
        textItemsAdded: [current],
      ));
    }
    _touch();
  }

  /// Eliminates the box (or the box).
  void removeTextItem(TextItem item) {
    if (_isLayerLocked(item.layerIndex)) return;
    final before = _editingTextId == item.id ? _editingTextBefore : item;
    final wasEditing = _editingTextId == item.id;
    page.textItems.removeWhere((t) => t.id == item.id);
    if (wasEditing) {
      _editingTextId = null;
      _editingTextBefore = null;
    }
    if (before != null) _undoStack.push(CanvasAction(textItemsRemoved: [before]));
    _touch();
  }

  // ------------------------------------------------------------------ Bucket fill (area filled)
  // --------------------------------------------------------------------------------------------------

  /// Filling the area closest to the point with the current color.
  /// Fills the smallest closed part of a construction around [at]: a circle, a regular polygon,
  /// or the area enclosed by segments (which becomes a region tied to its corner points, so it
  /// keeps its shape when they move). Filling again with the same colour removes the fill.
  bool _fillGeometry(Offset at) {
    final nodes = page.geometry;
    if (nodes.isEmpty) return false;
    final figures = resolveGeometry(nodes);
    // Translucent, so writing and names inside the figure stay readable.
    final color = _color.withValues(alpha: 0.35).toARGB32();
    int? best;
    var bestArea = double.infinity;
    for (var i = 0; i < figures.length; i++) {
      final f = figures[i];
      if (f == null || !f.closed || !f.contains(at, sides: nodes[i].sides)) continue;
      final area = switch (f.kind) {
        GeoKind.circle => pi * f.v.distanceSquared,
        GeoKind.region || GeoKind.ellipse => polygonArea(f.outline),
        _ => polygonArea(f.polygonVertices(nodes[i].sides).toList()),
      };
      // A region already there wins over finding the same loop of segments again.
      if (area < bestArea - 1e-6 || (f.kind == GeoKind.region && area < bestArea + 1e-6)) {
        bestArea = area;
        best = i;
      }
    }
    final ring = enclosingRing(nodes, figures, at);
    final next = [...nodes];
    if (ring != null &&
        polygonArea([for (final i in ring) figures[i]!.p]) < bestArea - 1e-6) {
      next.add(Construction(GeoKind.region, ring: ring, fill: color));
    } else if (best != null) {
      final node = nodes[best];
      if (node.fill != color) {
        next[best] = node.edit(fill: color);
      } else if (node.kind == GeoKind.region) {
        next.removeAt(best); // nothing depends on a region
      } else {
        next[best] = node.edit(fill: 0);
      }
    } else {
      return false;
    }
    setGeometry(next);
    return true;
  }

  void _bucketFill(Offset worldPoint) {
    if (_isLayerLocked(_activeLayerIndex)) {
      _onLayerBlocked?.call();
      return;
    }
    // A construction around the point comes first: its fill belongs to it and follows it.
    if (_fillGeometry(worldPoint)) return;

    // step 1: to look for an individual step with an interface close to the point
    Stroke? enclosingStroke;
    var bestDistance = double.infinity;

    for (final stroke in page.strokes) {
      if (!_isLayerVisible(stroke.layerIndex)) continue;
      if (!stroke.paintBounds.contains(worldPoint)) continue;
      final outline = StrokeEngine.outlineFor(stroke);
      if (outline.length < 3) continue;
      if (pointInPolygon(worldPoint, outline)) {
        final center = polygonCenter(outline);
        final dist = (worldPoint - center).distance;
        if (dist < bestDistance) {
          bestDistance = dist;
          enclosingStroke = stroke;
        }
      }
    }

    if (enclosingStroke != null) {
      // Fill up the figure found directly.
      final fillStroke = enclosingStroke.copyWith(
        id: newId('st'),
        fillColorValue: _color.toARGB32(),
        layerIndex: _activeLayerIndex,
      );
      page.strokes.add(fillStroke);
      _undoStack.push(CanvasAction(strokesAdded: [fillStroke]));
      _touch();
      return;
    }

    // --- Step 2: look with grouped strokes (closed shape by
    //     The following elements are attached to the intermittent and have been attached to the
    //     intermittent and intermittent with the intermittent and intermittent system.
    final visibleStrokes =
        page.strokes.where((s) => _isLayerVisible(s.layerIndex)).toList();
    if (visibleStrokes.isEmpty) return;

    // Gather close strokes into connected components.
    final components = groupStrokesIntoComponents(visibleStrokes, 80.0);

    for (final component in components) {
      // Calculate the delimiter polygon of all the strokes of the component.
      final allPoints = <Offset>[];
      for (final s in component) {
        for (final p in s.points) {
          allPoints.add(p.offset);
        }
      }
      if (allPoints.length < 3) continue;

      // Convex hull as an approximate polygon.
      final hull = convexHull(allPoints);
      if (hull.length < 3) continue;

      if (pointInPolygon(worldPoint, hull)) {
        // The point is within the component: create a film that cover the area using the convex
        // polygon as a reference.
        final fillStroke = component.first.copyWith(
          id: newId('st'),
          fillColorValue: _color.toARGB32(),
          layerIndex: _activeLayerIndex,
        );
        page.strokes.add(fillStroke);
        _undoStack.push(CanvasAction(strokesAdded: [fillStroke]));
        _touch();
        return;
      }
    }
  }

  // ------------------------------------------------------------------
  // Persistencia
  // ------------------------------------------------------------------

  /// Mark document as modified and save program (debiked) to avoid losing traces with unexpected
  /// closures.
  @override
  void _touch() {
    _note.updatedAt = DateTime.now();
    _dirty = true;
    _contentVersion++;
    notifyListeners();
    _scheduleSave();
  }

  /// Returns the confirmed without saving an annex (live drag). The change persistently with the
  /// `_touch()` from his commit at his release.
  @override
  void _touchLive() {
    _contentVersion++;
    notifyListeners();
  }

  // ---- Audio sincronizado ----

  /// Start of the currently occurring recording (put by the IU). While it's null, each new figure
  /// keeps its instant (`Stroke.ts`).
  int? recordingStartedAt;

  /// Reproduction: The prints recorded after this instant are painted tenues (the writing) and with
  /// the audio). null = normal.
  int? get replayUntil => _replayUntil;
  int? _replayUntil;

  void setReplayUntil(int? ms) {
    if (ms == _replayUntil) return;
    _replayUntil = ms;
    _touchLive();
  }

  /// Touch his finger short onto his canvas (his audio bar uses him to leap at the moment of a
  /// pounding). Reels true if he consumed his finger.
  bool Function(Offset world)? onCanvasTap;

  /// Low-end [world] (constant tolerance on screen).
  Stroke? strokeAt(Offset world) =>
      StrokeEngine.findStrokeAt(world, page.strokes, maxDistance: 12 / _scale);

  void addRecording(AudioRecording rec) {
    _note.recordings.add(rec);
    _touch();
  }

  void removeRecording(String id) {
    _note.recordings.removeWhere((r) => r.id == id);
    _touch();
  }

  /// Input-containing registration [ts] from a figure (to leap onto).
  ({AudioRecording rec, Duration at})? recordingAtStroke(Stroke s) {
    final ts = s.ts;
    if (ts == null) return null;
    for (final r in _note.recordings) {
      if (ts >= r.startedAt && ts <= r.startedAt + r.durationMs) {
        return (rec: r, at: Duration(milliseconds: ts - r.startedAt));
      }
    }
    return null;
  }

  /// There's an unsaved change.
  bool _dirty = false;
  bool _disposed = false;

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(kSaveDebounce, saveNow);
  }

  /// Replace the complete note (after restoring an earlier version).
  void replaceNote(Note note, {String? notebookId}) {
    _note = note;
    if (notebookId != null) _notebookId = notebookId;
    _pageIndex = 0;
    _undoStacks.clear(); // otra nota: lo anterior ya no aplica
    _resetPageState();
    _viewInitialized = false;
    _restoreViewPending = true;
    _touch();
  }

  /// Switch to another note already saved (tab) without marking it as modified.
  void openNote(Note note) {
    _note = note;
    _pageIndex = 0;
    _pendingFront = null;
    _replayUntil = null;
    onCanvasTap = null;
    _resetPageState();
    _viewInitialized = false;
    _restoreViewPending = true;
    _contentVersion++;
    notifyListeners();
  }

  /// Compatibility: accept a document and convert it to Internal Note.
  void replaceDocument(Document doc) {
    replaceNote(
      Note(
        id: doc.id,
        title: doc.title,
        createdAt: doc.createdAt,
        updatedAt: doc.updatedAt,
        pages: doc.pages,
      ),
    );
  }

  /// Save at once if there are challenges. Security call several times: if there are no challenges
  /// write nothing.
  Future<void> saveNow() async {
    _flushViewMemory();
    _saveTimer?.cancel();
    if (!_dirty || _notebookId.isEmpty) return;
    _dirty = false;
    try {
      await _storage.saveNote(_notebookId, _note);
      _saveFailing = false;
    } catch (e, st) {
      _dirty = true; // Retry on the next save.
      debugPrint('CanvasController.saveNow: $e');
      // Once notice for a run of faults (but not for every retard).
      if (!_saveFailing) {
        _saveFailing = true;
        unawaited(ErrorLog.record(e, st, context: 'guardar nota'));
        if (!_disposed) onSaveError?.call(e);
      }
    }
  }

  /// A broken range of missing guardines (already referred to IU).
  bool _saveFailing = false;

  /// The IU shows the notice when local saving fails (full disc).
  void Function(Object error)? onSaveError;

  /// Cancel the autosaved pending and save what's missing. The IU should wait for this Future
  /// before closing the editor.
  Future<void> flush() => saveNow();

  @override
  void dispose() {
    _disposed = true;
    _flushViewMemory();
    _saveTimer?.cancel();
    _holdTimer?.cancel();
    _laserTicker?.cancel();
    if (_strokeSettingsTimer?.isActive ?? false) {
      _strokeSettingsTimer!.cancel();
      _writeStrokeSettings(); // Save the last setting before exit.
    }
    // Security network: if the IU did not call flsh (), save the outstanding.
    if (_dirty) unawaited(saveNow());
    _toolContextNotifier.dispose();
    _bottomBarContextNotifier.dispose();
    super.dispose();
  }
}
