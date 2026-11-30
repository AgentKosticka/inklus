// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui';

import '../models/construction.dart';
import '../models/function_graph.dart';

/// Include each defining object once, even when two edges share an endpoint.
/// A derived point can serve as an attachment when grouping a lasso selection.
Set<int> definingGeometry(
  List<Construction> nodes,
  Iterable<int> selected, {
  bool stopAtPoints = false,
}) {
  final result = selected.toSet();
  for (var i = nodes.length - 1; i >= 0; i--) {
    if (result.contains(i) && !(stopAtPoints && nodes[i].isPoint)) {
      result.addAll(nodes[i].parents.where((p) => p >= 0 && p < i));
    }
  }
  return result;
}

Set<int> geometryGroupMembers(List<Construction> nodes, Iterable<String> ids) {
  final locks = ids.toSet();
  return {
    for (var i = 0; i < nodes.length; i++)
      if (nodes[i].locks.any(locks.contains)) i,
  };
}

/// Applies one similarity transform to the defining controls. Shared controls and
/// derived attachments can drive other locked figures without detaching them.
List<Construction> transformConstructions(
  List<Construction> source,
  Set<int> selected,
  Offset Function(Offset) map,
  double scale,
) {
  if (selected.isEmpty || !scale.isFinite || scale <= 0) return source;
  final controls = definingGeometry(source, selected);
  final next = [...source];
  for (final i in controls) {
    final n = source[i];
    if (n.kind == GeoKind.point) next[i] = n.edit(position: map(n.position));
    if (n.hasFixedRadius && scale != 1) {
      next[i] = n.edit(radius: n.radius * scale);
    }
    if (n.kind == GeoKind.graph && n.graph != null) {
      // A graph stays upright: its centre follows the transform and its box grows with it.
      final spec = n.graph!;
      final size = Size(
        math.max(GraphSpec.minSize.width, spec.size.width * scale),
        math.max(GraphSpec.minSize.height, spec.size.height * scale),
      );
      final centre = map(n.position + spec.size.center(Offset.zero));
      next[i] = n.edit(
        position: centre - size.center(Offset.zero),
        graph: size == spec.size ? spec : spec.copyWith(size: size),
      );
    }
  }
  return _followLocks(source, next, controls, map);
}

/// A numeric radius edit can move a locked figure attached at an intersection.
List<Construction> resizeConstructionCircle(
  List<Construction> source,
  int index,
  double radius,
) {
  final circle = source[index];
  if (!circle.hasFixedRadius || radius <= 0 || !radius.isFinite) return source;
  if (circle.locks.isNotEmpty) {
    final centre = resolveGeometry(source)[index]?.p;
    if (centre == null) return source;
    final factor = radius / circle.radius;
    return transformConstructions(
      source,
      geometryGroupMembers(source, circle.locks),
      (p) => centre + (p - centre) * factor,
      factor,
    );
  }
  final next = [...source]..[index] = circle.edit(radius: radius);
  return _followLocks(source, next, {
    index,
  }, (p) => p * (radius / circle.radius));
}

List<Construction> _followLocks(
  List<Construction> source,
  List<Construction> next,
  Set<int> controls,
  Offset Function(Offset) map,
) {
  final groups = <String, Set<int>>{};
  for (var i = 0; i < source.length; i++) {
    for (final id in source[i].locks) {
      (groups[id] ??= {}).add(i);
    }
  }
  if (groups.isEmpty) return next;
  final original = resolveGeometry(source);
  var resolved = resolveGeometry(next);
  final pending = groups.values.toList();
  final expected = <int, Offset>{};
  final driven = {...controls};
  // A group moved in one pass may drive a joint on an earlier group in the next.
  // Each group is processed at most once. Conflicting attachments reject the move.
  var progressed = true;
  while (progressed && pending.isNotEmpty) {
    progressed = false;
    for (final members in [...pending]) {
      final anchors = <(Offset, Offset)>[];
      for (final i in members) {
        final n = source[i];
        if (!n.isPoint) continue;
        final external = n.parents.any((p) => !members.contains(p));
        if (!driven.contains(i) && !external) continue;
        final from = original[i]?.p, to = resolved[i]?.p;
        if ((from == null) != (to == null)) return source;
        if (from != null && to != null) anchors.add((from, to));
      }
      if (!members.any(driven.contains) &&
          !anchors.any((pair) => (pair.$2 - pair.$1).distance > 1e-8)) {
        continue;
      }
      pending.remove(members);
      progressed = true;
      if (anchors.isEmpty) continue;
      final (origin, destination) = anchors.first;
      // Two distinct joints determine rotation and uniform scale. With one
      // external joint the figure follows its displacement without turning.
      var axis = Offset.zero, newAxis = Offset.zero;
      for (final (from, to) in anchors.skip(1)) {
        final v = from - origin;
        if (v.distanceSquared > axis.distanceSquared) {
          axis = v;
          newAxis = to - destination;
        }
      }
      final directlyMoved = members.any(controls.contains);
      final double a, b;
      if (axis.distanceSquared > 1e-16) {
        a = dot(axis, newAxis) / axis.distanceSquared;
        b = cross(axis, newAxis) / axis.distanceSquared;
      } else {
        final unit = directlyMoved
            ? map(const Offset(1, 0)) - map(Offset.zero)
            : const Offset(1, 0);
        a = unit.dx;
        b = unit.dy;
      }
      final factor = Offset(a, b).distance;
      if (!factor.isFinite || factor < 1e-9) return source;
      Offset follow(Offset p) {
        final v = p - origin;
        return destination + Offset(a * v.dx - b * v.dy, b * v.dx + a * v.dy);
      }

      for (final i in members) {
        final n = source[i];
        if (n.isPoint && original[i] != null) {
          final p = follow(original[i]!.p);
          final previous = expected[i];
          if (previous != null && (previous - p).distance > 1e-6) return source;
          expected[i] = p;
          if (n.kind == GeoKind.point && !driven.contains(i)) {
            next[i] = n.edit(position: p);
          }
        }
        if (n.hasFixedRadius) {
          final radius = n.radius * factor;
          if (driven.contains(i) && (next[i].radius - radius).abs() > 1e-6) {
            return source;
          }
          next[i] = n.edit(radius: radius);
        }
      }
      driven.addAll(members);
      resolved = resolveGeometry(next);
    }
  }
  for (final e in expected.entries) {
    final p = resolved[e.key]?.p;
    if (p == null || (p - e.value).distance > 1e-6) return source;
  }
  return next;
}
