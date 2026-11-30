# Translating Inklus

Inklus follows the system language and falls back to English. It supports English, Spanish, Portuguese, French, and German.

To correct a translation, edit the message value in `lib/l10n/app_<locale>.arb`. Keep the key, placeholder names, and ICU plural syntax intact. Translation issues should include the key and proposed wording.

For a new language, copy `app_en.arb`, change `@@locale`, and translate the values. Add the locale to the catalog checks in `test/l10n_test.dart`. Use the English catalog for placeholder metadata.

For new interface text, add the English message and its translations, then use the generated getter through `context.l10n`. Run `flutter gen-l10n` and `flutter test test/l10n_test.dart`. Check narrow screens for overflow. Keep stored notebook titles and layer names compatible with existing files.
