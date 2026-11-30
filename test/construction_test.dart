// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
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
    nodes[3] = trimExtension(nodes[3],figs[3]!,const Offset(-8,0))!;
    nodes[3] = Construction.fromJson(nodes[3].toJson());
    figs = resolveGeometry(nodes);
    expect(crossingAt(figs,const Offset(-5,0),1),isNull);
    expect(crossingsOf(figs,3,4).single.point, const Offset(5,0));
    nodes[3] = trimExtension(nodes[3],figs[3]!,const Offset(7,0))!;
    expect(crossingsOf(resolveGeometry(nodes),3,4),isEmpty);
    expect(resolveGeometry(nodes)[3]!.distance(const Offset(5,0)),3);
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
}
