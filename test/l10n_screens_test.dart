// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/l10n/l10n.dart';
import 'package:inklus/ui/create_notebook_screen.dart';
import 'package:inklus/ui/marketplace_screen.dart';

/// The screens are followed by the language: Spanish text remains.
void main() {
  Widget app(Locale locale, Widget home) => MaterialApp(
        locale: locale,
        localizationsDelegates: kLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      );

  testWidgets('create notebook in English and Spanish', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const Locale('en'), const CreateNotebookScreen(notebookCount: 2)));
    await tester.pump();
    expect(find.text('New notebook'), findsOneWidget);
    expect(find.text('Your image'), findsOneWidget);
    expect(find.text('Notebook 2'), findsOneWidget);
    expect(find.text('Nuevo cuaderno'), findsNothing);

    await tester.pumpWidget(app(const Locale('es'), const CreateNotebookScreen(notebookCount: 2)));
    await tester.pump();
    expect(find.text('Nuevo cuaderno'), findsOneWidget);
    expect(find.text('Tu imagen'), findsOneWidget);
  });

  testWidgets('market place in English', (tester) async {
    await tester.pumpWidget(app(const Locale('en'), const MarketplaceScreen()));
    await tester.pump();
    expect(find.text('Discover and customize'), findsOneWidget);
    expect(find.text('Descubre y personaliza'), findsNothing);
  });

  testWidgets('create notebook with system text at 200% unbailed', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(2), size: Size(1200, 1600)),
      child: app(const Locale('es'), const CreateNotebookScreen(notebookCount: 1)),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
