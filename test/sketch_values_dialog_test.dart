// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/l10n/l10n.dart';
import 'package:inklus/logic/ruler.dart';
import 'package:inklus/logic/sketch_to_geometry.dart';
import 'package:inklus/models/construction.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/ui/editor/sketch_values_dialog.dart';
import 'package:material_ui/material_ui.dart';

Stroke _line(Offset a, Offset b, int id) => Stroke(
  id: 's$id',
  points: [
    for (var i = 0; i <= 20; i++)
      StrokePoint(a.dx + (b.dx - a.dx) * i / 20, a.dy + (b.dy - a.dy) * i / 20 + sin(i) * 1.5, 0.5),
  ],
  tool: ToolType.pen,
  colorValue: 0xFF000000,
  size: 2,
);

void main() {
  testWidgets('sides and corners of the sketch are tapped to give the values that are missing', (tester) async {
    const a = Offset(0, 300), b = Offset(400, 300), c = Offset(120, 0);
    final shape = analyseSketch([_line(a, b, 0), _line(b, c, 1), _line(c, a, 2)])!;
    expect(shape.isTriangle, isTrue);
    SketchOutcome build(Map<int, double?> lengths, Map<int, double?> angles, bool guess) =>
        buildSketchGeometry(shape, guess: guess, givenLengths: lengths, givenAngles: angles);

    SketchOutcome? result;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () async {
                // Two sides were "read": that leaves the angle between them open.
                final first = build({0: 5 * kWorldUnitsPerCm, 1: 4 * kWorldUnitsPerCm}, const {}, false);
                result = await completeSketchValues(
                  context: context,
                  shape: shape,
                  first: first,
                  build: (l, g, guess) => build({0: 5 * kWorldUnitsPerCm, 1: 4 * kWorldUnitsPerCm, ...l}, g, guess),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Complete the triangle'), findsOneWidget);
    expect(find.text('5 cm'), findsOneWidget);
    expect(find.text('4 cm'), findsOneWidget);
    expect(find.text('? cm'), findsOneWidget);
    expect(find.text('?°'), findsNWidgets(3));
    final buildButton = find.widgetWithText(FilledButton, 'Build');
    expect(tester.widget<FilledButton>(buildButton).onPressed, isNull, reason: 'not settled yet');

    // Give the third side on the figure.
    await tester.tap(find.text('? cm'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '3');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('3 cm'), findsOneWidget);
    expect(find.text('These measurements fix the triangle.'), findsOneWidget);

    // A value that cannot be true is said so, and can be taken away again.
    await tester.tap(find.text('3 cm'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '30');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('No triangle has these measurements.'), findsOneWidget);
    expect(tester.widget<FilledButton>(buildButton).onPressed, isNull);
    await tester.tap(find.text('30 cm'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '3');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.tap(buildButton);
    await tester.pumpAndSettle();
    final sides = [
      for (final (i, f) in resolveGeometry(result!.geometry).indexed)
        if (result!.geometry[i].kind == GeoKind.segment) f!.v.distance / kWorldUnitsPerCm,
    ]..sort();
    expect(sides[0], closeTo(3, 1e-6));
    expect(sides[1], closeTo(4, 1e-6));
    expect(sides[2], closeTo(5, 1e-6));
  });
}
