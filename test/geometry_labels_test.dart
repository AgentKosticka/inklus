// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/geometry_labels.dart';
import 'package:inklus/models/construction.dart';

void main() {
  const size = Size(12, 20);

  Rect labelOf(List<Construction> nodes, int i) {
    final spots = layoutGeometryLabels(nodes, resolveGeometry(nodes), [
      for (final n in nodes) n.label.isEmpty ? null : size,
    ]);
    return spots[i]! & size;
  }

  bool crossed(Rect r, Offset a, Offset b) {
    // Sample the segment densely: enough for a 12 x 20 box.
    for (var t = 0.0; t <= 1; t += 0.001) {
      if (r.contains(Offset.lerp(a, b, t)!)) return true;
    }
    return false;
  }

  test('a lone point keeps its name up and to the right', () {
    final label = labelOf(const [Construction(GeoKind.point, label: 'A')], 0);
    expect(label.left, greaterThan(0));
    expect(label.bottom, lessThan(0));
  });

  test('the name leaves the corner a line runs through and returns when it is gone', () {
    // A line from A rising to the upper right would cut straight through the default spot.
    const nodes = [
      Construction(GeoKind.point, label: 'A'),
      Construction(GeoKind.point, position: Offset(100, -100), label: 'B'),
      Construction(GeoKind.line, a: 0, b: 1),
    ];
    final label = labelOf(nodes, 0);
    expect(crossed(label, const Offset(-300, 300), const Offset(300, -300)), isFalse);
    expect(label, isNot(labelOf(nodes.sublist(0, 2), 0)));
    expect(labelOf(deleteConstructions(nodes, {2}), 0), labelOf(nodes.sublist(0, 2), 0));
  });

  test('names avoid each other, circles and every line of a busy vertex', () {
    const nodes = [
      Construction(GeoKind.point, label: 'A'),
      Construction(GeoKind.point, position: Offset(100, 0), label: 'B'),
      Construction(GeoKind.point, position: Offset(0, -100), label: 'C'),
      Construction(GeoKind.point, position: Offset(80, -80), label: 'D'),
      Construction(GeoKind.segment, a: 0, b: 1),
      Construction(GeoKind.segment, a: 0, b: 2),
      Construction(GeoKind.segment, a: 0, b: 3, label: 'd'),
      Construction(GeoKind.circle, a: 0, radius: 30, label: 'k'),
    ];
    final figures = resolveGeometry(nodes);
    final rects = [
      for (var i = 0; i < nodes.length; i++)
        if (nodes[i].label.isNotEmpty) labelOf(nodes, i),
    ];
    for (final r in rects) {
      expect(crossed(r, Offset.zero, const Offset(100, 0)), isFalse);
      expect(crossed(r, Offset.zero, const Offset(0, -100)), isFalse);
      expect(crossed(r, Offset.zero, const Offset(80, -80)), isFalse);
      for (final other in rects) {
        if (!identical(r, other)) expect(r.overlaps(other), isFalse);
      }
    }
    // The circle's name sits just outside the circle, the segment's beside the segment.
    final k = labelOf(nodes, 7);
    expect((k.center - figures[0]!.p).distance, greaterThan(30));
    expect((k.center - figures[0]!.p).distance, lessThan(60));
    expect(figures[6]!.distance(labelOf(nodes, 6).center), lessThan(24));
  });

  test('unresolved and unnamed objects get no label', () {
    const nodes = [
      Construction(GeoKind.point, label: 'A'),
      Construction(GeoKind.segment, a: 0, b: 5, label: 'x'),
      Construction(GeoKind.point, position: Offset(5, 5)),
    ];
    final spots = layoutGeometryLabels(nodes, resolveGeometry(nodes), const [size, size, null]);
    expect(spots[0], isNotNull);
    expect(spots[1], isNull);
    expect(spots[2], isNull);
  });
}
