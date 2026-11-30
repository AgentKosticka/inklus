// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dark page: lightness is inverted while hues are kept (blue ink stays blue). The range is
/// compressed a little so the paper becomes a soft charcoal instead of pure black and black ink an
/// off-white, which is easier on the eyes at night.
///
/// It only changes how a page is shown. Stored colours, exports and shared files stay as written.
const ColorFilter kDarkPageFilter = ColorFilter.matrix(<double>[
  0.488, -1.216, -0.122, 0, 247, //
  -0.362, -0.366, -0.122, 0, 247, //
  -0.362, -1.216, 0.728, 0, 247, //
  0, 0, 0, 1, 0, //
]);

const _m = [
  [0.488, -1.216, -0.122],
  [-0.362, -0.366, -0.122],
  [-0.362, -1.216, 0.728],
];
const _offset = 247.0;

/// The colour a dark page shows for ink stored as [stored] (what [kDarkPageFilter] does).
Color darkPageShows(Color stored) {
  final c = [stored.r * 255, stored.g * 255, stored.b * 255];
  int channel(List<double> row) =>
      (row[0] * c[0] + row[1] * c[1] + row[2] * c[2] + _offset).round().clamp(0, 255);
  return Color.fromARGB((stored.a * 255).round(), channel(_m[0]), channel(_m[1]), channel(_m[2]));
}

/// The ink colour to store so that a dark page shows [shown], or the nearest colour it can show:
/// the page compresses lightness (its paper is never pure black, its lightest ink never pure
/// white), so the most vivid colours have no exact ink.
Color darkPageStores(Color shown) {
  final want = [shown.r * 255, shown.g * 255, shown.b * 255];
  // The filter is three linear equations, so there is one exact ink: use it when it is a real
  // colour.
  double det(List<List<double>> a) =>
      a[0][0] * (a[1][1] * a[2][2] - a[1][2] * a[2][1]) -
      a[0][1] * (a[1][0] * a[2][2] - a[1][2] * a[2][0]) +
      a[0][2] * (a[1][0] * a[2][1] - a[1][1] * a[2][0]);
  final whole = det(_m);
  final ink = [
    for (var column = 0; column < 3; column++)
      det([
            for (var r = 0; r < 3; r++)
              [for (var k = 0; k < 3; k++) k == column ? want[r] - _offset : _m[r][k]],
          ]) /
          whole,
  ];
  final real = ink.every((c) => c > -0.5 && c < 255.5);
  for (var k = 0; k < 3; k++) {
    ink[k] = ink[k].clamp(0.0, 255.0);
  }
  // Otherwise: the nearest the page can show, by least squares within the range of real inks
  // (projected gradient descent from the clamped exact answer).
  for (var step = 0; !real && step < 600; step++) {
    final miss = [
      for (var r = 0; r < 3; r++)
        _m[r][0] * ink[0] + _m[r][1] * ink[1] + _m[r][2] * ink[2] + _offset - want[r],
    ];
    for (var k = 0; k < 3; k++) {
      final slope = _m[0][k] * miss[0] + _m[1][k] * miss[1] + _m[2][k] * miss[2];
      ink[k] = (ink[k] - 0.3 * slope).clamp(0.0, 255.0);
    }
  }
  return Color.fromARGB(
    (shown.a * 255).round(),
    ink[0].round(),
    ink[1].round(),
    ink[2].round(),
  );
}

/// Whether pages are shown dark. They follow the app theme (dark theme, dark page) unless the user
/// picked the opposite from the editor menu; picking what the theme does anyway goes back to
/// following it.
abstract final class DarkPage {
  static const _pref = 'night_writing_mode';

  /// The user's explicit choice, or null to follow the theme.
  static final ValueNotifier<bool?> choice = ValueNotifier(null);

  static Future<void> load() async {
    try {
      choice.value = (await SharedPreferences.getInstance()).getBool(_pref);
    } catch (_) {}
  }

  static bool of(BuildContext context) =>
      choice.value ?? Theme.of(context).brightness == Brightness.dark;

  static Future<void> toggle(BuildContext context) async {
    final themed = Theme.of(context).brightness == Brightness.dark;
    final next = !of(context);
    choice.value = next == themed ? null : next;
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = choice.value;
      if (value == null) {
        await prefs.remove(_pref);
      } else {
        await prefs.setBool(_pref, value);
      }
    } catch (_) {}
  }
}

/// Shows [child] (a page thumbnail) the way the editor shows the page itself.
class DarkPageFilter extends StatelessWidget {
  const DarkPageFilter({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool?>(
    valueListenable: DarkPage.choice,
    child: child,
    builder: (context, _, child) => DarkPage.of(context)
        ? ColorFiltered(colorFilter: kDarkPageFilter, child: child)
        : child!,
  );
}
