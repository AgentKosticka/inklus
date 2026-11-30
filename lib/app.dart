// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import 'l10n/l10n.dart';

import 'services/low_power_mode.dart';
import 'theme_controller.dart';
import 'ui/theme/app_theme.dart';
import 'ui/theme/dark_page.dart';
import 'ui/notebook_library.dart';
import 'ui/onboarding_screen.dart';

/// Widget root of Inklus.
///
/// It holds clear and dark theme. The user can alternate from system configuration or from a manual
/// toggle.
class InklusApp extends StatefulWidget {
  /// For tests only: sets the language (null = that of the system).
  const InklusApp({super.key, this.locale});

  final Locale? locale;

  @override
  State<InklusApp> createState() => _InklusAppState();
}

class _InklusAppState extends State<InklusApp> {
  bool _showOnboarding = true;

  @override
  void initState() {
    super.initState();
    _checkOnboarding();
    ThemeModeController.load();
    DarkPage.load();
    LowPowerMode.load();
  }

  Future<void> _checkOnboarding() async {
    final shouldShow = await OnboardingScreen.shouldShow();
    if (mounted) setState(() => _showOnboarding = shouldShow);
  }


  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeModeController.mode,
      builder: (context, themeMode, _) => MaterialApp(
      title: 'Inklus',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      localizationsDelegates: kLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // Without `locale`:: Following the system's language and if there are no translation,
      // English.
      locale: widget.locale,
      localeListResolutionCallback: resolveAppLocale,
      home: _showOnboarding
          ? OnboardingScreen(
              onDone: () => setState(() => _showOnboarding = false),
            )
          : const NotebookLibraryScreen(),
      ),
    );
  }
}

/// First preferred system language Inklus translates (es, pt, fr, de) and if none, English (without
/// this it would fall into first list: German).
Locale resolveAppLocale(List<Locale>? preferred, Iterable<Locale> supported) {
  for (final p in preferred ?? const <Locale>[]) {
    for (final s in supported) {
      if (s.languageCode == p.languageCode) return s;
    }
  }
  return const Locale('en');
}
