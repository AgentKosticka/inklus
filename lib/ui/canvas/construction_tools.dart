// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import '../../logic/canvas_controller.dart';
import '../../l10n/l10n.dart';

import 'package:flutter/gestures.dart' show DragStartBehavior;

import '../../models/construction.dart';

enum _Tool {
  handwriting,
  point,
  move,
  line,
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
  Offset? rulerGrab;
  List<Construction>? before;
  AppLocalizations get strings =>
      Localizations.of<AppLocalizations>(context, AppLocalizations) ??
      lookupAppLocalizations(const Locale('en'));
  CanvasController get c => widget.controller;
  List<Construction> get nodes => c.page.geometry;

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
      final distance = f.distance(p);
      if (distance <= radius) {
        best = i;
        radius = distance;
      }
    }
    return best;
  }

  String nextName() {
    final used = nodes.map((n) => n.label).toSet();
    for (var i = 0; ; i++) {
      final letter = String.fromCharCode(65 + i % 26);
      final name = i < 26 ? letter : '$letter${i ~/ 26}';
      if (!used.contains(name)) return name;
    }
  }

  int pointAt(Offset p) {
    final existing = hit(p, (f) => f.point);
    if (existing != null) return existing;
    final index = nodes.length;
    c.setGeometry([
      ...nodes,
      Construction(GeoKind.point, position: snapped(p), label: nextName()),
    ]);
    return index;
  }

  Future<void> tap(Offset p) async {
    if (tool == _Tool.rename) {
      final i = hit(p, (f) => f.point);
      if (i == null) return;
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
      return;
    }
    if (tool == _Tool.point) {
      pointAt(p);
      return;
    }
    if (tool == _Tool.move) return;
    final a = first;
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
    var branch = 1;
    if (kind == GeoKind.intersection) {
      final figs = resolveGeometry(nodes);
      if (figs[a] == null || figs[index] == null) return;
      final plus = intersection(figs[a]!, figs[index]!, 1);
      final minus = intersection(figs[a]!, figs[index]!, -1);
      if (plus == null || minus == null) {
        setState(() => anchor = null);
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(strings.geoUndefined)));
        return;
      }
      if ((minus - p).distance < (plus - p).distance) branch = -1;
    }
    c.setGeometry([
      ...nodes,
      Construction(
        kind,
        a: a,
        b: index,
        sides: sides,
        branch: branch,
        label: kind == GeoKind.intersection ? nextName() : '',
      ),
    ]);
    setState(() => anchor = null);
  }

  void finishDrag() {
    if (before != null && !identical(before, nodes)) {
      c.setGeometry(nodes, before: before);
    }
    rulerGrab = null;
    before = null;
    dragging = null;
  }

  @override
  Widget build(BuildContext context) {
    final hint = switch (tool) {
      _Tool.handwriting => strings.geoTools,
      _Tool.point => strings.geoPlacePoint,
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
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onTapUp: (e) => tap(world(e.localPosition)),
              onPanStart: (e) {
                final p = world(e.localPosition);
                dragging = tool == _Tool.move
                    ? hit(p, (f) => f.kind == GeoKind.point)
                    : null;
                if (dragging == null && c.hitsRuler(p)) {
                  rulerGrab = c.rulerCenter - p;
                }
                before = nodes;
              },
              onPanUpdate: (e) {
                if (rulerGrab != null) {
                  c.setRulerTransform(
                    world(e.localPosition) + rulerGrab!,
                    c.rulerAngle,
                  );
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
              onPanEnd: (_) => finishDrag(),
              onPanCancel: finishDrag,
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
                    icon: const Icon(Icons.architecture),
                    initialValue: tool,
                    onSelected: (v) => setState(() {
                      tool = v;
                      anchor = null;
                    }),
                    itemBuilder: (_) => [
                      for (final t in _Tool.values)
                        PopupMenuItem(
                          value: t,
                          child: Text(switch (t) {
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
                        ),
                    ],
                  ),
                  if (tool != _Tool.handwriting) Flexible(child: Text(hint)),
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
