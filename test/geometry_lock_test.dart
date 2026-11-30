// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/geometry_transform.dart';
import 'package:inklus/models/construction.dart';

void main() {
  test('one external midpoint carries a locked triangle without moving the other support', () {
    const lock = ['triangle'];
    const nodes = [
      Construction(GeoKind.point, position: Offset(-40, 0)),
      Construction(GeoKind.point, position: Offset(40, 0)),
      Construction(GeoKind.midpoint, a: 0, b: 1, locks: lock),
      Construction(GeoKind.point, position: Offset(30, 0), locks: lock),
      Construction(GeoKind.point, position: Offset(0, 40), locks: lock),
      Construction(GeoKind.segment, a: 2, b: 3, locks: lock),
      Construction(GeoKind.segment, a: 3, b: 4, locks: lock),
      Construction(GeoKind.segment, a: 4, b: 2, locks: lock),
    ];
    final moved = transformConstructions(
      nodes,
      {0},
      (p) => p + const Offset(16, 20),
      1,
    );
    expect(moved[1], same(nodes[1]));
    final figures = resolveGeometry(moved);
    expect(figures[2]!.p, const Offset(8, 10));
    expect(figures[3]!.p, const Offset(38, 10));
    expect(figures[4]!.p, const Offset(8, 50));
    expect(figures[6]!.v.distance, 50);
  });

  test('two external joints rotate and scale a locked figure and its fixed radius together', () {
    const lock = ['triangle'];
    const nodes = [
      Construction(GeoKind.point, position: Offset(-10, 0)),
      Construction(GeoKind.point, position: Offset(10, 0)),
      Construction(GeoKind.point, position: Offset(30, 0)),
      Construction(GeoKind.midpoint, a: 0, b: 1, locks: lock),
      Construction(GeoKind.midpoint, a: 1, b: 2, locks: lock),
      Construction(GeoKind.point, position: Offset(0, 10), locks: lock),
      Construction(GeoKind.circle, a: 5, radius: 4, locks: lock),
    ];
    final moved = transformConstructions(
      nodes,
      {2},
      (p) => p + const Offset(-40, 80),
      1,
    );
    final figures = resolveGeometry(moved);
    expect(figures[3]!.p, Offset.zero);
    expect(figures[4]!.p, const Offset(0, 40));
    expect(figures[5]!.p, const Offset(-20, 0));
    expect(moved[6].radius, 8);
  });

  test('a shared joint carries a chain of locked figures without applying the delta twice', () {
    const nodes = [
      Construction(GeoKind.point, locks: ['c']),
      Construction(GeoKind.point, position: Offset(10, 0), locks: ['b', 'c']),
      Construction(GeoKind.point, position: Offset(20, 0), locks: ['a', 'b']),
      Construction(GeoKind.point, position: Offset(30, 0), locks: ['a']),
      Construction(GeoKind.point, position: Offset(60, 0)),
      Construction(GeoKind.segment, a: 3, b: 4),
    ];
    const delta = Offset(12, -6);
    final result = transformConstructions(nodes, {5}, (p) => p + delta, 1);
    for (var i = 0; i < 5; i++) {
      expect(result[i].position, nodes[i].position + delta);
    }
    final copy = copyConstructions(nodes, {5});
    expect(
      copy.first.locks,
      isEmpty,
      reason: 'an attached figure outside the copy stays independent',
    );
  });

  test(
    'an incompatible third attachment keeps the previous valid construction',
    () {
      const lock = ['triangle'];
      const nodes = [
        Construction(GeoKind.point),
        Construction(GeoKind.point, position: Offset(40, 0)),
        Construction(GeoKind.point, position: Offset(0, 40)),
        Construction(GeoKind.midpoint, a: 0, b: 1, locks: lock),
        Construction(GeoKind.midpoint, a: 0, b: 2, locks: lock),
        Construction(GeoKind.midpoint, a: 1, b: 2, locks: lock),
      ];
      expect(
        transformConstructions(nodes, {0}, (p) => p + const Offset(10, 0), 1),
        same(nodes),
      );
    },
  );
}
