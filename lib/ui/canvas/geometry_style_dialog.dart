// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import '../../constants.dart';
import '../../l10n/l10n.dart';
import '../../models/construction.dart';

Future<GeoStyle?> chooseGeometryStyle(BuildContext context, GeoStyle initial) {
  var color = initial.color;
  var pattern = initial.pattern;
  final strings =
      Localizations.of<AppLocalizations>(context, AppLocalizations) ??
      lookupAppLocalizations(const Locale('en'));
  return showDialog<GeoStyle>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        title: Text(strings.geoStyle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                children: [
                  for (final swatch in {
                    Color(initial.color),
                    kAccentColor,
                    ...kDefaultPalette,
                  })
                    IconButton(
                      tooltip:
                          '#${swatch.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
                      onPressed: () => update(() => color = swatch.toARGB32()),
                      icon: Icon(
                        color == swatch.toARGB32()
                            ? Icons.check_circle
                            : Icons.circle,
                        color: swatch,
                      ),
                    ),
                ],
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final choice in GeoPattern.values)
                    ChoiceChip(
                      label: Text(switch (choice) {
                        GeoPattern.solid => strings.geoSolid,
                        GeoPattern.dotted => strings.geoDotted,
                        GeoPattern.dashed => strings.geoDashed,
                      }),
                      selected: pattern == choice,
                      onSelected: (_) => update(() => pattern = choice),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(ctx, GeoStyle(color: color, pattern: pattern)),
            child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
          ),
        ],
      ),
    ),
  );
}
