// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../logic/canvas_controller.dart';
import '../../models/construction.dart';
import '../canvas/geometry_visuals.dart';
import '../theme/dark_page.dart';
import 'anchored_popover.dart';
import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';
import '../widgets/custom_color_dialog.dart';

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
            // How pinning works, said where the tools are: it is not something to discover.
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.md,
                vertical: Spacing.sm,
              ),
              decoration: BoxDecoration(
                color: context.colors.primaryContainer.withValues(alpha: 0.45),
                borderRadius: Radii.mdAll,
              ),
              child: Row(
                children: [
                  Icon(Icons.touch_app_outlined, size: 18, color: context.colors.primary),
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: Text(l10n.geoPinHint, style: context.text.bodySmall),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Spacing.md),
            // Pinned tools first (they are the geometry bar), then everything else.
            for (final group in [
              canvas.geoPinned,
              [
                for (final t in GeoTool.values)
                  if (!canvas.isGeoPinned(t)) t,
              ],
            ])
              if (group.isNotEmpty) ...[
                _Title(
                  canvas.isGeoPinned(group.first) ? l10n.geoPinnedTools : l10n.geoAdvanced,
                  icon: canvas.isGeoPinned(group.first) ? Icons.push_pin : null,
                ),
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
                        onLongPress: () {
                          HapticFeedback.mediumImpact();
                          canvas.toggleGeoPinned(tool);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: Spacing.md),
              ],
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
            const SizedBox(height: Spacing.sm),
            _Title(l10n.geoStyle),
            GeometryStylePicker(canvas: canvas, style: style, onChanged: canvas.setGeoStyle),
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
  const _Title(this.text, {this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Spacing.sm),
    child: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: context.colors.primary),
          const SizedBox(width: Spacing.xs),
        ],
        Text(text, style: context.text.titleSmall),
      ],
    ),
  );
}

/// Restyles the objects at [indices] from a small popover next to them. The page shows every
/// choice at once, and the whole visit to the popover is one undo step.
Future<void> editGeometryStyle({
  required BuildContext context,
  required CanvasController canvas,
  required Set<int> indices,
  BuildContext? anchorContext,
  Rect? anchorRect,
}) async {
  final before = canvas.page.geometry;
  if (indices.isEmpty || indices.any((i) => i < 0 || i >= before.length)) return;
  var style = before[indices.first].style;
  var applied = before;
  await showAnchoredPopover<void>(
    context: context,
    anchorContext: anchorContext,
    anchorRect: anchorRect,
    width: 300,
    builder: (_) => StatefulBuilder(
      builder: (context, refresh) => GeometryStylePicker(
        canvas: canvas,
        style: style,
        onChanged: (next) {
          // Something else changed the construction meanwhile: leave it alone.
          if (!identical(canvas.page.geometry, applied)) return;
          refresh(() => style = next);
          applied = [
            for (var i = 0; i < before.length; i++)
              indices.contains(i) ? before[i].edit(style: next) : before[i],
          ];
          canvas.setGeometry(applied, preview: true);
        },
      ),
    ),
  );
  if (!identical(applied, before) && identical(canvas.page.geometry, applied)) {
    canvas.setGeometry(applied, before: before);
  }
}

/// Colour and line pattern of constructions. Used in the toolbox, behind the colour dot of the
/// geometry bar, and for restyling objects.
///
/// The colours are the user's own palette ([CanvasController.geoPalette]): press and hold a
/// swatch to pin it or change it, and the last swatch picks any colour.
class GeometryStylePicker extends StatelessWidget {
  const GeometryStylePicker({
    super.key,
    required this.canvas,
    required this.style,
    required this.onChanged,
  });

  final CanvasController canvas;
  final GeoStyle style;
  final ValueChanged<GeoStyle> onChanged;

  Future<void> _custom(BuildContext context, {int? replacing}) async {
    final picked = await pickCustomColor(context, Color(replacing ?? style.color));
    if (picked == null) return;
    final color = picked.toARGB32() | 0xFF000000;
    if (replacing != null) canvas.replaceGeoColor(replacing, color);
    onChanged(GeoStyle(color: color, pattern: style.pattern));
  }

  Future<void> _swatchMenu(BuildContext context, Offset at, int color) async {
    final l10n = geometryStrings(context);
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    PopupMenuItem<String> item(String value, IconData icon, String label) => PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: Spacing.md),
          Text(label),
        ],
      ),
    );
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        overlay.globalToLocal(at) & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        item(
          'pin',
          canvas.isGeoColorPinned(color) ? Icons.push_pin : Icons.push_pin_outlined,
          canvas.isGeoColorPinned(color) ? l10n.geoColorUnpin : l10n.geoColorPin,
        ),
        item('change', Icons.colorize_outlined, l10n.geoColorChange),
      ],
    );
    if (!context.mounted) return;
    if (action == 'pin') canvas.toggleGeoColorPinned(color);
    if (action == 'change') await _custom(context, replacing: color);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = geometryStrings(context);
    return ListenableBuilder(
      listenable: canvas,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: Spacing.sm,
            runSpacing: Spacing.sm,
            children: [
              // A colour in use that is not in the palette (yet) is shown first.
              for (final color in {
                if (!canvas.geoPalette.contains(style.color)) style.color,
                ...canvas.geoPalette,
              })
                _Swatch(
                  color: Color(color),
                  selected: style.color == color,
                  pinned: canvas.isGeoColorPinned(color),
                  onTap: () => onChanged(GeoStyle(color: color, pattern: style.pattern)),
                  onLongPress: canvas.geoPalette.contains(color)
                      ? (at) {
                          HapticFeedback.mediumImpact();
                          _swatchMenu(context, at, color);
                        }
                      : null,
                ),
              Tooltip(
                message: l10n.geoColorCustom,
                child: InkResponse(
                  onTap: () => _custom(context),
                  radius: Sizes.swatch * 0.7,
                  child: Container(
                    width: Sizes.swatch,
                    height: Sizes.swatch,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: context.colors.outline),
                    ),
                    child: Icon(Icons.add, size: 18, color: context.colors.onSurfaceVariant),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.xs),
          Text(l10n.geoColorHint, style: context.text.bodySmall),
          const SizedBox(height: Spacing.md),
          SegmentedButton<GeoPattern>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: GeoPattern.solid, label: Text(l10n.geoSolid)),
              ButtonSegment(value: GeoPattern.dashed, label: Text(l10n.geoDashed)),
              ButtonSegment(value: GeoPattern.dotted, label: Text(l10n.geoDotted)),
            ],
            selected: {style.pattern},
            onSelectionChanged: (s) =>
                onChanged(GeoStyle(color: style.color, pattern: s.first)),
          ),
        ],
      ),
    );
  }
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
    this.pinned = false,
    this.onLongPress,
  });

  final Color color;
  final bool selected;
  final bool pinned;
  final VoidCallback onTap;

  /// Called with the global position of the press.
  final ValueChanged<Offset>? onLongPress;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
    child: GestureDetector(
      onLongPressStart: onLongPress == null ? null : (d) => onLongPress!(d.globalPosition),
      child: InkResponse(
      onTap: onTap,
      radius: Sizes.swatch * 0.7,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
      AnimatedContainer(
        duration: Motion.fast,
        width: Sizes.swatch,
        height: Sizes.swatch,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? context.colors.primary : context.colors.outlineVariant,
            width: selected ? 2.5 : 1,
          ),
        ),
        // Shown as it will look on the page: on a dark page black ink is drawn light.
        child: DarkPageFilter(
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
      ),
          if (pinned)
            Positioned(
              right: -3,
              top: -4,
              child: Icon(Icons.push_pin, size: 12, color: context.colors.primary),
            ),
        ],
      ),
      ),
    ),
  );
}
