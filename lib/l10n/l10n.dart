// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

/// Delegates of the app. Do not use `kLocalizationsDelegates`: gen-l10n still generates
/// `flutter_localizations`and from Flutter 3.50 they do not serve the widgets of `material_ui`
/// (they were out without text from Material).
const List<LocalizationsDelegate<dynamic>> kLocalizationsDelegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

/// shortcuts to translated texts: `context.l10n.settingsTitle`.
extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
