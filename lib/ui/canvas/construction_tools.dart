// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/gestures.dart'
    show DragStartBehavior, PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants.dart';
import '../../l10n/l10n.dart';
import '../../logic/canvas_controller.dart';
import '../../logic/geometry_transform.dart';
import '../../logic/palm_rejection.dart';
import '../../logic/ruler.dart';
import '../../models/construction.dart';
import '../../models/function_graph.dart';
import '../../models/stroke.dart';
import '../editor/anchored_popover.dart';
import '../editor/function_graph_dialogs.dart';
import '../editor/geometry_popover.dart';
import '../theme/dark_page.dart';
import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';
import '../widgets/floating_bar.dart';
import 'geometry_visuals.dart';
import 'world_painter.dart' show paintConstructionPath;

/// Everything geometric that happens on top of the page.
///
/// * With a construction tool ([CanvasController.geoTool]) it owns the whole page: taps place
///   points and build objects, and a small bar at the bottom says what the next tap does.
/// * With [GeoTool.edit] a drag moves an object and a tap opens its menu
///   (rename, style, delete).
/// * While writing the same gestures work on points, lines, circles and locked figures.
/// * With a functions tool ([CanvasController.graphTool]) the same gestures make, move and resize
///   function graphs, under a bar of the same shape.
class ConstructionTools extends StatefulWidget {
  final CanvasController controller;

  /// The canvas's palm rejection, shared so a resting hand is ignored here exactly as it is there.
  final PalmRejection? palm;

  /// Every finger on the page, including those the canvas below received.
  final ValueListenable<Set<int>>? fingersDown;
  const ConstructionTools({
    super.key,
    required this.controller,
    this.palm,
    this.fingersDown,
  });
  @override
  State<ConstructionTools> createState() => _ConstructionToolsState();
}

class _ConstructionToolsState extends State<ConstructionTools> {
  static const _inkTools = {
    ToolType.pen,
    ToolType.pencil,
    ToolType.highlighter,
    ToolType.calligraphy,
    ToolType.brush,
    ToolType.marker,
    ToolType.spray,
  };

  /// Screen distance within which a touch counts as "on" an object.
  static const _reach = 16.0;

  /// A press that travels less than this is a tap, even if the pen wobbled.
  static const _tapSlop = 6.0;

  Construction? anchor;
  int? get first {
    final selected = anchor;
    if (selected == null) return null;
    final index = nodes.indexOf(selected);
    return index < 0 ? null : index;
  }

  /// Objects already chosen for an advanced tool, in the order its steps ask for them.
  final picks = <Construction>[];

  int? dragging;
  bool dragMoved = false;
  bool fingerPan = false;
  Offset? pressLocal, pressGlobal;
  Offset? rulerGrab;
  List<Construction>? before;
  AppLocalizations get strings => geometryStrings(context);
  CanvasController get c => widget.controller;
  List<Construction> get nodes => c.page.geometry;
  GeoTool? get tool => c.geoTool;
  GraphTool? get graphTool => c.graphTool;
  GeoStyle get style => c.geoStyle;

  /// Tap and drag act on existing objects instead of building new ones.
  bool get editing => graphTool == null ? tool == null || tool == GeoTool.edit : graphTool == GraphTool.edit;

  /// A new graph is being placed: a drag draws its box, a tap drops one of the usual size.
  bool get placingGraph => graphTool == GraphTool.create;

  /// Graphs show their corner handles and can be resized by them.
  bool get resizesGraphs => graphTool == GraphTool.edit || tool == GeoTool.edit;

  /// The corner of the graph being resized, and the box being drawn for a new one.
  GraphCorner? resizing;
  Offset? boxOrigin, boxTip;

  /// While writing, grab points, linework, circle rims, graph frames and locked figures.
  bool get inlineEditing =>
      tool == null &&
      graphTool == null &&
      nodes.isNotEmpty &&
      _inkTools.contains(c.tool) &&
      !c.laserMode &&
      !c.hasLassoSelection;

  final touches = <int, Offset>{};
  bool navigating = false;

  /// A palm (or a finger next to the pen) is down: touch gestures are not for us.
  final rejected = <int>{};
  bool ignored(PointerDeviceKind? kind) =>
      kind == PointerDeviceKind.touch && rejected.isNotEmpty;

  @override
  void initState() {
    super.initState();
    widget.fingersDown?.addListener(_fingersChanged);
  }

  @override
  void dispose() {
    widget.fingersDown?.removeListener(_fingersChanged);
    super.dispose();
  }

  /// A second finger anywhere turns the gesture into navigation: a point that was being dragged
  /// goes back to where it was.
  void _fingersChanged() {
    final count = widget.fingersDown!.value.length;
    if (count < 2 || navigating) return;
    navigating = true;
    if (dragging != null && before != null) {
      c.setGeometry(before!, preview: true);
    }
    if (!mounted) return;
    setState(() {
      before = null;
      dragging = null;
      fingerPan = false;
      resizing = null;
      rulerGrab = dragOrigin = dragTip = boxOrigin = boxTip = null;
    });
  }

  /// A finger that is not allowed to draw still scrolls the page.
  bool passive(PointerDeviceKind? kind) =>
      kind == PointerDeviceKind.touch && !c.fingerDrawingEnabled;

  void pointerDown(PointerDownEvent e) {
    if (touches.isEmpty && (widget.fingersDown?.value.length ?? 0) <= 1) {
      navigating = false;
    }
    if (PalmRejection.isStylusKind(e.kind)) {
      widget.palm?.stylusDownEvent(e.pointer);
      c.onStylusDetected();
      return;
    }
    if (e.kind != PointerDeviceKind.touch) return;
    // A hovering pen only blocks fingers that would change something, as on the canvas.
    final edits = editing || c.fingerDrawingEnabled || c.strictPalmRejection;
    if (widget.palm?.rejectTouch(
          radiusMajor: e.radiusMajor,
          hoverBlocks: edits,
        ) ??
        e.radiusMajor > PalmRejection.palmRadius) {
      rejected.add(e.pointer);
      return;
    }
    touches[e.pointer] = e.localPosition;
    if (touches.length != 2) return;
    navigating = true;
    if (dragging != null && before != null) {
      c.setGeometry(before!, preview: true);
    }
    setState(() {
      before = null;
      dragging = null;
      fingerPan = false;
      resizing = null;
      rulerGrab = dragOrigin = dragTip = boxOrigin = boxTip = null;
    });
  }

  void pointerUp(PointerEvent e) {
    touches.remove(e.pointer);
    // Keep ignoring until the tap or drag callbacks of this touch have run.
    if (rejected.contains(e.pointer)) {
      Future.microtask(() => rejected.remove(e.pointer));
    }
    if (PalmRejection.isStylusKind(e.kind)) {
      widget.palm?.stylusUpEvent(e.pointer);
    }
  }

  void pointerMove(PointerMoveEvent e) {
    if (!touches.containsKey(e.pointer)) return;
    final previous = touches.values.toList();
    touches[e.pointer] = e.localPosition;
    if (touches.length != 2 || !navigating) return;
    final current = touches.values.toList();
    final span = (previous[1] - previous[0]).distance;
    if (span < 1) return;
    final factor = (current[1] - current[0]).distance / span;
    final zoom = (c.scale * factor).clamp(kMinZoom, kMaxZoom);
    final focus = world((previous[0] + previous[1]) / 2);
    c.setView(zoom, (current[0] + current[1]) / 2 - focus * zoom);
  }

  Offset world(Offset local) => c.viewportToWorld(local, c.viewportSize);
  Offset snapped(Offset p) {
    final ruler = c.rulerGeometry;
    final edge = c.rulerEnabled ? ruler.snapFor(p) : null;
    return edge == null ? p : ruler.project(edge, p);
  }

  int? hit(Offset p, bool Function(GeoFigure) accept, {int? exclude}) {
    final figures = resolveGeometry(nodes);
    var radius = _reach / c.scale;
    int? best;
    for (var i = 0; i < figures.length; i++) {
      final f = figures[i];
      if (f == null || i == exclude || !accept(f)) continue;
      final distance = f.distance(p, sides: nodes[i].sides);
      if (distance <= radius) {
        best = i;
        radius = distance;
      }
    }
    return best;
  }

  String nextName() => nextPointName({for (final n in nodes) n.label});

  bool get drawsLine => tool == GeoTool.line || tool == GeoTool.segment;
  Offset? dragOrigin, dragTip;
  Offset endpoint(Offset p) {
    final i = hit(p, (f) => f.point);
    return i == null ? snapped(p) : resolveGeometry(nodes)[i]!.p;
  }

  /// Returns whether a line was added.
  bool finishLine(Offset start, Offset end) {
    final next = [...nodes];
    int addEndpoint(Offset p) {
      final existing = hit(p, (f) => f.point);
      if (existing != null) return existing;
      next.add(
        Construction(
          GeoKind.point,
          style: style,
          position: snapped(p),
          label: nextPointName({for (final n in next) n.label}),
        ),
      );
      return next.length - 1;
    }

    final a = first ?? addEndpoint(start);
    final b = addEndpoint(end);
    final figures = resolveGeometry(next);
    if ((figures[a]!.p - figures[b]!.p).distance * c.scale < 1) return false;
    next.add(
      Construction(
        tool == GeoTool.line ? GeoKind.line : GeoKind.segment,
        style: style,
        a: a,
        b: b,
      ),
    );
    c.setGeometry(next);
    anchor = null;
    return true;
  }

  int pointAt(Offset p) {
    final existing = hit(p, (f) => f.point);
    if (existing != null) return existing;
    final index = nodes.length;
    c.setGeometry([
      ...nodes,
      Construction(
        GeoKind.point,
        style: style,
        position: snapped(p),
        label: nextName(),
      ),
    ]);
    return index;
  }

  int? objectAt(Offset p) => graphTool != null
      ? hitGraph(nodes, p, _reach / c.scale / 2)
      : hitConstruction(nodes, p, _reach / c.scale, inline: tool == null);

  /// The object a press at [p] takes hold of. The ruler lies on top of the page: what is under it
  /// cannot be grabbed through it, the press is the ruler's.
  int? grabbableAt(Offset p) => c.hitsRuler(p) ? null : objectAt(p);

  void deleteAt(int i, Offset p) {
    final f = resolveGeometry(nodes)[i]!;
    if (f.line) {
      // Beyond where the line already ends there is nothing to delete.
      final t = f.parameter(p);
      if (t < f.lo || t > f.hi) return;
    }
    final trimmed = trimExtension(nodes[i], f, p);
    c.setGeometry(
      trimmed == null
          ? deleteConstructions(nodes, nodes[i].locks.isEmpty ? {i} : geometryGroupMembers(nodes, nodes[i].locks))
          : ([...nodes]..[i] = trimmed),
    );
  }

  Future<void> rename(int i) async {
    final original = nodes[i];
    final field = TextEditingController(text: original.label);
    field.selection = TextSelection(
      baseOffset: 0,
      extentOffset: field.text.length,
    );
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(strings.geoName),
        content: TextField(
          controller: field,
          autofocus: true,
          maxLength: 24,
          textInputAction: TextInputAction.done,
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, field.text),
            child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => field.dispose());
    final name = result?.trim();
    // Only points need a name; any other object may go back to being unnamed.
    final isPoint = original.isPoint;
    if (mounted &&
        name != null &&
        (name.isNotEmpty || !isPoint) &&
        name != original.label &&
        i < nodes.length &&
        identical(nodes[i], original)) {
      c.setGeometry([...nodes]..[i] = original.edit(label: name));
    }
  }

  /// Asks for a positive number no larger than [max]; null when cancelled.
  Future<double?> askNumber(
    String title,
    String unit, {
    double? current,
    required double max,
  }) async {
    final field = TextEditingController(
      text: current == null
          ? ''
          : current.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), ''),
    );
    field.selection = TextSelection(
      baseOffset: 0,
      extentOffset: field.text.length,
    );
    double? parse(String text) {
      final value = double.tryParse(text.trim().replaceAll(',', '.'));
      return value == null || !value.isFinite || value <= 0 || value > max
          ? null
          : value;
    }

    final result = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: field,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(suffixText: unit),
          onSubmitted: (v) {
            final r = parse(v);
            if (r != null) Navigator.pop(ctx, r);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          ValueListenableBuilder(
            valueListenable: field,
            builder: (_, value, _) {
              final r = parse(value.text);
              return FilledButton(
                onPressed: r == null ? null : () => Navigator.pop(ctx, r),
                child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
              );
            },
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => field.dispose());
    return result;
  }

  /// Asks for a length in centimetres (the unit of the ruler) and returns it in world units.
  Future<double?> askRadius({double? current, String? title}) async {
    final cm = await askNumber(
      title ?? strings.geoRadius,
      'cm',
      current: current == null ? null : current / kWorldUnitsPerCm,
      max: 500,
    );
    return cm == null ? null : cm * kWorldUnitsPerCm;
  }

  /// What each step of an advanced tool wants to be tapped.
  static const _steps = <GeoTool, List<_Want>>{
    GeoTool.midpoint: [_Want.point, _Want.point],
    GeoTool.perpendicular: [_Want.line, _Want.point],
    GeoTool.bisector: [_Want.point, _Want.point],
    GeoTool.angleBisector: [_Want.point, _Want.point, _Want.point],
    GeoTool.tangent: [_Want.point, _Want.circle],
    GeoTool.ray: [_Want.point, _Want.point],
    GeoTool.segmentLength: [_Want.point],
    GeoTool.circle3: [_Want.point, _Want.point, _Want.point],
    GeoTool.semicircle: [_Want.point, _Want.point],
    GeoTool.angle: [_Want.point, _Want.point, _Want.point],
    GeoTool.angleSize: [_Want.point, _Want.point],
    GeoTool.reflect: [_Want.point, _Want.mirror],
    GeoTool.rotate: [_Want.point, _Want.point],
    GeoTool.dilate: [_Want.point, _Want.point],
    GeoTool.translate: [_Want.point, _Want.point, _Want.point],
    GeoTool.compass: [_Want.point, _Want.point, _Want.point],
    GeoTool.arc: [_Want.point, _Want.point, _Want.point],
    GeoTool.arc3: [_Want.point, _Want.point, _Want.point],
    GeoTool.vector: [_Want.point, _Want.point],
    GeoTool.ellipse: [_Want.point, _Want.point, _Want.point],
  };

  /// Polygon and polyline: every tap adds a side from the previous point. Tapping the first
  /// point again closes a polygon; tapping the last point again ends a polyline.
  bool get chaining =>
      tool == GeoTool.polygonPoints || tool == GeoTool.polyline;

  void chainTap(Offset p) {
    final index = pointAt(p);
    if (picks.isEmpty) {
      setState(() => picks.add(nodes[index]));
      return;
    }
    final previous = nodes.indexOf(picks.last);
    final start = nodes.indexOf(picks.first);
    if (previous < 0 || start < 0) {
      setState(picks.clear);
      return;
    }
    if (index == previous) {
      // Tapped where the pen already was: the chain ends here.
      setState(picks.clear);
      c.geometryObjectFinished();
      return;
    }
    final tapped = nodes[index];
    c.setGeometry([
      ...nodes,
      Construction(GeoKind.segment, style: style, a: previous, b: index),
    ]);
    if (index == start && picks.length >= 3) {
      setState(picks.clear);
      c.geometryObjectFinished();
    } else {
      setState(() => picks.add(tapped));
    }
  }

  Future<void> advancedTap(Offset p) async {
    final active = tool!;
    if (chaining) {
      chainTap(p);
      return;
    }
    final steps = _steps[active]!;
    if (picks.length >= steps.length) return; // a dialog of this tool is still open
    final index = switch (steps[picks.length]) {
      _Want.point => pointAt(p),
      _Want.line => hit(p, (f) => f.line),
      _Want.circle => hit(p, (f) => f.kind == GeoKind.circle),
      // A point, a line or a circle to mirror in; points win where they overlap.
      _Want.mirror =>
        hit(p, (f) => f.point) ??
            hit(p, (f) => f.line || f.kind == GeoKind.circle),
    };
    if (index == null || picks.any((n) => identical(n, nodes[index]))) return;
    setState(() => picks.add(nodes[index]));
    if (picks.length < steps.length) return;

    // Values a tool needs besides its objects.
    double? number;
    if (active == GeoTool.segmentLength) {
      number = await askRadius(title: strings.geoLength);
    } else if (active == GeoTool.angleSize || active == GeoTool.rotate) {
      number = await askNumber(strings.geoAngle, '°', max: 360);
    } else if (active == GeoTool.dilate) {
      number = await askNumber(strings.geoFactor, '×', max: 100);
    }
    if (!mounted) return;
    final chosen = [for (final n in picks) nodes.indexOf(n)];
    final cancelled =
        chosen.contains(-1) ||
        (const {
              GeoTool.segmentLength,
              GeoTool.angleSize,
              GeoTool.rotate,
              GeoTool.dilate,
            }.contains(active) &&
            number == null);
    if (cancelled) {
      setState(picks.clear);
      return;
    }
    final next = [...nodes];
    String name() => nextPointName({for (final n in next) n.label});
    final a = chosen[0];
    final b = chosen.length > 1 ? chosen[1] : -1;
    final third = chosen.length > 2 ? chosen[2] : -1;
    switch (active) {
      case GeoTool.midpoint:
        next.add(Construction(GeoKind.midpoint, style: style, a: a, b: b, label: name()));
      case GeoTool.perpendicular:
        next.add(Construction(GeoKind.perpendicular, style: style, a: a, b: b));
      case GeoTool.bisector:
        next.add(Construction(GeoKind.bisector, style: style, a: a, b: b));
      case GeoTool.angleBisector:
        next.add(
          Construction(
            GeoKind.angleBisector,
            style: style,
            a: a,
            b: b,
            c: third,
            trimStart: true,
          ),
        );
      case GeoTool.tangent:
        final figures = resolveGeometry(next);
        final outside =
            (figures[a]!.p - figures[b]!.p).distance >
            figures[b]!.v.distance * (1 + 1e-6);
        for (final branch in outside ? const [1, -1] : const [1]) {
          next.add(
            Construction(GeoKind.tangent, style: style, a: a, b: b, branch: branch),
          );
        }
        if (resolveGeometry(next).last == null) {
          ScaffoldMessenger.maybeOf(context)
              ?.showSnackBar(SnackBar(content: Text(strings.geoNoTangent)));
          setState(picks.clear);
          return;
        }
      case GeoTool.ray:
        next.add(Construction(GeoKind.line, style: style, a: a, b: b, trimStart: true));
      case GeoTool.segmentLength:
        next.add(
          Construction(
            GeoKind.point,
            style: style,
            position: resolveGeometry(next)[a]!.p + Offset(number!, 0),
            label: name(),
          ),
        );
        next.add(
          Construction(
            GeoKind.segment,
            style: style,
            a: a,
            b: next.length - 1,
            measure: true,
          ),
        );
      case GeoTool.circle3:
        next.add(Construction(GeoKind.circle3, style: style, a: a, b: b, c: third));
      case GeoTool.semicircle:
        next.add(Construction(GeoKind.semicircle, style: style, a: a, b: b));
      case GeoTool.angle:
        next.add(Construction(GeoKind.angle, style: style, a: a, b: b, c: third));
      case GeoTool.angleSize:
        next.add(
          Construction(
            GeoKind.rotate,
            style: style,
            a: a,
            b: b,
            turn: number!,
            label: name(),
          ),
        );
        next.add(
          Construction(GeoKind.angle, style: style, a: a, b: b, c: next.length - 1),
        );
      case GeoTool.reflect:
        next.add(Construction(GeoKind.reflect, style: style, a: a, b: b, label: name()));
      case GeoTool.rotate:
        next.add(
          Construction(GeoKind.rotate, style: style, a: a, b: b, turn: number!, label: name()),
        );
      case GeoTool.dilate:
        next.add(
          Construction(GeoKind.dilate, style: style, a: a, b: b, turn: number!, label: name()),
        );
      case GeoTool.translate:
        next.add(
          Construction(GeoKind.translate, style: style, a: a, b: b, c: third, label: name()),
        );
      case GeoTool.compass:
        next.add(Construction(GeoKind.compass, style: style, a: a, b: b, c: third));
      case GeoTool.arc:
        next.add(Construction(GeoKind.arc, style: style, a: a, b: b, c: third));
      case GeoTool.arc3:
        next.add(Construction(GeoKind.arc3, style: style, a: a, b: b, c: third));
      case GeoTool.vector:
        next.add(Construction(GeoKind.vector, style: style, a: a, b: b));
      case GeoTool.ellipse:
        next.add(Construction(GeoKind.ellipse, style: style, a: a, b: b, c: third));
      default:
        break;
    }
    c.setGeometry(next);
    setState(picks.clear);
    c.geometryObjectFinished();
  }

  /// Circle tool, centre already chosen: fix the radius by number instead of a second point.
  Future<void> circleByRadius() async {
    final centre = anchor;
    if (centre == null) return;
    final radius = await askRadius();
    final a = first;
    if (!mounted || radius == null || a == null || !identical(anchor, centre)) {
      return;
    }
    c.setGeometry([
      ...nodes,
      Construction(GeoKind.circle, style: style, a: a, radius: radius),
    ]);
    setState(() => anchor = null);
    c.geometryObjectFinished();
  }

  Future<void> objectMenu(int i, Offset p, Offset global) async {
    if (navigating || i >= nodes.length) return;
    if (nodes[i].kind == GeoKind.graph) {
      await showGraphMenu(context: context, canvas: c, index: i, global: global);
      return;
    }
    final original = nodes[i];
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final pos = overlay.globalToLocal(global);
    PopupMenuItem<String> item(String value, IconData icon, String label) =>
        PopupMenuItem(
          value: value,
          child: Row(
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: Spacing.md),
              Text(label),
            ],
          ),
        );
    final shape = resolveGeometry(nodes)[i];
    final circle = shape?.kind == GeoKind.circle;
    final measurable = circle || shape?.kind == GeoKind.segment;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        pos & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        item('rename', Icons.drive_file_rename_outline, strings.geoRename),
        item('style', Icons.format_paint_outlined, strings.geoStyle),
        if (original.hasFixedRadius)
          item('radius', Icons.straighten, strings.geoRadius),
        // A segment can show its length and a circle its radius, next to its name.
        if (measurable)
          item(
            'measure',
            original.measure ? Icons.visibility_off_outlined : Icons.square_foot,
            circle
                ? (original.measure ? strings.geoHideRadius : strings.geoShowRadius)
                : (original.measure ? strings.geoHideLength : strings.geoShowLength),
          ),
        item('delete', Icons.delete_outline, strings.libDelete),
      ],
    );
    if (!mounted || i >= nodes.length || !identical(original, nodes[i])) return;
    if (action == 'style') {
      // Right where the object was touched, not as a dialog over the page.
      await editGeometryStyle(
        context: context,
        canvas: c,
        indices: {i},
        anchorRect: pos & Size.zero,
      );
    }
    if (action == 'radius') {
      final radius = await askRadius(current: original.radius);
      if (mounted &&
          radius != null &&
          i < nodes.length &&
          identical(original, nodes[i])) {
        final next = resizeConstructionCircle(nodes, i, radius);
        if (!identical(next, nodes)) c.setGeometry(next);
      }
    }
    if (action == 'measure') {
      c.setGeometry([...nodes]..[i] = original.edit(measure: !original.measure));
    }
    if (action == 'rename') await rename(i);
    if (action == 'delete') deleteAt(i, p);
  }

  /// Returns whether a crossing point was added.
  bool addCrossings(Iterable<Crossing> crossings) {
    final next = [...nodes];
    final figures = resolveGeometry(nodes);
    for (final cross in crossings) {
      final exists = nodes.asMap().entries.any((entry) {
        final n = entry.value;
        if (n.kind != GeoKind.intersection ||
            !((n.a == cross.a && n.b == cross.b) ||
                (n.b == cross.a && n.a == cross.b))) {
          return false;
        }
        final f = figures[entry.key];
        return f != null && (f.p - cross.point).distance < 1e-8;
      });
      if (!exists) {
        next.add(
          Construction(
            GeoKind.intersection,
            style: style,
            a: cross.a,
            b: cross.b,
            branch: cross.branch,
            label: nextPointName({for (final n in next) n.label}),
          ),
        );
      }
    }
    final added = next.length != nodes.length;
    if (added) c.setGeometry(next);
    setState(() => anchor = null);
    return added;
  }

  /// Puts a new graph on the page and asks for its functions right away.
  Future<void> placeGraph(Rect box) async {
    final index = c.addGraph(box);
    await editGraphFunctions(context: context, canvas: c, index: index);
    c.graphObjectFinished();
  }

  Future<void> tap(Offset p, Offset global) async {
    if (placingGraph) {
      const size = GraphSpec.defaultSize;
      await placeGraph(Rect.fromCenter(center: p, width: size.width, height: size.height));
      return;
    }
    if (editing) {
      final i = grabbableAt(p);
      if (i != null) await objectMenu(i, p, global);
      return;
    }
    if (tool!.advanced) {
      await advancedTap(p);
      return;
    }
    if (drawsLine && first != null) {
      var added = false;
      setState(() {
        added = finishLine(p, p);
        dragTip = null;
      });
      if (added) c.geometryObjectFinished();
      return;
    }
    if (drawsLine) dragTip = null;
    if (tool == GeoTool.point) {
      pointAt(p);
      c.geometryObjectFinished();
      return;
    }
    final a = first;
    if (tool == GeoTool.intersection && a == null) {
      final crossing = crossingAt(resolveGeometry(nodes), p, _reach / c.scale);
      if (crossing != null) {
        if (addCrossings([crossing])) c.geometryObjectFinished();
        return;
      }
    }
    final curve =
        tool == GeoTool.intersection || (tool == GeoTool.parallel && a == null);
    final index = curve
        ? hit(
            p,
            (f) =>
                f.line ||
                (tool == GeoTool.intersection && f.kind == GeoKind.circle),
            exclude: a,
          )
        : pointAt(p);
    if (index == null || index == a) return;
    if (a == null || a >= nodes.length) {
      setState(() => anchor = nodes[index]);
      return;
    }
    final kind = GeoKind.values.byName(tool!.name);
    if (kind == GeoKind.intersection) {
      final crossings = crossingsOf(resolveGeometry(nodes), a, index).toList();
      if (crossings.isEmpty) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(strings.geoUndefined)));
      }
      if (addCrossings(crossings)) c.geometryObjectFinished();
      return;
    }
    final next = [
      ...nodes,
      Construction(kind, style: style, a: a, b: index, sides: c.geoSides),
    ];
    if (kind == GeoKind.polygon) {
      // The remaining corners become points of their own, each the previous side turned by the
      // polygon's inner angle, so they follow the two defining points and can be built on.
      final inner = 180 - 360 / c.geoSides;
      var from = a, about = index;
      for (var k = 2; k < c.geoSides; k++) {
        next.add(
          Construction(
            GeoKind.rotate,
            style: style,
            a: from,
            b: about,
            turn: inner,
            label: nextPointName({for (final n in next) n.label}),
          ),
        );
        from = about;
        about = next.length - 1;
      }
    }
    c.setGeometry(next);
    setState(() => anchor = null);
    c.geometryObjectFinished();
  }

  void finishDrag() {
    if (dragging != null && before != null && !identical(before, nodes)) {
      c.setGeometry(nodes, before: before);
    }
    rulerGrab = null;
    before = null;
    dragging = null;
    resizing = null;
    dragMoved = false;
    fingerPan = false;
  }

  void panStart(DragStartDetails e) {
    dragging = null;
    fingerPan = false;
    if (navigating || ignored(e.kind)) return;
    final p = world(e.localPosition);
    pressLocal = e.localPosition;
    pressGlobal = e.globalPosition;
    dragMoved = false;
    fingerPan = false;
    dragging = null;
    resizing = null;
    if (placingGraph) {
      if (passive(e.kind)) {
        fingerPan = true;
      } else {
        setState(() => boxOrigin = boxTip = p);
      }
      return;
    }
    if (editing) {
      // A corner handle wins over the box it belongs to.
      final corner = resizesGraphs && !c.hitsRuler(p)
          ? graphCornerAt(nodes, p, _reach / c.scale)
          : null;
      if (corner != null) {
        dragging = corner.$1;
        resizing = corner.$2;
      } else {
        dragging = grabbableAt(p);
      }
      if (dragging == null && (tool != null || graphTool != null)) {
        if (c.hitsRuler(p)) {
          rulerGrab = c.rulerCenter - p;
        } else if (passive(e.kind)) {
          fingerPan = true;
        }
      }
      before = nodes;
      return;
    }
    if (passive(e.kind)) {
      fingerPan = true;
      return;
    }
    if (c.hitsRuler(p) && !(drawsLine && c.rulerGeometry.snapFor(p) != null)) {
      rulerGrab = c.rulerCenter - p;
    }
    if (drawsLine && rulerGrab == null) {
      setState(() {
        dragOrigin = p;
        dragTip = p;
      });
    }
    before = nodes;
  }

  void panUpdate(DragUpdateDetails e) {
    if (navigating) return;
    if (fingerPan) {
      c.panBy(e.delta);
      return;
    }
    if (rulerGrab != null) {
      c.setRulerTransform(world(e.localPosition) + rulerGrab!, c.rulerAngle);
      return;
    }
    if (dragOrigin != null) {
      setState(() => dragTip = world(e.localPosition));
      return;
    }
    if (boxOrigin != null) {
      setState(() => boxTip = world(e.localPosition));
      return;
    }
    final i = dragging;
    if (i == null || i >= nodes.length) return;
    if (!dragMoved &&
        (e.localPosition - pressLocal!).distance < _tapSlop) {
      return;
    }
    dragMoved = true;
    final source = before!;
    final from = world(pressLocal!);
    final corner = resizing;
    if (corner != null) {
      final next = resizeGraph(source, i, corner, world(e.localPosition));
      if (!identical(next, nodes)) c.setGeometry(next, preview: true);
      return;
    }
    final original = source[i];
    final anchor = original.kind == GeoKind.point ? original.position : from;
    final delta = snapped(anchor + world(e.localPosition) - from) - anchor;
    c.dragGeometry(source, i, delta);
  }

  void panEnd() {
    // A press on a point that never really travelled was meant as a tap.
    final pressed = dragging;
    final asTap = pressed != null && !dragMoved && !navigating;
    final at = pressLocal, global = pressGlobal;
    var added = false;
    if (dragOrigin != null && dragTip != null) {
      added = finishLine(dragOrigin!, dragTip!);
    }
    final drawn = boxOrigin != null && boxTip != null ? Rect.fromPoints(boxOrigin!, boxTip!) : null;
    setState(() {
      dragOrigin = dragTip = boxOrigin = boxTip = null;
      finishDrag();
    });
    if (drawn != null && !navigating) {
      // A box too small to have been meant becomes one of the usual size around the press.
      const usual = GraphSpec.defaultSize, least = GraphSpec.minSize;
      placeGraph(
        drawn.width < least.width || drawn.height < least.height
            ? Rect.fromCenter(center: drawn.center, width: usual.width, height: usual.height)
            : drawn,
      );
    }
    if (added) c.geometryObjectFinished();
    if (asTap && at != null && global != null && pressed < nodes.length) {
      objectMenu(pressed, world(at), global);
    }
  }

  CustomPainter? _preview() {
    Offset local(Offset p) => c.worldToViewport(p, c.viewportSize);
    final a = first;
    final chosen = [
      ?a,
      for (final n in picks) nodes.indexOf(n),
    ].where((i) => i >= 0).toList();
    final figures = chosen.isEmpty && dragTip == null
        ? null
        : resolveGeometry(nodes);
    final halos = <_Halo>[
      for (final i in chosen)
        if (figures![i] case final picked?)
          picked.point
              ? _Halo.point(local(picked.p))
              : picked.kind == GeoKind.circle
              ? _Halo.circle(local(picked.p), picked.v.distance * c.scale)
              : _Halo.line(
                  local(picked.p),
                  local(picked.p + picked.v),
                  !picked.lo.isFinite,
                  !picked.hi.isFinite,
                ),
    ];
    (Offset, Offset)? line;
    if (drawsLine && dragTip != null) {
      final picked = a == null ? null : figures![a];
      final start = picked != null
          ? picked.p
          : endpoint(dragOrigin ?? dragTip!);
      line = (local(start), local(endpoint(dragTip!)));
    }
    final box = boxOrigin != null && boxTip != null
        ? Rect.fromPoints(local(boxOrigin!), local(boxTip!))
        : null;
    final handles = <Offset>[
      if (resizesGraphs)
        for (var i = 0; i < nodes.length; i++)
          if (graphBox(nodes, i) case final r?)
            for (final corner in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) local(corner),
    ];
    if (halos.isEmpty && line == null && box == null && handles.isEmpty) return null;
    return _Preview(
      box: box,
      handles: handles,
      line: line,
      infinite: tool == GeoTool.line,
      color: Color(style.color),
      pattern: style.pattern,
      halos: halos,
    );
  }

  String get hint {
    if (graphTool != null) return placingGraph ? strings.fnCreateHint : strings.fnEditHint;
    if (chaining) {
      return picks.isEmpty
          ? strings.geoPickPoint
          : tool == GeoTool.polyline
          ? strings.geoChainEnd
          : strings.geoChainClose;
    }
    final steps = _steps[tool];
    if (steps == null) return _basicHint;
    final step = picks.length.clamp(0, steps.length - 1);
    final what = switch (steps[step]) {
      _Want.point => strings.geoPickPoint,
      _Want.line => strings.geoSelectLine,
      _Want.circle => strings.geoPickCircle,
      _Want.mirror => strings.geoPickMirror,
    };
    return steps.length == 1 ? what : '$what (${step + 1}/${steps.length})';
  }

  String get _basicHint => switch (tool!) {
    GeoTool.edit => strings.geoEditHint,
    GeoTool.point => strings.geoPlacePoint,
    GeoTool.parallel =>
      first == null ? strings.geoSelectLine : strings.geoThrough,
    GeoTool.intersection =>
      first == null ? strings.geoSelectCurve : strings.geoCrossing,
    GeoTool.circle =>
      first == null ? strings.geoCenter : strings.geoCircumference,
    _ => first == null ? strings.geoVertexOne : strings.geoVertexTwo,
  };

  Widget _gestures() => GestureDetector(
    supportedDevices: {
      PointerDeviceKind.stylus,
      PointerDeviceKind.mouse,
      PointerDeviceKind.touch,
      if (tool != null || graphTool != null) PointerDeviceKind.invertedStylus,
    },
    behavior: HitTestBehavior.opaque,
    dragStartBehavior: DragStartBehavior.down,
    onSecondaryTapUp: (e) {
      if (navigating) return;
      final p = world(e.localPosition);
      final i = grabbableAt(p);
      if (i != null) objectMenu(i, p, e.globalPosition);
    },
    onTapDown: (e) {
      if (drawsLine && !navigating && !passive(e.kind) && !ignored(e.kind)) {
        setState(() => dragTip = world(e.localPosition));
      }
    },
    onTapUp: (e) {
      if (navigating || ignored(e.kind) || (passive(e.kind) && !editing)) return;
      tap(world(e.localPosition), e.globalPosition);
    },
    onPanStart: panStart,
    onPanUpdate: panUpdate,
    onPanEnd: (_) => panEnd(),
    onPanCancel: () => setState(() {
      dragOrigin = dragTip = boxOrigin = boxTip = null;
      if (dragging != null && before != null) {
        c.setGeometry(before!, preview: true);
      }
      before = null;
      finishDrag();
    }),
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: pointerDown,
      onPointerMove: pointerMove,
      onPointerUp: pointerUp,
      onPointerCancel: pointerUp,
      child: CustomPaint(painter: _preview()),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final active = tool;
    final graphs = graphTool;
    return Stack(
      children: [
        if (active != null || graphs != null)
          Positioned.fill(child: _gestures())
        else if (inlineEditing)
          Positioned.fill(
            child: _GeometryRegion(
              claims: (local) => grabbableAt(world(local)) != null,
              child: _gestures(),
            ),
          ),
        if (c.geoBarOpen)
          Positioned(
            left: Spacing.sm,
            right: Spacing.sm,
            top: Spacing.sm,
            child: Center(child: _appear(-1, _modeBar(context, active))),
          )
        else if (c.graphBarOpen)
          Positioned(
            left: Spacing.sm,
            right: Spacing.sm,
            top: Spacing.sm,
            child: Center(child: _appear(-1, _graphBar(context, graphs))),
          ),
        if (active != null || graphs != null)
          Positioned(
            left: Spacing.sm,
            right: Spacing.sm,
            bottom: Spacing.md,
            child: SafeArea(
              top: false,
              child: Center(
                child: IgnorePointer(
                  child: _appear(
                    1,
                    _hintBar(
                      context,
                      active != null ? GeoToolIcon(active) : Icon(graphToolIcon(graphs!)),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _appear(double from, Widget child) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Motion.normal,
    curve: Curves.easeOutCubic,
    builder: (context, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, (1 - t) * 12 * from),
        child: child,
      ),
    ),
    child: child,
  );

  Widget _surface(BuildContext context, Widget child) => FloatingBar(child: child);

  /// The geometry bar: every tool one tap away, the settings that go with the current one, and
  /// the way out. While the pen has the page back no tool is lit, and a tap on one arms it again.
  Widget _modeBar(BuildContext context, GeoTool? active) {
    final colors = context.colors;
    Widget divider() => Container(
      width: 1,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: Spacing.xs),
      color: colors.outlineVariant,
    );
    return _surface(
      context,
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.xs,
          vertical: Spacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final t in c.geoPinned)
              _ModeButton(
                icon: GeoToolIcon(t),
                label: geoToolLabel(strings, t),
                selected: t == active,
                onTap: () => c.setGeoTool(t),
              ),
            // A tool picked from "More tools" sits here while it is in use.
            if (active != null && !c.isGeoPinned(active))
              _ModeButton(
                icon: GeoToolIcon(active),
                label: geoToolLabel(strings, active),
                selected: true,
                onTap: () {},
              ),
            divider(),
            if (active == GeoTool.polygon) ...[
              IconButton(
                tooltip: '${strings.geoSides}: ${c.geoSides - 1}',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.remove),
                onPressed: c.geoSides > 3
                    ? () => c.setGeoSides(c.geoSides - 1)
                    : null,
              ),
              Semantics(
                label: strings.geoSides,
                child: SizedBox(
                  width: 22,
                  child: Text(
                    '${c.geoSides}',
                    textAlign: TextAlign.center,
                    style: context.text.titleSmall,
                  ),
                ),
              ),
              IconButton(
                tooltip: '${strings.geoSides}: ${c.geoSides + 1}',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add),
                onPressed: c.geoSides < 12
                    ? () => c.setGeoSides(c.geoSides + 1)
                    : null,
              ),
            ],
            if (active == GeoTool.circle && first != null)
              TextButton.icon(
                onPressed: circleByRadius,
                icon: const Icon(Icons.straighten, size: 18),
                label: Text(strings.geoRadius),
              ),
            // Colour and pattern open right under the dot, not as a dialog over the page.
            Builder(
              builder: (anchor) => IconButton(
                tooltip: strings.geoStyle,
                icon: _StyleDot(style: style, outline: colors.outlineVariant),
                onPressed: () => showAnchoredPopover<void>(
                  context: context,
                  anchorContext: anchor,
                  width: 300,
                  builder: (_) => ListenableBuilder(
                    listenable: c,
                    builder: (_, _) => GeometryStylePicker(
                      canvas: c,
                      style: c.geoStyle,
                      onChanged: c.setGeoStyle,
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: strings.geoKeepTool,
              isSelected: c.geoKeepTool,
              // A lock, not a pin: pins are for keeping tools in this bar.
              icon: Icon(Icons.lock_open_outlined, color: colors.onSurfaceVariant),
              selectedIcon: Icon(Icons.lock, color: colors.primary),
              onPressed: () => c.setGeoKeepTool(!c.geoKeepTool),
            ),
            divider(),
            IconButton(
              tooltip: strings.geoDone,
              icon: Icon(Icons.close, color: colors.onSurfaceVariant),
              onPressed: c.closeGeometry,
            ),
          ],
        ),
      ),
    );
  }

  /// The functions bar: the geometry bar's shape with the two tools graphs need.
  Widget _graphBar(BuildContext context, GraphTool? active) {
    final colors = context.colors;
    Widget divider() => Container(
      width: 1,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: Spacing.xs),
      color: colors.outlineVariant,
    );
    return _surface(
      context,
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Spacing.xs, vertical: Spacing.xxs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final t in GraphTool.values)
              _ModeButton(
                icon: Icon(graphToolIcon(t)),
                label: graphToolLabel(strings, t),
                selected: t == active,
                onTap: () => c.setGraphTool(t),
              ),
            divider(),
            // The style the next curve is drawn in.
            Builder(
              builder: (anchor) => IconButton(
                tooltip: strings.fnCurveStyle,
                icon: _StyleDot(style: style, outline: colors.outlineVariant),
                onPressed: () => showAnchoredPopover<void>(
                  context: context,
                  anchorContext: anchor,
                  width: 300,
                  builder: (_) => ListenableBuilder(
                    listenable: c,
                    builder: (_, _) => GeometryStylePicker(
                      canvas: c,
                      style: c.geoStyle,
                      onChanged: c.setGeoStyle,
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: strings.geoKeepTool,
              isSelected: c.geoKeepTool,
              icon: Icon(Icons.lock_open_outlined, color: colors.onSurfaceVariant),
              selectedIcon: Icon(Icons.lock, color: colors.primary),
              onPressed: () => c.setGeoKeepTool(!c.geoKeepTool),
            ),
            divider(),
            IconButton(
              tooltip: strings.geoDone,
              icon: Icon(Icons.close, color: colors.onSurfaceVariant),
              onPressed: c.closeFunctions,
            ),
          ],
        ),
      ),
    );
  }

  /// What the next tap does. Information only: every control lives in the geometry bar.
  Widget _hintBar(BuildContext context, Widget icon) => _surface(
    context,
    Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.lg,
        vertical: Spacing.md,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconTheme.merge(
            data: IconThemeData(color: context.colors.primary, size: 20),
            child: icon,
          ),
          const SizedBox(width: Spacing.md),
          Flexible(
            child: AnimatedSwitcher(
              duration: Motion.fast,
              child: Text(
                hint,
                key: ValueKey(hint),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodyMedium,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// One tool of the geometry bar, lit like the tools of the main toolbar.
class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Widget icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.xxs),
          child: InkWell(
            onTap: onTap,
            borderRadius: Radii.mdAll,
            child: AnimatedContainer(
              duration: Motion.fast,
              width: Sizes.minTouch - 4,
              height: Sizes.minTouch - 4,
              decoration: BoxDecoration(
                color: selected ? colors.primaryContainer : Colors.transparent,
                borderRadius: Radii.mdAll,
              ),
              child: Center(
                child: IconTheme.merge(
                  data: IconThemeData(
                    size: Sizes.toolIcon,
                    color: selected
                        ? colors.onPrimaryContainer
                        : colors.onSurfaceVariant,
                  ),
                  child: icon,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The current colour and line pattern at a glance.
class _StyleDot extends StatelessWidget {
  const _StyleDot({required this.style, required this.outline});

  final GeoStyle style;
  final Color outline;

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    padding: const EdgeInsets.all(1),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: outline),
    ),
    // The colour as the page will show it (a dark page draws black ink light).
    child: DarkPageFilter(
      child: DecoratedBox(
        decoration: BoxDecoration(color: Color(style.color), shape: BoxShape.circle),
      ),
    ),
  );
}

enum _Want { point, line, circle, mirror }

/// Lets touches through to the page unless the press landed on editable geometry.
class _GeometryRegion extends SingleChildRenderObjectWidget {
  const _GeometryRegion({required this.claims, required super.child});

  final bool Function(Offset local) claims;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGeometryRegion(claims);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderGeometryRegion renderObject,
  ) => renderObject.claims = claims;
}

class _RenderGeometryRegion extends RenderProxyBox {
  _RenderGeometryRegion(this.claims);

  bool Function(Offset local) claims;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      size.contains(position) &&
      claims(position) &&
      super.hitTest(result, position: position);
}

/// The object already chosen for the construction in progress.
class _Halo {
  final Offset a, b;
  final double radius;
  final bool line, openStart, openEnd;
  const _Halo.point(this.a)
    : b = a,
      radius = 0,
      line = false,
      openStart = false,
      openEnd = false;
  const _Halo.circle(this.a, this.radius)
    : b = a,
      line = false,
      openStart = false,
      openEnd = false;
  const _Halo.line(this.a, this.b, this.openStart, this.openEnd)
    : radius = 0,
      line = true;

  @override
  bool operator ==(Object other) =>
      other is _Halo &&
      other.a == a &&
      other.b == b &&
      other.radius == radius &&
      other.line == line &&
      other.openStart == openStart &&
      other.openEnd == openEnd;

  @override
  int get hashCode => Object.hash(a, b, radius, line, openStart, openEnd);
}

class _Preview extends CustomPainter {
  /// The box of the graph being drawn, and the corner handles of the graphs on the page.
  final Rect? box;
  final List<Offset> handles;
  final (Offset, Offset)? line;
  final bool infinite;
  final Color color;
  final GeoPattern pattern;
  final List<_Halo> halos;
  const _Preview({
    this.box,
    this.handles = const [],
    required this.line,
    required this.infinite,
    required this.color,
    required this.pattern,
    required this.halos,
  });

  Offset _reach(Offset from, Offset to, Size size) {
    final v = to - from;
    if (v.distance <= 0) return Offset.zero;
    return v /
        v.distance *
        (size.longestSide * 2 + (size.center(Offset.zero) - from).distance);
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final h in halos) {
      final glow = Paint()
        ..color = color.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 8;
      if (h.line) {
        final far = _reach(h.a, h.b, size);
        canvas.drawLine(
          h.openStart ? h.a - far : h.a,
          h.openEnd ? h.b + far : h.b,
          glow,
        );
      } else if (h.radius > 0) {
        canvas.drawCircle(h.a, h.radius, glow);
      } else {
        canvas.drawCircle(h.a, 11, glow..strokeWidth = 5);
      }
    }
    final drawn = box;
    if (drawn != null) {
      final frame = RRect.fromRectAndRadius(drawn, const Radius.circular(6));
      canvas.drawRRect(frame, Paint()..color = color.withValues(alpha: 0.08));
      canvas.drawRRect(
        frame,
        Paint()
          ..color = color.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    for (final h in handles) {
      canvas.drawCircle(h, 6, Paint()..color = Colors.white);
      canvas.drawCircle(
        h,
        6,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    final l = line;
    if (l == null) return;
    final (start, end) = l;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.65)
      ..strokeWidth = 2;
    final extension = infinite ? _reach(start, end, size) : Offset.zero;
    final a = start - extension, b = end + extension;
    paint.style = PaintingStyle.stroke;
    paintConstructionPath(
      canvas,
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy),
      paint,
      pattern,
    );
    paint.style = PaintingStyle.fill;
    canvas.drawCircle(start, 4, paint);
    canvas.drawCircle(end, 4, paint);
  }

  @override
  bool shouldRepaint(_Preview old) =>
      old.box != box ||
      !listEquals(old.handles, handles) ||
      old.line != line ||
      old.infinite != infinite ||
      old.pattern != pattern ||
      old.color != color ||
      !listEquals(old.halos, halos);
}
