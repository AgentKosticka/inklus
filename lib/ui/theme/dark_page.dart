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
