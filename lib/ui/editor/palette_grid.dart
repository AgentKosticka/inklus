// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/canvas_controller.dart';
import '../canvas/geometry_visuals.dart';
import '../theme/dark_page.dart';
import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';
import '../widgets/custom_color_dialog.dart';

/// The user's palette, the same wherever a colour is chosen: for pens, text, fills and geometry.
///
/// It starts as the default colours and becomes personal. The "+" swatch picks any colour; press
/// and hold a swatch to pin it or change it; and a colour that keeps being used takes the place of
/// an unpinned one that is not ([CanvasController.palette]). Colours are shown as the page draws
/// them, so on a dark page black ink appears light.
class PaletteGrid extends StatelessWidget {
  const PaletteGrid({
    super.key,
    required this.canvas,
    required this.onPick,
    this.selected,
  });

  final CanvasController canvas;

  /// ARGB of the colour in use, shown as selected (and shown first if it is not in the palette).
  final int? selected;
  final ValueChanged<Color> onPick;

  Future<void> _custom(BuildContext context, {int? replacing}) async {
    final initial = Color(replacing ?? selected ?? canvas.palette.first);
    final picked = await pickCustomColor(context, initial);
    if (picked == null) return;
    final color = picked.toARGB32() | 0xFF000000;
    if (replacing != null) canvas.replacePaletteColor(replacing, color);
    onPick(Color(color));
  }

  Future<void> _menu(BuildContext context, Offset at, int color) async {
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
    final pinned = canvas.isPaletteColorPinned(color);
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        overlay.globalToLocal(at) & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        item(
          'pin',
          pinned ? Icons.push_pin : Icons.push_pin_outlined,
          pinned ? l10n.geoColorUnpin : l10n.geoColorPin,
        ),
        item('change', Icons.colorize_outlined, l10n.geoColorChange),
      ],
    );
    if (!context.mounted) return;
    if (action == 'pin') canvas.togglePaletteColorPinned(color);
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
              for (final color in {
                if (selected != null && !canvas.palette.contains(selected)) selected!,
                ...canvas.palette,
              })
                PaletteSwatch(
                  color: Color(color),
                  selected: selected == color,
                  pinned: canvas.isPaletteColorPinned(color),
                  label: l10n.colorSemantics(_hex(color)),
                  onTap: () => onPick(Color(color)),
                  onLongPress: canvas.palette.contains(color)
                      ? (at) {
                          HapticFeedback.mediumImpact();
                          _menu(context, at, color);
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
        ],
      ),
    );
  }
}

String _hex(int color) => color.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase();

/// One colour of the palette.
class PaletteSwatch extends StatelessWidget {
  const PaletteSwatch({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
    required this.label,
    this.pinned = false,
    this.onLongPress,
  });

  final Color color;
  final bool selected;
  final bool pinned;
  final String label;
  final VoidCallback onTap;

  /// Called with the global position of the press.
  final ValueChanged<Offset>? onLongPress;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    child: Tooltip(
      message: '#${_hex(color.toARGB32())}',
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
    ),
  );
}
