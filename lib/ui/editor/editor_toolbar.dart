// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import '../../constants.dart';
import '../../logic/canvas_controller.dart';
import '../../logic/pen_presets.dart';
import '../../models/stroke.dart';
import '../theme/dark_page.dart';
import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';
import '../widgets/controller_selector.dart';
import '../widgets/custom_color_dialog.dart';
import 'anchored_popover.dart';
import '../../models/function_graph.dart';
import 'function_graph_dialogs.dart';
import 'geometry_popover.dart';
import 'tool_popovers.dart';
import 'tool_glyphs.dart';
import 'tool_visuals.dart';
import '../../l10n/l10n.dart';
import '../widgets/dialogs.dart';

/// Unique top bar of the editor (replaced with the lateral rail and lower bar): leave all the rest
/// of the screen to the canvas.
///
/// ``` [←] Title · Page 2/5 | ✎ ✎ ✎  ▌  ⌫  ◌  T  🖼  📏  ⋯ | ↶ ↷  ▯ ☰  ☁ ⋮ ```
///
/// Touch a tool and play it again and again and open up its options with an anchor (color,
/// thickness, mode).
class EditorToolbar extends StatelessWidget {
  const EditorToolbar({
    super.key,
    required this.canvas,
    required this.presets,
    required this.onBack,
    required this.onInsertImage,
    required this.onTemplates,
    this.onInsertSticker,
    required this.pagesOpen,
    required this.onTogglePages,
    required this.layersOpen,
    required this.onToggleLayers,
    required this.trailing,
  });

  final CanvasController canvas;
  final PenPresetsController presets;
  final VoidCallback onBack;
  final VoidCallback onInsertImage;
  final VoidCallback onTemplates;

  /// Null hides the entry: only installs that still hold stickers from an earlier version have any.
  final VoidCallback? onInsertSticker;
  final bool pagesOpen;
  final VoidCallback onTogglePages;
  final bool layersOpen;
  final VoidCallback onToggleLayers;

  /// The actions on the right (recording, menu) that the screen builds.
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    // Float and rounded bar onto the desk (and not a fringes attached to the edge): let the blade
    // be breathed and read as a separate tool. A very large system text: the bar clings (high set
    // at 48 dp) and the canvas and other screens follow the complete scale.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.sm,
        Spacing.xs,
        Spacing.sm,
        Spacing.xs,
      ),
      child: Material(
        color: context.inklus.toolbar,
        elevation: Elevations.raised,
        shadowColor: context.inklus.shadow,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.xlAll,
          side: BorderSide(color: context.inklus.toolbarBorder),
        ),
        child: Container(
          height: Sizes.editorToolbar,
          padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
          child: ListenableBuilder(
            listenable: Listenable.merge([
              canvas.toolContextNotifier,
              canvas.bottomBarContextNotifier,
              presets,
            ]),
            builder: (context, _) => Row(
              children: [
                IconButton(
                  tooltip: context.l10n.tbBackToLibrary,
                  icon: const Icon(Icons.arrow_back),
                  onPressed: onBack,
                ),
                // No note name here: the bar is for tools. Only paged notes show where you are.
                _PageIndicator(canvas: canvas),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: _tools(context)),
                  ),
                ),
                const _Divider(),
                _UndoRedo(canvas: canvas),
                _ToolbarButton(
                  icon: Icons.view_sidebar_outlined,
                  label: pagesOpen
                      ? context.l10n.tbHidePages
                      : context.l10n.tbPages,
                  selected: pagesOpen,
                  onTap: onTogglePages,
                ),
                _ToolbarButton(
                  icon: layersOpen ? Icons.layers : Icons.layers_outlined,
                  label: layersOpen
                      ? context.l10n.tbHideLayers
                      : context.l10n.tbLayers,
                  selected: layersOpen,
                  onTap: onToggleLayers,
                ),
                ...trailing,
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }

  List<Widget> _tools(BuildContext context) {
    final tool = canvas.tool;
    return [
      _penSlot(context, PenPresetsController.penSlot, tool),
      _penSlot(context, PenPresetsController.highlighterSlot, tool),
      _toolWithOptions(
        context,
        ToolType.eraser,
        (c) => EraserPopover(canvas: canvas),
      ),
      _ToolbarButton(
        icon: ToolVisuals.icon(ToolType.lasso),
        glyph: ToolType.lasso,
        label: ToolVisuals.label(context, ToolType.lasso),
        selected: tool == ToolType.lasso && !canvas.overlayToolActive,
        onTap: () => canvas.setTool(ToolType.lasso),
      ),
      // Saved colours and thicknesses for the pen in hand: one touch to use, a second touch on
      // the one in use to change what is saved there.
      const _Divider(),
      for (var i = 0; i < kToolbarColors.length; i++)
        _ColorPreset(index: i, canvas: canvas, presets: presets),
      const SizedBox(width: Spacing.xs),
      for (var i = 0; i < presets.thicknessPresets.length; i++)
        _ThicknessPreset(index: i, canvas: canvas, presets: presets),
      const _Divider(),
      _toolWithOptions(
        context,
        ToolType.text,
        (c) => ColorPopover(canvas: canvas, presets: presets),
      ),
      _ToolbarButton(
        icon: Icons.add_photo_alternate_outlined,
        label: context.l10n.tbInsertImage,
        onTap: onInsertImage,
      ),
      _ToolbarButton(
        icon: canvas.rulerEnabled && canvas.rulerType == RulerType.protractor
            ? Icons.architecture
            : Icons.straighten,
        label: !canvas.rulerEnabled
            ? context.l10n.tbRuler
            : canvas.rulerType == RulerType.straight
            ? context.l10n.tbRulerNext
            : context.l10n.tbProtractorNext,
        selected: canvas.rulerEnabled,
        onTap: canvas.cycleRuler,
      ),
      _geometryButton(context),
      _functionsButton(context),
      _MoreToolsButton(
        canvas: canvas,
        presets: presets,
        onTemplates: onTemplates,
        onInsertSticker: onInsertSticker,
      ),
    ];
  }

  /// Favorite pen Slot / Highlights.
  Widget _penSlot(BuildContext context, int slot, ToolType currentTool) {
    final preset = presets.presetAt(slot);
    final showing =
        presets.isShowing(slot, currentTool) && !canvas.overlayToolActive;
    return Builder(
      builder: (anchor) => _ToolbarButton(
        icon: ToolVisuals.icon(preset.tool),
        glyph: preset.tool,
        label: slot == PenPresetsController.highlighterSlot
            ? context.l10n.popHighlighter
            : ToolVisuals.label(context, preset.tool),
        selected: showing,
        inkColor: preset.color,
        inkSize: preset.size,
        onTap: () {
          if (showing) {
            showAnchoredPopover<void>(
              context: context,
              anchorContext: anchor,
              builder: (_) => PenPopover(canvas: canvas, presets: presets),
            );
          } else {
            presets.activate(slot, canvas);
          }
        },
      ),
    );
  }

  /// Geometry: the first touch opens the geometry bar with the last construction tool, the second
  /// opens the toolbox, like every other tool with options. While the bar is only standing by
  /// (the pen is back in hand), the button closes it.
  Widget _geometryButton(BuildContext context) {
    final selected = canvas.geoBarOpen;
    return Builder(
      builder: (anchor) => _ToolbarButton(
        icon: Icons.polyline_outlined,
        label: context.l10n.geoTools,
        selected: selected,
        onTap: () {
          if (selected && canvas.geometryToolsActive) {
            showAnchoredPopover<void>(
              context: context,
              anchorContext: anchor,
              width: 388,
              builder: (_) => GeometryPopover(canvas: canvas),
            );
          } else if (selected) {
            // The bar is up but the pen has the page: the button puts the bar away.
            canvas.closeGeometry();
          } else {
            canvas.setGeoTool(canvas.lastGeoTool);
          }
        },
      ),
    );
  }

  /// Functions: works like the geometry button. The first touch opens the functions bar ready to
  /// place a graph, the second opens the toolbox, and while the pen has the page it closes the bar.
  Widget _functionsButton(BuildContext context) {
    final selected = canvas.graphBarOpen;
    return Builder(
      builder: (anchor) => _ToolbarButton(
        icon: Icons.functions,
        label: context.l10n.fnTools,
        selected: selected,
        onTap: () {
          if (selected && canvas.functionToolsActive) {
            showAnchoredPopover<void>(
              context: context,
              anchorContext: anchor,
              width: 340,
              builder: (_) => FunctionsPopover(canvas: canvas),
            );
          } else if (selected) {
            canvas.closeFunctions();
          } else {
            canvas.setGraphTool(GraphTool.create);
          }
        },
      ),
    );
  }

  /// Tool that, if already activated, opens its popover by touching it.
  Widget _toolWithOptions(
    BuildContext context,
    ToolType type,
    WidgetBuilder popover,
  ) {
    final selected = canvas.tool == type && !canvas.overlayToolActive;
    return Builder(
      builder: (anchor) => _ToolbarButton(
        icon: ToolVisuals.icon(type),
        glyph: type,
        label: ToolVisuals.label(context, type),
        selected: selected,
        onTap: () {
          if (selected) {
            showAnchoredPopover<void>(
              context: context,
              anchorContext: anchor,
              builder: popover,
            );
          } else {
            canvas.setTool(type);
          }
        },
      ),
    );
  }
}

/// "More tools": move, fill, magnify, templates.
class _MoreToolsButton extends StatelessWidget {
  const _MoreToolsButton({
    required this.canvas,
    required this.presets,
    required this.onTemplates,
    required this.onInsertSticker,
  });

  final CanvasController canvas;
  final PenPresetsController presets;
  final VoidCallback onTemplates;
  final VoidCallback? onInsertSticker;

  @override
  Widget build(BuildContext context) {
    final extraSelected =
        !canvas.overlayToolActive &&
        (canvas.tool == ToolType.select ||
        canvas.tool == ToolType.bucket ||
        canvas.tool == ToolType.tape ||
        canvas.laserMode ||
        canvas.magnifierEnabled);
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: Icon(ToolVisuals.icon(ToolType.select)),
          onPressed: () => canvas.setTool(ToolType.select),
          child: Text(context.l10n.tbMoveSelect),
        ),
        MenuItemButton(
          leadingIcon: Icon(ToolVisuals.icon(ToolType.bucket)),
          onPressed: () => canvas.setTool(ToolType.bucket),
          child: Text(context.l10n.tbFill),
        ),
        MenuItemButton(
          leadingIcon: Icon(ToolVisuals.icon(ToolType.tape)),
          onPressed: () {
            canvas.setTool(ToolType.tape);
            showSnack(context, context.l10n.tapeHint);
          },
          child: Text(context.l10n.toolTape),
        ),
        MenuItemButton(
          leadingIcon: Icon(
            canvas.magnifierEnabled ? Icons.search_off : Icons.search,
          ),
          onPressed: canvas.toggleMagnifier,
          child: Text(
            canvas.magnifierEnabled
                ? context.l10n.tbHideMagnifier
                : context.l10n.tbMagnifier,
          ),
        ),
        MenuItemButton(
          leadingIcon: Icon(
            canvas.laserMode ? Icons.flashlight_off : Icons.flashlight_on,
          ),
          onPressed: canvas.toggleLaser,
          child: Text(
            canvas.laserMode ? context.l10n.tbLaserOff : context.l10n.tbLaser,
          ),
        ),
        if (onInsertSticker != null)
          MenuItemButton(
          leadingIcon: const Icon(Icons.emoji_emotions_outlined),
          onPressed: onInsertSticker,
          child: Text(context.l10n.tbInsertSticker),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.dashboard_customize_outlined),
          onPressed: onTemplates,
          child: Text(context.l10n.tbPageTemplate),
        ),
      ],
      builder: (context, menu, _) => _ToolbarButton(
        icon: Icons.more_horiz,
        label: context.l10n.tbMoreTools,
        selected: extraSelected,
        onTap: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}

/// "Page 2 of 5" for notes made of sheets. An endless page has no page number to show.
class _PageIndicator extends StatelessWidget {
  const _PageIndicator({required this.canvas});

  final CanvasController canvas;

  @override
  Widget build(BuildContext context) =>
      ControllerSelector<CanvasController, (bool, int, int)>(
        listenable: canvas,
        selector: (c) => (c.page.template.isFinite, c.pageIndex, c.pageCount),
        builder: (context, state) => !state.$1
            ? const _Divider()
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
                    child: Text(
                      context.l10n.tbPageOf(state.$2 + 1, state.$3),
                      style: context.text.labelLarge?.copyWith(
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const _Divider(),
                ],
              ),
      );
}

class _UndoRedo extends StatelessWidget {
  const _UndoRedo({required this.canvas});

  final CanvasController canvas;

  @override
  Widget build(BuildContext context) =>
      ControllerSelector<CanvasController, (bool, bool)>(
        listenable: canvas,
        selector: (c) => (c.canUndo, c.canRedo),
        builder: (context, state) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: context.l10n.tbUndo,
              icon: const Icon(Icons.undo),
              onPressed: state.$1 ? canvas.undo : null,
            ),
            IconButton(
              tooltip: context.l10n.tbRedo,
              icon: const Icon(Icons.redo),
              onPressed: state.$2 ? canvas.redo : null,
            ),
          ],
        ),
      );
}

/// Bar Button: icon with tonal background while activated and for pens a bar with ink color.
class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.inkColor,
    this.inkSize,
    this.glyph,
  });

  /// Tool whose hand-drawn icon replaces [icon] where one exists (lasso, eraser).
  final ToolType? glyph;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final Color? inkColor;

  /// Threshold of the strap: The ink indicator grows with it (3 ″ 7 dp).
  final double? inkSize;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final fg = selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.xxs),
          child: InkWell(
            onTap: onTap,
            borderRadius: Radii.mdAll,
            child: AnimatedContainer(
              duration: Motion.fast,
              width: Sizes.minTouch,
              height: Sizes.minTouch,
              decoration: BoxDecoration(
                color: selected ? scheme.primaryContainer : Colors.transparent,
                borderRadius: Radii.mdAll,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (glyph case final tool?)
                    ToolGlyph(tool, size: Sizes.toolIcon, color: fg)
                  else
                    Icon(icon, size: Sizes.toolIcon, color: fg),
                  if (inkColor != null)
                    Positioned(
                      bottom: 3,
                      child: Container(
                        width: 20,
                        height: (inkSize == null ? 4.0 : 2.0 + inkSize! * 0.35)
                            .clamp(3.0, 7.0),
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.all(
                            Radius.circular(Radii.pill),
                          ),
                          border: Border.all(
                            color: scheme.outlineVariant,
                            width: 0.5,
                          ),
                        ),
                        // The ink as the page shows it (light on a dark page).
                        child: DarkPageFilter(child: ColoredBox(color: inkColor!)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of the saved colours in the toolbar.
class _ColorPreset extends StatelessWidget {
  const _ColorPreset({required this.index, required this.canvas, required this.presets});

  final int index;
  final CanvasController canvas;
  final PenPresetsController presets;

  @override
  Widget build(BuildContext context) {
    final color = Color(canvas.palette[index]);
    final inUse = presets.isColorInUse(index, canvas) && !canvas.overlayToolActive;
    final hex = color.toARGB32().toRadixString(16).substring(2).toUpperCase();
    Future<void> edit() async {
      final picked = await pickCustomColor(context, color);
      if (picked != null && context.mounted) presets.setColorPreset(index, picked, canvas);
    }

    void select() {
      if (inUse) {
        edit();
      } else {
        presets.applyColor(index, canvas);
      }
    }

    return Semantics(
      button: true,
      selected: inUse,
      label: context.l10n.colorSemantics(hex),
      onTap: select,
      onLongPress: edit,
      onLongPressHint: context.l10n.geoColorChange,
      excludeSemantics: true,
      child: Tooltip(
        message: '#$hex · ${context.l10n.geoColorChange}',
        triggerMode: TooltipTriggerMode.manual,
        child: InkResponse(
          radius: 22,
          onTap: select,
          onLongPress: edit,
          child: SizedBox(
            width: 36,
            height: Sizes.minTouch,
            child: Center(
              child: AnimatedContainer(
                duration: Motion.fast,
                width: inUse ? 28 : 24,
                height: inUse ? 28 : 24,
                padding: EdgeInsets.all(inUse ? 3 : 0),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: inUse ? context.colors.primary : context.colors.outlineVariant,
                    width: inUse ? 2 : 1,
                  ),
                ),
                // The ink as the page shows it (light on a dark page).
                child: DarkPageFilter(
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of the saved thicknesses in the toolbar, drawn as a line of that weight.
class _ThicknessPreset extends StatelessWidget {
  const _ThicknessPreset({required this.index, required this.canvas, required this.presets});

  final int index;
  final CanvasController canvas;
  final PenPresetsController presets;

  @override
  Widget build(BuildContext context) {
    final fraction = presets.thicknessPresets[index];
    final inUse = presets.isThicknessInUse(index, canvas) && !canvas.overlayToolActive;
    final scheme = context.colors;
    final label = '${context.l10n.popThickness} ${index + 1}';
    return Builder(
      builder: (anchor) => Semantics(
        button: true,
        selected: inUse,
        label: label,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: InkWell(
            borderRadius: Radii.mdAll,
            onTap: () {
              if (inUse) {
                showAnchoredPopover<void>(
                  context: context,
                  anchorContext: anchor,
                  width: 300,
                  builder: (_) => ListenableBuilder(
                    listenable: Listenable.merge([canvas, presets]),
                    builder: (context, _) {
                      final (min, max) = canvas.sizeRange;
                      final value = presets.thicknessPresets[index];
                      final size = min + (max - min) * value;
                      return Row(
                        children: [
                          Expanded(
                            child: Slider(
                              value: value,
                              label: size.toStringAsFixed(1),
                              onChanged: (v) => presets.setThicknessPreset(index, v, canvas),
                            ),
                          ),
                          SizedBox(
                            width: 40,
                            child: Text(
                              size.toStringAsFixed(size < 10 ? 1 : 0),
                              textAlign: TextAlign.end,
                              style: context.text.labelMedium,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                );
              } else {
                presets.applyThickness(index, canvas);
              }
            },
            child: AnimatedContainer(
              duration: Motion.fast,
              width: 40,
              height: Sizes.minTouch - 8,
              decoration: BoxDecoration(
                color: inUse ? scheme.primaryContainer : Colors.transparent,
                borderRadius: Radii.mdAll,
              ),
              child: Center(
                child: Container(
                  width: 24,
                  height: 2 + 8 * fraction,
                  decoration: BoxDecoration(
                    color: inUse ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
                    borderRadius: const BorderRadius.all(Radius.circular(Radii.pill)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 28,
    margin: const EdgeInsets.symmetric(horizontal: Spacing.xs),
    color: context.colors.outlineVariant,
  );
}
