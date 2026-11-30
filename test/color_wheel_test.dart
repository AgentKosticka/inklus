// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/ui/theme/dark_page.dart';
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

  test('a colour picked for a dark page is stored as the ink that the page shows that way', () {
    double off(Color a, Color b) =>
        [(a.r - b.r).abs(), (a.g - b.g).abs(), (a.b - b.b).abs()].reduce((x, y) => x > y ? x : y) * 255;
    // Whatever the page can show comes back exactly: every look is reproduced by the ink found.
    for (final ink in const [
      Color(0xFF1A1A1A),
      Color(0xFFB3261E),
      Color(0xFF1C7ED6),
      Color(0xFF37B24D),
      Color(0xFFF5A623),
      Color(0xFF7048E8),
      Color(0xFFFFFFFF),
      Color(0xFF000000),
    ]) {
      // Compared by look: where the page clips a channel, two inks can look the same.
      final look = darkPageShows(ink);
      expect(off(darkPageShows(darkPageStores(look)), look), lessThan(3), reason: '$ink');
    }
    // Ordinary colours picked on the wheel appear as picked, or very nearly.
    for (final wanted in const [
      Color(0xFFE57373),
      Color(0xFF81C784),
      Color(0xFF64B5F6),
      Color(0xFFE0E0E0),
      Color(0xFFBA68C8),
      Color(0xFF9E9E9E),
    ]) {
      expect(off(darkPageShows(darkPageStores(wanted)), wanted), lessThan(12), reason: '$wanted');
    }
    // A colour too vivid for the page gets the nearest it can show, never something unrelated.
    const vivid = Color(0xFFFFB300);
    final nearest = darkPageShows(darkPageStores(vivid));
    expect(nearest.r, greaterThan(nearest.b), reason: 'still a warm colour');
    expect(off(nearest, vivid), lessThan(110));
  });
}
