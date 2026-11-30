// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import '../../logic/canvas_controller.dart';
import '../../constants.dart';
import '../../logic/palm_rejection.dart';
import '../../l10n/l10n.dart';

import 'package:flutter/gestures.dart'
    show DragStartBehavior, PointerDeviceKind;

import '../../models/construction.dart';
import '../../models/stroke.dart';
import 'geometry_style_dialog.dart';
import 'world_painter.dart' show paintConstructionPath;

enum _Tool {
  handwriting,
  point,
  move,
  line,
  segment,
  delete,
  lasso,
  circle,
  polygon,
  parallel,
  intersection,
  rename,
}

class ConstructionTools extends StatefulWidget {
  final CanvasController controller;
  const ConstructionTools({super.key, required this.controller});
  @override
  State<ConstructionTools> createState() => _ConstructionToolsState();
}

class _ConstructionToolsState extends State<ConstructionTools> {
  _Tool tool = _Tool.handwriting;
  Construction? anchor;
  int? get first {
    final selected = anchor;
    if (selected == null) return null;
    final index = nodes.indexOf(selected);
    return index < 0 ? null : index;
  }

  int? dragging;
  int sides = 3;
  GeoStyle style = const GeoStyle();
  Offset? rulerGrab;
  List<Construction>? before;
  AppLocalizations get strings =>
      Localizations.of<AppLocalizations>(context, AppLocalizations) ??
      lookupAppLocalizations(const Locale('en'));
  CanvasController get c => widget.controller;
  List<Construction> get nodes => c.page.geometry;

  final touches = <int, Offset>{};
  bool navigating = false;

  void pointerDown(PointerDownEvent e) {
    if (touches.isEmpty) navigating = false;
    if (PalmRejection.isStylusKind(e.kind)) {
      c.onStylusDetected();
      return;
    }
    if (e.kind != PointerDeviceKind.touch ||
        e.radiusMajor > PalmRejection.palmRadius) {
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
      rulerGrab = dragOrigin = dragTip = null;
    });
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
    var radius = 16 / c.scale;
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

  bool get drawsLine => tool == _Tool.line || tool == _Tool.segment;
  Offset? dragOrigin, dragTip;
  Offset endpoint(Offset p) {
    final i = hit(p, (f) => f.point);
    return i == null ? snapped(p) : resolveGeometry(nodes)[i]!.p;
  }

  void finishLine(Offset start, Offset end) {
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
    if ((figures[a]!.p - figures[b]!.p).distance * c.scale < 1) return;
    next.add(
      Construction(
        tool == _Tool.line ? GeoKind.line : GeoKind.segment,
        style: style,
        a: a,
        b: b,
      ),
    );
    c.setGeometry(next);
    anchor = null;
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

  int? objectAt(Offset p) => hit(p, (f) => f.point) ?? hit(p, (f) => !f.point);

  void deleteAt(int i, Offset p) {
    final f = resolveGeometry(nodes)[i]!;
    if (f.line &&
        ((f.trimStart && f.parameter(p) < 0) ||
            (f.trimEnd && f.parameter(p) > 1))) {
      return;
    }
    final trimmed = trimExtension(nodes[i], f, p);
    c.setGeometry(
      trimmed == null
          ? deleteConstructions(nodes, {i})
          : ([...nodes]..[i] = trimmed),
    );
  }

  Future<void> rename(int i) async {
    final original = nodes[i];
    var name = original.label;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(strings.geoName),
        content: TextFormField(
          initialValue: name,
          autofocus: true,
          onChanged: (v) => name = v,
          onFieldSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, name),
            child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
          ),
        ],
      ),
    );
    if (mounted &&
        result != null &&
        result.trim().isNotEmpty &&
        i < nodes.length &&
        identical(nodes[i], original)) {
      c.setGeometry([...nodes]..[i] = original.edit(label: result.trim()));
    }
  }

  Future<void> objectMenu(Offset local, Offset global) async {
    if (navigating) return;
    final p = world(local);
    final i = objectAt(p);
    if (i == null) return;
    final original = nodes[i];
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final pos = overlay.globalToLocal(global);
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        pos & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(value: "style", child: Text(strings.geoStyle)),
        PopupMenuItem(value: "rename", child: Text(strings.geoRename)),
        PopupMenuItem(value: "delete", child: Text(strings.libDelete)),
      ],
    );
    if (!mounted || i >= nodes.length || !identical(original, nodes[i])) return;
    if (action == "style") {
      final next = await chooseGeometryStyle(context, original.style);
      if (mounted &&
          next != null &&
          i < nodes.length &&
          identical(original, nodes[i])) {
        c.setGeometry([...nodes]..[i] = original.edit(style: next));
      }
    }
    if (action == "rename") await rename(i);
    if (action == "delete") deleteAt(i, p);
  }

  void addCrossings(Iterable<Crossing> crossings) {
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
    if (next.length != nodes.length) c.setGeometry(next);
    setState(() => anchor = null);
  }

  Future<void> tap(Offset p) async {
    if (drawsLine && first != null) {
      setState(() {
        finishLine(p, p);
        dragTip = null;
      });
      return;
    }
    if (drawsLine) dragTip = null;
    if (tool == _Tool.delete || tool == _Tool.rename) {
      final i = objectAt(p);
      if (i != null) {
        if (tool == _Tool.delete) {
          deleteAt(i, p);
        } else {
          await rename(i);
        }
      }
      return;
    }
    if (tool == _Tool.point) {
      pointAt(p);
      return;
    }
    if (tool == _Tool.move) return;
    final a = first;
    if (tool == _Tool.intersection && a == null) {
      final crossing = crossingAt(resolveGeometry(nodes), p, 16 / c.scale);
      if (crossing != null) {
        addCrossings([crossing]);
        return;
      }
    }
    final curve =
        tool == _Tool.intersection || (tool == _Tool.parallel && a == null);
    final index = curve
        ? hit(
            p,
            (f) =>
                f.line ||
                (tool == _Tool.intersection && f.kind == GeoKind.circle),
            exclude: a,
          )
        : pointAt(p);
    if (index == null || index == a) return;
    if (a == null || a >= nodes.length) {
      setState(() => anchor = nodes[index]);
      return;
    }
    final kind = GeoKind.values.byName(tool.name);
    if (kind == GeoKind.intersection) {
      final crossings = crossingsOf(resolveGeometry(nodes), a, index).toList();
      if (crossings.isEmpty) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(strings.geoUndefined)));
      }
      addCrossings(crossings);
      return;
    }
    c.setGeometry([
      ...nodes,
      Construction(kind, style: style, a: a, b: index, sides: sides),
    ]);
    setState(() => anchor = null);
  }

  void finishDrag() {
    if (dragging != null && before != null && !identical(before, nodes)) {
      c.setGeometry(nodes, before: before);
    }
    rulerGrab = null;
    before = null;
    dragging = null;
  }

  CustomPainter? _preview() {
    if (!drawsLine || dragTip == null) return null;
    final a = first;
    final start = a != null
        ? resolveGeometry(nodes)[a]?.p
        : endpoint(dragOrigin ?? dragTip!);
    if (start == null) return null;
    Offset local(Offset p) => c.worldToViewport(p, c.viewportSize);
    return _LinePreview(
      local(start),
      local(endpoint(dragTip!)),
      tool == _Tool.line,
      Color(style.color),
      style.pattern,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hint = switch (tool) {
      _Tool.handwriting => strings.geoTools,
      _Tool.point => strings.geoPlacePoint,
      _Tool.delete => strings.geoTapDelete,
      _Tool.rename => strings.geoTapRename,
      _Tool.move => strings.geoDrag,
      _Tool.parallel =>
        first == null ? strings.geoSelectLine : strings.geoThrough,
      _Tool.intersection =>
        first == null ? strings.geoSelectCurve : strings.geoCrossing,
      _Tool.circle =>
        first == null ? strings.geoCenter : strings.geoCircumference,
      _ => first == null ? strings.geoVertexOne : strings.geoVertexTwo,
    };
    return Stack(
      children: [
        if (tool != _Tool.handwriting)
          Positioned.fill(
            child: GestureDetector(
              supportedDevices: {
                PointerDeviceKind.stylus,
                PointerDeviceKind.invertedStylus,
                PointerDeviceKind.mouse,
                if (c.fingerDrawingEnabled) PointerDeviceKind.touch,
              },
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onLongPressStart: tool == _Tool.move
                  ? (e) => objectMenu(e.localPosition, e.globalPosition)
                  : null,
              onSecondaryTapUp: (e) =>
                  objectMenu(e.localPosition, e.globalPosition),
              onTapDown: (e) {
                if (drawsLine && !navigating) {
                  setState(() {
                    dragTip = world(e.localPosition);
                  });
                }
              },
              onTapUp: (e) {
                if (!navigating) tap(world(e.localPosition));
              },
              onPanStart: (e) {
                if (navigating) return;
                final p = world(e.localPosition);
                dragging = tool == _Tool.move
                    ? hit(p, (f) => f.kind == GeoKind.point)
                    : null;
                if (dragging == null &&
                    c.hitsRuler(p) &&
                    !(drawsLine && c.rulerGeometry.snapFor(p) != null)) {
                  rulerGrab = c.rulerCenter - p;
                }
                if (drawsLine && rulerGrab == null) {
                  setState(() {
                    dragOrigin = p;
                    dragTip = p;
                  });
                }
                before = nodes;
              },
              onPanUpdate: (e) {
                if (navigating) return;
                if (rulerGrab != null) {
                  c.setRulerTransform(
                    world(e.localPosition) + rulerGrab!,
                    c.rulerAngle,
                  );
                  return;
                }
                if (dragOrigin != null) {
                  setState(() => dragTip = world(e.localPosition));
                  return;
                }
                final i = dragging;
                if (i != null && i < nodes.length) {
                  c.setGeometry(
                    [...nodes]
                      ..[i] = nodes[i].edit(
                        position: snapped(world(e.localPosition)),
                      ),
                    preview: true,
                  );
                }
              },
              onPanEnd: (_) {
                if (dragOrigin != null && dragTip != null) {
                  finishLine(dragOrigin!, dragTip!);
                }
                setState(() {
                  dragOrigin = dragTip = null;
                  finishDrag();
                });
              },
              onPanCancel: () => setState(() {
                dragOrigin = dragTip = null;
                finishDrag();
              }),
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: pointerDown,
                onPointerMove: pointerMove,
                onPointerUp: (e) => touches.remove(e.pointer),
                onPointerCancel: (e) => touches.remove(e.pointer),
                child: CustomPaint(painter: _preview()),
              ),
            ),
          ),
        Positioned(
          left: 8,
          right: 8,
          bottom: 8,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Material(
              elevation: 2,
              borderRadius: BorderRadius.circular(18),
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PopupMenuButton<_Tool>(
                    tooltip: strings.geoTools,
                    icon: tool == _Tool.handwriting
                        ? const Icon(Icons.architecture)
                        : _toolIcon(tool),
                    initialValue: tool,
                    onSelected: (v) => setState(() {
                      if (c.hasLassoSelection) c.clearLassoSelection();
                      c.geometryToolsActive =
                          v != _Tool.handwriting && v != _Tool.lasso;
                      tool = v == _Tool.lasso ? _Tool.handwriting : v;
                      if (v == _Tool.lasso) c.setTool(ToolType.lasso);
                      if (v == _Tool.handwriting) c.setTool(ToolType.pen);
                      dragTip = dragOrigin = null;
                      anchor = null;
                    }),
                    itemBuilder: (_) => [
                      for (final t in _Tool.values)
                        PopupMenuItem(
                          value: t,
                          child: Row(
                            children: [
                              _toolIcon(t),
                              const SizedBox(width: 12),
                              Text(switch (t) {
                                _Tool.segment => strings.geoSegment,
                                _Tool.delete => strings.libDelete,
                                _Tool.lasso => strings.geoLasso,
                                _Tool.handwriting => strings.geoInk,
                                _Tool.point => strings.geoPoint,
                                _Tool.move => strings.geoMove,
                                _Tool.line => strings.geoLine,
                                _Tool.circle => strings.geoCircle,
                                _Tool.polygon => strings.geoPolygon,
                                _Tool.parallel => strings.geoParallel,
                                _Tool.intersection => strings.geoIntersection,
                                _Tool.rename => strings.geoRename,
                              }),
                            ],
                          ),
                        ),
                    ],
                  ),
                  if (tool != _Tool.handwriting) Flexible(child: Text(hint)),
                  if (tool != _Tool.handwriting)
                    IconButton(
                      tooltip: strings.geoStyle,
                      icon: Icon(
                        Icons.format_paint_outlined,
                        color: Color(style.color),
                      ),
                      onPressed: () async {
                        final next = await chooseGeometryStyle(context, style);
                        if (mounted && next != null) {
                          setState(() => style = next);
                        }
                      },
                    ),
                  if (tool == _Tool.polygon)
                    PopupMenuButton<int>(
                      tooltip: strings.geoSides,
                      child: Text('  $sides ▾'),
                      onSelected: (v) => setState(() => sides = v),
                      itemBuilder: (_) => [
                        for (var i = 3; i <= 12; i++)
                          PopupMenuItem(value: i, child: Text('$i')),
                      ],
                    ),
                  if (tool != _Tool.handwriting)
                    IconButton(
                      tooltip: strings.geoDone,
                      icon: const Icon(Icons.check),
                      onPressed: () => setState(() {
                        c.geometryToolsActive = false;
                        tool = _Tool.handwriting;
                        anchor = null;
                      }),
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

const _icons = {
  _Tool.handwriting: Icons.edit_outlined,
  _Tool.move: Icons.open_with,
  _Tool.point: Icons.adjust,
  _Tool.line: Icons.open_in_full,
  _Tool.segment: Icons.linear_scale,
  _Tool.parallel: Icons.drag_handle,
  _Tool.circle: Icons.circle_outlined,
  _Tool.polygon: Icons.hexagon_outlined,
  _Tool.intersection: Icons.close,
  _Tool.rename: Icons.drive_file_rename_outline,
  _Tool.delete: Icons.delete_outline,
  _Tool.lasso: Icons.gesture,
};

Widget _toolIcon(_Tool tool) {
  if (!{
    _Tool.line,
    _Tool.segment,
    _Tool.intersection,
    _Tool.parallel,
  }.contains(tool)) {
    return Icon(_icons[tool]);
  }
  return Builder(
    builder: (context) => CustomPaint(
      size: const Size.square(24),
      painter: _ConstructionIcon(
        tool,
        IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );
}

class _ConstructionIcon extends CustomPainter {
  final _Tool tool;
  final Color color;
  const _ConstructionIcon(this.tool, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    const a = Offset(6, 16), b = Offset(18, 8);
    switch (tool) {
      case _Tool.line:
      case _Tool.segment:
        canvas.drawLine(
          tool == _Tool.line ? const Offset(2, 19) : a,
          tool == _Tool.line ? const Offset(22, 5) : b,
          paint,
        );
        canvas.drawCircle(a, 2.5, paint);
        canvas.drawCircle(b, 2.5, paint);
      case _Tool.intersection:
        canvas.drawLine(const Offset(2, 18), const Offset(22, 6), paint);
        canvas.drawLine(const Offset(6, 2), const Offset(18, 22), paint);
        canvas.drawCircle(const Offset(12, 12), 3, paint);
      case _Tool.parallel:
        canvas.drawLine(const Offset(3, 15), const Offset(17, 4), paint);
        canvas.drawLine(const Offset(7, 20), const Offset(21, 9), paint);
      default:
        break;
    }
  }

  @override
  bool shouldRepaint(_ConstructionIcon old) =>
      old.color != color || old.tool != tool;
}

class _LinePreview extends CustomPainter {
  final Offset start, end;
  final bool infinite;
  final Color color;
  final GeoPattern pattern;
  const _LinePreview(
    this.start,
    this.end,
    this.infinite,
    this.color,
    this.pattern,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.65)
      ..strokeWidth = 2;
    final v = end - start;
    final extension = infinite && v.distance > 0
        ? v /
              v.distance *
              (size.longestSide * 2 +
                  (size.center(Offset.zero) - start).distance)
        : Offset.zero;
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
  bool shouldRepaint(_LinePreview old) =>
      old.start != start ||
      old.end != end ||
      old.infinite != infinite ||
      old.pattern != pattern ||
      old.color != color;
}
