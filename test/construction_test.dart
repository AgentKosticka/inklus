// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/geometry_labels.dart';
import 'package:inklus/logic/ruler.dart';
import 'package:inklus/models/construction.dart';
import 'package:inklus/models/page.dart';

void main() {
  test('a parallel and its named intersection follow their parent points after reload', () {
    final page = Page.blank();
    page.geometry = const [
      Construction(GeoKind.point, position: Offset.zero),
      Construction(GeoKind.point, position: Offset(2, 0)),
      Construction(GeoKind.point, position: Offset(0, 3)),
      Construction(GeoKind.line, a: 0, b: 1),
      Construction(GeoKind.parallel, a: 3, b: 2),
      Construction(GeoKind.line, a: 1, b: 2),
      Construction(GeoKind.intersection, a: 4, b: 5, label: 'X'),
    ];
    final nodes = Page.fromJson(page.toJson()).geometry;
    expect(nodes.last.label, 'X');
    expect(resolveGeometry(nodes).last!.p, const Offset(0, 3));
    nodes[2] = nodes[2].edit(position: const Offset(2, 4));
    expect(resolveGeometry(nodes).last!.p, const Offset(2, 4));
    nodes[1] = nodes[1].edit(position: Offset.zero);
    expect(resolveGeometry(nodes).last, isNull);
  });

  test('tap selects one crossing, trims bound intersections and survive serialization', () {
    final nodes = [
      const Construction(GeoKind.point),
      const Construction(GeoKind.point,position:Offset(5,0)),
      const Construction(GeoKind.point,position:Offset(2,0)),
      const Construction(GeoKind.line,a:0,b:2),
      const Construction(GeoKind.circle,a:0,b:1),
    ];
    var figs = resolveGeometry(nodes);
    expect(crossingAt(figs,const Offset(-5.1,0),1)?.point, const Offset(-5,0));
    expect(crossingsOf(figs,3,4), hasLength(2));
    // Cutting beyond the crossing keeps it: the line now ends where it was cut.
    nodes[3] = trimExtension(nodes[3],figs[3]!,const Offset(-8,0))!;
    figs = resolveGeometry(nodes);
    expect(crossingsOf(figs,3,4), hasLength(2));
    expect(figs[3]!.distance(const Offset(-20,0)), 12);
    expect(trimExtension(nodes[3],figs[3]!,const Offset(-9,0)), isNull, reason: 'nothing left out there');
    // Cutting again nearer the points shortens it further, and survives a save.
    nodes[3] = trimExtension(nodes[3],figs[3]!,const Offset(-3,0))!;
    nodes[3] = Construction.fromJson(nodes[3].toJson());
    figs = resolveGeometry(nodes);
    expect(figs[3]!.lo, -1.5);
    expect(crossingAt(figs,const Offset(-5,0),1),isNull);
    expect(crossingsOf(figs,3,4).single.point, const Offset(5,0));
    nodes[3] = trimExtension(nodes[3],figs[3]!,const Offset(3,0))!;
    expect(crossingsOf(resolveGeometry(nodes),3,4),isEmpty);
    expect(resolveGeometry(nodes)[3]!.distance(const Offset(5,0)),2);
    // An eraser takes what its whole tip covers, but never the part between the points.
    final wide = trimExtension(nodes[3],resolveGeometry(nodes)[3]!,const Offset(2.5,0),reach: 4)!;
    expect(wide.cutEnd, 1);
    expect(trimExtension(nodes[3],resolveGeometry(nodes)[3]!,const Offset(1,0)), isNull);
  });

  test('both circle crossings resolve, disappear and merge at tangency', () {
    const circle = GeoFigure(GeoKind.circle, Offset.zero, Offset(5, 0));
    const other = GeoFigure(GeoKind.circle, Offset(6, 0), Offset(5, 0));
    expect(intersection(circle, other, 1), const Offset(3, 4));
    expect(intersection(circle, other, -1), const Offset(3, -4));
    const tangent = GeoFigure(GeoKind.line, Offset(0, 5), Offset(1, 0));
    expect(intersection(tangent, circle, 1), const Offset(0, 5));
    expect(intersection(circle, circle, 1), isNull);
  });

  test('advanced constructions resolve to the textbook figures and follow their points', () {
    const nodes = [
      Construction(GeoKind.point, position: Offset(0, 0)), // 0 A
      Construction(GeoKind.point, position: Offset(8, 0)), // 1 B
      Construction(GeoKind.point, position: Offset(0, 6)), // 2 C
      Construction(GeoKind.line, a: 0, b: 1), // 3 AB
      Construction(GeoKind.midpoint, a: 0, b: 1), // 4
      Construction(GeoKind.perpendicular, a: 3, b: 2), // 5 through C
      Construction(GeoKind.bisector, a: 0, b: 1), // 6
      Construction(GeoKind.angleBisector, a: 1, b: 0, c: 2, trimStart: true), // 7 at A
      Construction(GeoKind.circle3, a: 0, b: 1, c: 2), // 8
      Construction(GeoKind.semicircle, a: 0, b: 1), // 9
      Construction(GeoKind.angle, a: 1, b: 0, c: 2), // 10 right angle at A
      Construction(GeoKind.reflect, a: 2, b: 3), // 11 C mirrored in AB
      Construction(GeoKind.rotate, a: 1, b: 0, turn: 90), // 12 B turned about A
      Construction(GeoKind.translate, a: 2, b: 0, c: 1), // 13 C moved by AB
      Construction(GeoKind.dilate, a: 1, b: 0, turn: 0.5), // 14
      Construction(GeoKind.compass, a: 0, b: 2, c: 1), // 15 radius AC around B
      Construction(GeoKind.arc, a: 0, b: 1, c: 2), // 16 around A from B towards C
      Construction(GeoKind.arc3, a: 0, b: 1, c: 2), // 17
      Construction(GeoKind.vector, a: 0, b: 1), // 18
      Construction(GeoKind.reflect, a: 1, b: 2), // 19 B mirrored in point C
    ];
    final f = resolveGeometry(nodes);
    expect(f.every((x) => x != null), isTrue);
    expect(f[4]!.p, const Offset(4, 0));
    expect(f[5]!.line, isTrue);
    expect(f[5]!.p, const Offset(0, 6));
    expect(f[5]!.v.dx.abs(), lessThan(1e-9));
    expect(f[6]!.p, const Offset(4, 0));
    expect(f[6]!.v.dx.abs(), lessThan(1e-9));
    expect((f[7]!.v.dx - f[7]!.v.dy).abs(), lessThan(1e-9), reason: 'halves the right angle');
    expect(f[7]!.boundedStart, isTrue);
    expect(f[8]!.kind, GeoKind.circle);
    expect((f[8]!.p - const Offset(4, 3)).distance, lessThan(1e-9));
    expect(f[8]!.v.distance, closeTo(5, 1e-9));
    expect(f[9]!.arc, isTrue);
    expect(f[9]!.distance(const Offset(4, -4)), closeTo(0, 1e-9));
    expect(f[9]!.distance(const Offset(4, 4)), greaterThan(3), reason: 'only one half is drawn');
    expect(angleDegrees(f[10]!), closeTo(90, 1e-9));
    expect((f[11]!.p - const Offset(0, -6)).distance, lessThan(1e-9));
    expect((f[12]!.p - const Offset(0, -8)).distance, lessThan(1e-9), reason: 'anticlockwise on screen is up');
    expect(f[13]!.p, const Offset(8, 6));
    expect(f[14]!.p, const Offset(4, 0));
    expect(f[15]!.p, const Offset(8, 0));
    expect(f[15]!.v.distance, closeTo(6, 1e-9));
    expect(f[16]!.sweep, closeTo(-3 * pi / 2, 1e-9), reason: 'the long way round, anticlockwise');
    expect(f[17]!.distance(const Offset(8, 0)), closeTo(0, 1e-9));
    expect(f[18]!.kind, GeoKind.segment);
    expect(f[19]!.p, const Offset(-8, 12));
    expect(nodes[11].isPoint && nodes[13].isPoint && !nodes[8].isPoint, isTrue);

    // Everything survives a save, and dies with a parent.
    final reloaded = [for (final n in nodes) Construction.fromJson(n.toJson())];
    final again = resolveGeometry(reloaded);
    for (var i = 0; i < f.length; i++) {
      expect(again[i]!.p, f[i]!.p);
      expect(again[i]!.sweep, f[i]!.sweep);
    }
    final withoutC = deleteConstructions(nodes, {2});
    expect(withoutC.map((n) => n.kind), isNot(contains(GeoKind.circle3)));
    expect(withoutC.map((n) => n.kind), contains(GeoKind.midpoint));
    expect(resolveGeometry(withoutC).every((x) => x != null), isTrue);
    expect(copyConstructions(nodes, {8}), hasLength(4));
  });

  test('tangents touch the circle, and a point inside has none', () {
    const nodes = [
      Construction(GeoKind.point), // centre
      Construction(GeoKind.circle, a: 0, radius: 3),
      Construction(GeoKind.point, position: Offset(5, 0)),
      Construction(GeoKind.tangent, a: 2, b: 1),
      Construction(GeoKind.tangent, a: 2, b: 1, branch: -1),
      Construction(GeoKind.point, position: Offset(1, 0)),
      Construction(GeoKind.tangent, a: 5, b: 1),
      Construction(GeoKind.reflect, a: 2, b: 1), // inversion
    ];
    final f = resolveGeometry(nodes);
    for (final i in [3, 4]) {
      expect(f[i]!.distance(Offset.zero), closeTo(3, 1e-9));
      expect(f[i]!.v.distance, closeTo(4, 1e-9), reason: '3-4-5');
    }
    expect((f[3]!.v - f[4]!.v).distance, greaterThan(1));
    expect(f[6], isNull);
    expect((f[7]!.p - const Offset(1.8, 0)).distance, lessThan(1e-9));
  });

  test('labels carry measurements in ruler centimetres and degrees', () {
    const nodes = [
      Construction(GeoKind.point, label: 'A'),
      Construction(GeoKind.point, position: Offset(2.5 * kWorldUnitsPerCm, 0), label: 'B'),
      Construction(GeoKind.point, position: Offset(0, 100), label: 'C'),
      Construction(GeoKind.segment, a: 0, b: 1, measure: true),
      Construction(GeoKind.segment, a: 0, b: 2, label: 'q', measure: true),
      Construction(GeoKind.circle, a: 0, radius: 4 * kWorldUnitsPerCm, measure: true),
      Construction(GeoKind.angle, a: 1, b: 0, c: 2, label: 'α'),
      Construction(GeoKind.segment, a: 1, b: 2),
    ];
    final f = resolveGeometry(nodes);
    String text(int i) => geometryLabelText(nodes[i], f[i]!);
    expect(text(0), 'A');
    expect(text(3), '2.5 cm');
    expect(text(4), startsWith('q = '));
    expect(text(5), 'r = 4 cm');
    expect(text(6), 'α', reason: 'a right angle is shown by its mark, not a number');
    final sharp = [...nodes]..[2] = nodes[2].edit(position: const Offset(100, 100));
    expect(geometryLabelText(sharp[6], resolveGeometry(sharp)[6]!), 'α = 45°');
    expect(text(7), '');
  });
}
