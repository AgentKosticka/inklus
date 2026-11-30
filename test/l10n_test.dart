// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/app.dart' show resolveAppLocale;
import 'package:inklus/l10n/app_localizations.dart';

/// Check every locale against the English message keys and placeholders.
void main() {
  const locales = ['es', 'pt', 'fr', 'de'];

  Map<String, dynamic> arb(String locale) =>
      jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
          as Map<String, dynamic>;

  Set<String> keys(Map<String, dynamic> m) =>
      m.keys.where((k) => !k.startsWith('@')).toSet();

  Set<String> placeholders(String text) =>
      RegExp(r'\{(\w+)[,}]').allMatches(text).map((m) => m.group(1)!).toSet();

  final source = arb('en');

  for (final locale in locales) {
    final tr = arb(locale);

    test('$locale has exactly the English message keys', () {
      expect(keys(tr), keys(source));
    });

    test('$locale: preserves message placeholders', () {
      for (final k in keys(source)) {
        expect(placeholders(tr[k] as String), placeholders(source[k] as String),
            reason: '$locale/$k');
      }
    });

    test('$locale: No empty translation', () {
      for (final k in keys(source)) {
        expect((tr[k] as String).trim(), isNotEmpty, reason: '$locale/$k');
      }
    });
  }

  group('system language', () {
    const supported = AppLocalizations.supportedLocales;
    test('respect first translated and regional languages', () {
      expect(resolveAppLocale([const Locale('pt', 'BR')], supported).languageCode, 'pt');
      expect(resolveAppLocale([const Locale('ja'), const Locale('fr')], supported).languageCode, 'fr');
    });
    test('without translation fall into English (not German)', () {
      expect(resolveAppLocale([const Locale('ja')], supported), const Locale('en'));
      expect(resolveAppLocale(null, supported), const Locale('en'));
    });
  });
}
