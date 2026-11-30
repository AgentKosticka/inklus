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
