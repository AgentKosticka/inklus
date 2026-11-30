// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/l10n/l10n.dart';
import 'package:inklus/ui/theme/dark_page.dart';
import 'package:inklus/ui/widgets/custom_color_dialog.dart';
import 'package:inklus/ui/widgets/color_wheel_picker.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the hue is where the ring shows it, and grey does not reset it', (tester) async {
    HSVColor? picked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: ColorWheelPicker(
            initialColor: const HSVColor.fromAHSV(1, 200, 1, 1),
            size: 280,
            onColorChanged: (_) {},
            onHsvChanged: (hsv) => picked = hsv,
          ),
        ),
      ),
    ));
    final centre = tester.getCenter(find.byType(ColorWheelPicker));
    // The ring is 140 px out and about 50 px wide: its middle is 115 px from the centre.
    // Red is at the top, and hues run clockwise: 90 degrees is on the right, 180 at the bottom.
    await tester.tapAt(centre + const Offset(0, -115));
    expect(picked!.hue, closeTo(0, 1.5));
    await tester.tapAt(centre + const Offset(115, 0));
    expect(picked!.hue, closeTo(90, 1.5));
    await tester.tapAt(centre + const Offset(0, 115));
    expect(picked!.hue, closeTo(180, 1.5));
    await tester.tapAt(centre + const Offset(-115, 0));
    expect(picked!.hue, closeTo(270, 1.5));

    // Bottom-left of the square is black; the hue chosen before is kept.
    await tester.dragFrom(centre, const Offset(-70, 70));
    expect(picked!.value, lessThan(0.05));
    expect(picked!.hue, closeTo(270, 1.5));
    // Top-right of the square is the pure hue.
    await tester.dragFrom(centre, const Offset(80, -80));
    expect(picked!.saturation, greaterThan(0.95));
    expect(picked!.value, greaterThan(0.95));
    expect(picked!.hue, closeTo(270, 1.5));
  });

  test('the dark page turns lightness round exactly: no colour is clamped, and twice is back', () {
    // Sampled across the whole cube, including its corners.
    for (var r = 0; r <= 255; r += 51) {
      for (var g = 0; g <= 255; g += 51) {
        for (var b = 0; b <= 255; b += 51) {
          final ink = Color.fromARGB(255, r, g, b);
          final shown = darkInk(ink);
          expect(darkInk(shown), ink, reason: '$ink');
          // Hue and vividness survive: the gaps between the channels are unchanged.
          expect((shown.r - shown.g) * 255, closeTo((r - g).toDouble(), 1e-6));
          expect((shown.g - shown.b) * 255, closeTo((g - b).toDouble(), 1e-6));
        }
      }
    }
    expect(darkInk(const Color(0xFF000000)), const Color(0xFFFFFFFF));
    expect(darkInk(const Color(0xFFFFFFFF)), const Color(0xFF000000));
    // Pure, vivid colours are shown as they are.
    for (final vivid in const [Color(0xFFFF0000), Color(0xFF0000FF), Color(0xFFFFB300), Color(0xFF00FF80)]) {
      final shown = darkInk(vivid);
      final hi = [shown.r, shown.g, shown.b].reduce((a, b) => a > b ? a : b);
      final lo = [shown.r, shown.g, shown.b].reduce((a, b) => a < b ? a : b);
      expect((hi + lo) * 255, closeTo(255, 1e-6), reason: 'mid lightness stays mid lightness');
    }
    expect(darkInk(const Color(0xFFFF0000)), const Color(0xFFFF0000));
    expect(darkInk(const Color(0xFF1A1A1A)), const Color(0xFFE5E5E5));
  });

  testWidgets('a typed hex code is returned digit for digit, without pressing Enter', (tester) async {
    Color? result;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () async => result = await pickCustomColor(context, const Color(0xFF336699)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    for (final (text, expected) in const [
      ('#12AB34', Color(0xFF12AB34)),
      ('fe0102', Color(0xFFFE0102)),
      ('#010203', Color(0xFF010203)),
      ('#FFB300', Color(0xFFFFB300)),
    ]) {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Use'));
      await tester.pumpAndSettle();
      expect(result, expected, reason: text);
    }
    // Half-typed text changes nothing; the colour the dialog opened with is returned.
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '#12A');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Use'));
    await tester.pumpAndSettle();
    expect(result, const Color(0xFF336699));
  });
}
