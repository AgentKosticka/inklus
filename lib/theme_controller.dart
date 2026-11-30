// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App theme (clear / dark / system), shared by all screens and ** remembered ** intersession.A
class ThemeModeController {
  ThemeModeController._();

  static const _pref = 'theme_mode';

  /// Current mode. `InklusApp` He hears him to rebuild his MaterialApp.
  static final ValueNotifier<ThemeMode> mode = ValueNotifier(ThemeMode.system);

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_pref);
      mode.value = ThemeMode.values.firstWhere(
        (m) => m.name == saved,
        orElse: () => ThemeMode.system,
      );
    } catch (_) {}
  }

  static Future<void> set(ThemeMode value) async {
    mode.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_pref, value.name);
    } catch (_) {}
  }

  /// light middlelight ↔ dark from what you see now (if the mode was "system," the opposite of
  /// today's shine).
  static Future<void> toggle(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return set(dark ? ThemeMode.light : ThemeMode.dark);
  }
}
