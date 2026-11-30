// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import '../../constants.dart';
import '../../l10n/l10n.dart';
import '../../logic/canvas_controller.dart';
import '../../models/construction.dart';
import '../canvas/geometry_visuals.dart';
import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';

/// Options of the geometry button: which object to build and how it looks.
class GeometryPopover extends StatelessWidget {
  const GeometryPopover({super.key, required this.canvas});

  final CanvasController canvas;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: canvas,
      builder: (context, _) {
        final style = canvas.geoStyle;
        final current = canvas.geoTool ?? canvas.lastGeoTool;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _Title(l10n.geoTools),
            // Pinned tools first (they are also in the geometry bar), then everything else.
            for (final group in [
              canvas.geoPinned,
              [
                for (final t in GeoTool.values)
                  if (!canvas.isGeoPinned(t)) t,
              ],
            ])
              if (group.isNotEmpty) ...[
                if (!canvas.isGeoPinned(group.first)) ...[
                  const SizedBox(height: Spacing.md),
                  _Title(l10n.geoAdvanced),
                ],
                Wrap(
                  spacing: Spacing.xs,
                  runSpacing: Spacing.xs,
                  children: [
                    for (final tool in group)
                      _ToolTile(
                        tool: tool,
                        label: geoToolLabel(l10n, tool),
                        selected: tool == current,
                        pinned: canvas.isGeoPinned(tool),
                        // Stays open: the style below usually goes with the tool just picked.
                        onTap: () => canvas.setGeoTool(tool),
                        onLongPress: () => canvas.toggleGeoPinned(tool),
                      ),
                  ],
                ),
              ],
            const SizedBox(height: Spacing.sm),
            Text(l10n.geoPinHint, style: context.text.bodySmall),
            if (current == GeoTool.polygon) ...[
              const SizedBox(height: Spacing.md),
              Row(
                children: [
                  Text(l10n.geoSides, style: context.text.bodyMedium),
                  Expanded(
                    child: Slider(
                      min: 3,
                      max: 12,
                      divisions: 9,
                      label: '${canvas.geoSides}',
                      value: canvas.geoSides.toDouble(),
                      onChanged: (v) => canvas.setGeoSides(v.round()),
                    ),
                  ),
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${canvas.geoSides}',
                      textAlign: TextAlign.end,
                      style: context.text.titleSmall,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: Spacing.lg),
            _Title(l10n.geoStyle),
            Wrap(
              spacing: Spacing.sm,
              runSpacing: Spacing.sm,
              children: [
                for (final swatch in {kAccentColor, ...kDefaultPalette})
                  _Swatch(
                    color: swatch,
                    selected: style.color == swatch.toARGB32(),
                    onTap: () => canvas.setGeoStyle(
                      GeoStyle(color: swatch.toARGB32(), pattern: style.pattern),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: Spacing.md),
            SegmentedButton<GeoPattern>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: GeoPattern.solid, label: Text(l10n.geoSolid)),
                ButtonSegment(value: GeoPattern.dashed, label: Text(l10n.geoDashed)),
                ButtonSegment(value: GeoPattern.dotted, label: Text(l10n.geoDotted)),
              ],
              selected: {style.pattern},
              onSelectionChanged: (s) => canvas.setGeoStyle(
                GeoStyle(color: style.color, pattern: s.first),
              ),
            ),
            const SizedBox(height: Spacing.sm),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: canvas.geoKeepTool,
              onChanged: canvas.setGeoKeepTool,
              title: Text(l10n.geoKeepTool),
              subtitle: Text(l10n.geoKeepToolHint),
            ),
          ],
        );
      },
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Spacing.sm),
    child: Text(text, style: context.text.titleSmall),
  );
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({
    required this.tool,
    required this.label,
    required this.selected,
    required this.pinned,
    required this.onTap,
    required this.onLongPress,
  });

  final GeoTool tool;
  final String label;
  final bool selected;
  final bool pinned;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = selected ? colors.onPrimaryContainer : colors.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: Radii.mdAll,
        child: AnimatedContainer(
          duration: Motion.fast,
          width: 84,
          padding: const EdgeInsets.symmetric(
            vertical: Spacing.sm,
            horizontal: Spacing.xs,
          ),
          decoration: BoxDecoration(
            color: selected ? colors.primaryContainer : Colors.transparent,
            borderRadius: Radii.mdAll,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconTheme.merge(
                    data: IconThemeData(color: fg, size: Sizes.toolIcon),
                    child: GeoToolIcon(tool),
                  ),
                  if (pinned)
                    Positioned(
                      right: -12,
                      top: -4,
                      child: Icon(Icons.push_pin, size: 11, color: colors.primary),
                    ),
                ],
              ),
              const SizedBox(height: Spacing.xs),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelSmall?.copyWith(color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: onTap,
    radius: Sizes.swatch * 0.7,
    child: AnimatedContainer(
      duration: Motion.fast,
      width: Sizes.swatch,
      height: Sizes.swatch,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? context.colors.primary : context.colors.outlineVariant,
          width: selected ? 3 : 1,
        ),
      ),
    ),
  );
}
