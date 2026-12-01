// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../logic/canvas_controller.dart';
import '../../logic/ink_memory.dart';
import '../../logic/math_ink.dart';
import '../../logic/pen_presets.dart';
import '../../logic/sketch_to_geometry.dart';
import '../../models/construction.dart';
import '../../models/function_graph.dart';
import '../../models/stroke.dart';
import '../../services/ocr_service.dart';
import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';
import '../widgets/controller_selector.dart';
import '../widgets/dialogs.dart';
import '../widgets/floating_bar.dart';
import 'anchored_popover.dart';
import 'tool_popovers.dart';
import 'function_graph_dialogs.dart';
import 'geometry_popover.dart';
import 'sketch_values_dialog.dart';
import 'step_check_dialog.dart';
import '../../l10n/l10n.dart';

/// Loading bar of actions for the selection of the loop (or for gluing).
///
/// It appears up to the canvas only when there's something to do, rather than sitting a fixed bar.
/// actions: copy, double, color, thickness, convert to text (Android /iOS) and to eliminate.
class SelectionBar extends StatelessWidget {
  const SelectionBar({
    super.key,
    required this.canvas,
    required this.presets,
    required this.onMessage,
  });

  final CanvasController canvas;
  final PenPresetsController presets;
  final ValueChanged<String> onMessage;

  @override
  Widget build(BuildContext context) {
    return ControllerSelector<CanvasController, (int, int, bool, ToolType, bool, String?, int, bool)>(
      listenable: canvas,
      selector: (c) => (
        c.selectionCount,
        c.selectedStrokes.length,
        c.hasClipboard,
        c.tool,
        c.hasSelectedGeometry,
        c.selectedGeometryLock,
        c.selectedGraphs.length,
        c.selectedGraphs.every((i) => c.page.geometry[i].graph?.locked ?? false),
      ),
      builder: (context, state) {
        final (count, strokeCount, hasClipboard, tool, _, _, _, _) = state;
        final pasteOnly =
            count == 0 &&
            hasClipboard &&
            (tool == ToolType.lasso || tool == ToolType.select);
        final visible = count > 0 || pasteOnly;
        return AnimatedSwitcher(
          duration: Motion.normal,
          // Drops in from the toolbar like the geometry bar, and stays centred while it does.
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, -0.3), end: Offset.zero).animate(
                CurvedAnimation(parent: a, curve: Curves.easeOutCubic),
              ),
              child: child,
            ),
          ),
          child: !visible
              ? const SizedBox.shrink()
              : FloatingBar(
                  key: ValueKey(pasteOnly),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.xs,
                      vertical: Spacing.xxs,
                    ),
                    child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: pasteOnly
                          ? [
                              FloatingBarAction(
                                icon: Icons.content_paste,
                                label: context.l10n.selPaste,
                                onTap: canvas.pasteStrokes,
                              ),
                            ]
                          : _selectionActions(context, count, strokeCount > 0),
                    )),
                  ),
                ),
        );
      },
    );
  }

  /// [hasStrokes]: color, thickness and text conversion only apply to strokes and copies, double,
  /// move, scale and rotate and remove, to the full selection.
  List<Widget> _selectionActions(
    BuildContext context,
    int count,
    bool hasStrokes,
  ) => [
    _SelectionBadge(count: count, icon: _selectionIcon()),
    for (final duplicate in [false, true])
      if (canvas.hasSelectedGeometry)
        PopupMenuButton<bool>(
          tooltip: duplicate ? context.l10n.libDuplicate : context.l10n.selCopy,
          icon: Icon(duplicate ? Icons.copy_all_outlined : Icons.copy),
          onSelected: (rename) => _copy(context, duplicate, rename),
          itemBuilder: (_) => [
            PopupMenuItem(value: false, child: Text(context.l10n.geoKeepNames)),
            PopupMenuItem(value: true, child: Text(context.l10n.geoNewNames)),
          ],
        )
      else
        FloatingBarAction(
          icon: duplicate ? Icons.copy_all_outlined : Icons.copy,
          label: duplicate ? context.l10n.libDuplicate : context.l10n.selCopy,
          onTap: () => _copy(context, duplicate, false),
        ),
    // Graphs are edited as graphs: one dialog for their functions, axes and background.
    if (canvas.selectedGraphs.isNotEmpty)
      FloatingBarAction(
        icon: Icons.tune,
        label: context.l10n.fnEditGraph,
        onTap: () => editGraph(context: context, canvas: canvas, index: canvas.selectedGraphs.first),
      ),
    // A graph's view is locked and unlocked here too, without opening anything.
    if (canvas.selectedGraphs.isNotEmpty)
      FloatingBarAction(
        icon: _graphsLocked ? Icons.lock : Icons.lock_open_outlined,
        label: _graphsLocked ? context.l10n.fnUnlockGraph : context.l10n.fnLockGraph,
        onTap: _toggleGraphLock,
      ),
    if (canvas.hasSelectedGeometry && canvas.selectedGraphs.isEmpty)
      FloatingBarAction(
        icon: canvas.selectedGeometryLock == null ? Icons.lock_outline : Icons.lock_open,
        label: canvas.selectedGeometryLock == null ? context.l10n.geoLockShape : context.l10n.geoUnlockShape,
        onTap: canvas.toggleGeometryLock,
      ),
    if (canvas.hasSelectedGeometry && canvas.selectedGraphs.isEmpty)
      // One colour and pattern for every selected object, chosen under the button.
      Builder(
        builder: (anchor) => FloatingBarAction(
          icon: Icons.format_paint_outlined,
          label: context.l10n.geoStyle,
          onTap: () => editGeometryStyle(
            context: context,
            canvas: canvas,
            indices: canvas.selectedGeometryIndices,
            anchorContext: anchor,
          ),
        ),
      ),
    if (hasStrokes) ...[
      Builder(
        builder: (anchor) => FloatingBarAction(
          icon: Icons.palette_outlined,
          label: context.l10n.createColor,
          onTap: () => showAnchoredPopover<void>(
            context: context,
            anchorContext: anchor,
            builder: (_) => ColorGrid(
              canvas: canvas,
              presets: presets,
              onPick: canvas.recolorSelection,
            ),
          ),
        ),
      ),
      FloatingBarAction(
        icon: Icons.line_weight,
        label: context.l10n.selThinner,
        onTap: () => canvas.scaleSelectionThickness(0.8),
        iconSize: 16,
      ),
      FloatingBarAction(
        icon: Icons.line_weight,
        label: context.l10n.selThicker,
        onTap: () => canvas.scaleSelectionThickness(1.25),
      ),
      if (OcrService.isSupported)
        FloatingBarAction(
          icon: Icons.title,
          label: context.l10n.selToText,
          onTap: () => _convertToText(context),
        ),
      FloatingBarAction(
        icon: Icons.polyline_outlined,
        label: context.l10n.selToGeometry,
        onTap: () => convertToGeometry(context, canvas, onMessage),
      ),
      if (OcrService.isSupported)
        FloatingBarAction(
          icon: Icons.functions,
          label: context.l10n.fnFromInk,
          onTap: () => convertToFunction(context, canvas, onMessage),
        ),
      if (OcrService.isSupported)
        FloatingBarAction(
          icon: Icons.fact_check_outlined,
          label: context.l10n.selCheckSteps,
          onTap: () => _checkSteps(context),
        ),
    ],
    if (canvas.hasSelectedGeometry && canvas.selectedGraphs.isEmpty)
      FloatingBarAction(
        icon: Icons.gesture,
        label: context.l10n.selToInk,
        onTap: canvas.convertSelectedGeometryToInk,
      ),
    FloatingBarAction(
      icon: Icons.style_outlined,
      label: canvas.hasPendingFlashcard ? context.l10n.cardSetBack : context.l10n.cardCreate,
      onTap: () => _flashcard(context),
    ),
    FloatingBarAction(
      icon: Icons.link,
      label: context.l10n.selLink,
      onTap: () => _link(context),
    ),
    FloatingBarAction(
      icon: Icons.delete_outline,
      label: context.l10n.libDelete,
      color: context.inklus.danger,
      onTap: canvas.deleteSelectedStrokes,
    ),
    FloatingBarAction(
      icon: Icons.close,
      label: context.l10n.selDeselect,
      onTap: canvas.clearLassoSelection,
    ),
  ];

  /// What is selected, as a picture: the badge that opens the bar says what the actions are for.
  IconData _selectionIcon() {
    if (canvas.selectedGraphs.isNotEmpty) return Icons.show_chart;
    final strokes = canvas.selectedStrokes.isNotEmpty;
    final geometry = canvas.hasSelectedGeometry;
    final others = canvas.selectedImages.isNotEmpty || canvas.selectedTexts.isNotEmpty;
    if (strokes && !geometry && !others) return Icons.gesture;
    if (geometry && !strokes && !others) return Icons.polyline_outlined;
    if (!strokes && !geometry && canvas.selectedTexts.isEmpty) return Icons.image_outlined;
    if (!strokes && !geometry && canvas.selectedImages.isEmpty) return Icons.title;
    return Icons.select_all;
  }

  /// Every selected graph has its view locked.
  bool get _graphsLocked =>
      canvas.selectedGraphs.every((i) => canvas.page.geometry[i].graph?.locked ?? false);

  void _toggleGraphLock() {
    final lock = !_graphsLocked;
    final nodes = [...canvas.page.geometry];
    for (final i in canvas.selectedGraphs) {
      final spec = nodes[i].graph;
      if (spec != null) nodes[i] = nodes[i].edit(graph: spec.copyWith(locked: lock));
    }
    canvas.setGeometry(nodes);
  }

  void _copy(BuildContext context, bool duplicate, bool rename) {
    if (duplicate) {
      canvas.duplicateSelectedStrokes(renamePoints: rename);
    } else {
      canvas.copySelectedStrokes(renamePoints: rename);
      onMessage(context.l10n.selCopied);
    }
  }

  /// Card: The first selection is the question and then you choose if the answer is another area
  /// (second selection) or you do not have to.
  Future<void> _flashcard(BuildContext context) async {
    if (canvas.flashcardFromSelection()) {
      onMessage(context.l10n.cardCreated);
      return;
    }
    final withBack = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(d.l10n.cardCreate),
        content: Text(d.l10n.cardAskBack),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(d.l10n.cardNoBack)),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(d.l10n.cardPickBack)),
        ],
      ),
    );
    if (!context.mounted) return;
    if (withBack == true) {
      onMessage(context.l10n.cardPickBackHint);
    } else if (withBack == false) {
      canvas.finishFlashcardWithoutBack();
      onMessage(context.l10n.cardCreated);
    } else {
      canvas.cancelPendingFlashcard();
    }
  }

  /// Loan selection with a page (number) and empty = remove the link.
  Future<void> _link(BuildContext context) async {
    final text = await showTextPrompt(
      context,
      title: context.l10n.selLinkTitle(canvas.pageCount),
      hint: context.l10n.selLinkHint,
    );
    if (text == null) return;
    final n = int.tryParse(text.trim());
    canvas.linkSelectionTo(n == null ? null : n - 1);
  }

  /// Reads the names and measurements written on a sketch. Replaceable in tests, where no
  /// recogniser exists.
  static Future<List<String>> Function(List<Stroke> strokes) readLabel =
      OcrService.recognizeInkCandidates;

  /// Reads a written formula with its fractions, powers and roots. Replaceable in tests.
  static Future<MathReading> Function(List<Stroke> strokes) readMath = OcrService.recognizeMath;

  /// Reads a written derivation line by line. Replaceable in tests.
  static Future<List<MathReading>> Function(List<Stroke> strokes) readLines =
      OcrService.recognizeMathLines;

  /// A rough figure becomes a construction: its corners points, its lines segments, what is
  /// written on it names, lengths and angles. A triangle with measurements is drawn to them; if
  /// they do not settle its shape the user decides whether the sketch may fill the gap.
  ///
  /// True when the sketch was replaced by a construction.
  static Future<bool> convertToGeometry(
    BuildContext context,
    CanvasController canvas,
    ValueChanged<String> onMessage,
  ) async {
    final l10n = context.l10n;
    final shape = analyseSketch(canvas.selectedStrokes);
    if (shape == null) {
      onMessage(l10n.sketchNoShape);
      return false;
    }
    if (shape.labels.isNotEmpty) {
      // The first reading may have to fetch the handwriting model: show that work is going on.
      await runWithLoading(context, () async {
        for (final label in shape.labels) {
          // A right-angle mark is recognised by its shape, not read as writing.
          if (label.rightAngleAt != null) continue;
          label.candidates = await readLabel(label.strokes);
        }
      });
    }
    if (!context.mounted) return false;
    SketchOutcome build(
      bool guess, [
      Map<int, double?> lengths = const {},
      Map<int, double?> angles = const {},
    ]) => buildSketchGeometry(
      shape,
      guess: guess,
      usedNames: {for (final n in canvas.page.geometry) n.label},
      // The whole figure takes the colour of the pen it was drawn with.
      style: GeoStyle(color: shape.color, pattern: canvas.geoStyle.pattern),
      givenLengths: lengths,
      givenAngles: angles,
    );
    var outcome = build(false);
    if (shape.isTriangle && (outcome.needsGuess || outcome.problem != null)) {
      // Not enough was written, or it does not add up: the values are completed or corrected
      // on the figure itself, or the sketch is taken as it is.
      final completed = await completeSketchValues(
        context: context,
        shape: shape,
        first: outcome,
        build: (lengths, angles, guess) => build(guess, lengths, angles),
      );
      if (completed == null) return false;
      outcome = completed;
    }
    if (outcome.problem != null || outcome.geometry.isEmpty) {
      onMessage(outcome.problem != null ? l10n.sketchImpossible : l10n.sketchNoShape);
      return false;
    }
    canvas.replaceStrokesWithGeometry(outcome.consumed, outcome.geometry);
    return true;
  }

  /// A written equation becomes a graph next to it. Handwriting is easy to misread (a 2 for a z,
  /// a lost exponent), so the reading is never plotted as it comes: it is shown with the curve
  /// it would give, flagged when the recogniser was not sure, and the user confirms or fixes it.
  /// The handwriting stays where it is.
  ///
  /// With [intoGraph] the function is added to that graph instead of getting one of its own.
  /// True when a function was put on the page.
  static Future<bool> convertToFunction(
    BuildContext context,
    CanvasController canvas,
    ValueChanged<String> onMessage, {
    int? intoGraph,
  }) async {
    final strokes = canvas.selectedStrokes;
    if (strokes.isEmpty) return false;
    final l10n = context.l10n;
    // Where the writing is, whatever else the loop took with it.
    final bounds = strokes.map((s) => s.pointBounds).reduce((a, b) => a.expandToInclude(b));
    var read = MathReading.empty;
    await runWithLoading(context, () async => read = await readMath(strokes));
    if (!context.mounted) return false;
    final text = await confirmFunctionReading(
      context: context,
      canvas: canvas,
      reading: FunctionReading.from(read.readings),
    );
    if (text == null) return false;
    // What was confirmed, corrected or not, is what these strokes say: the app remembers how
    // this hand writes each symbol, and reads it that way the next time.
    final memory = await InkMemory.load();
    if (read.teach(memory, text) > 0) unawaited(memory.save());
    // The curve takes the colour the equation was written in.
    final written = GeoStyle(color: strokes.first.colorValue, pattern: canvas.geoStyle.pattern);
    canvas.clearLassoSelection();
    if (intoGraph != null) {
      final nodes = canvas.page.geometry;
      final spec = intoGraph < nodes.length ? nodes[intoGraph].graph : null;
      if (spec == null) return false;
      if (spec.functions.length >= GraphSpec.maxFunctions) {
        onMessage(l10n.fnGraphFull);
        return false;
      }
      final taken = spec.functions.any((f) => f.style.color == written.color);
      canvas.setGeometry(
        [...nodes]
          ..[intoGraph] = nodes[intoGraph].edit(
            graph: spec.copyWith(
              functions: [
                ...spec.functions,
                GraphFunction(text, style: taken ? canvas.nextFunctionStyle(spec.functions) : written),
              ],
            ),
          ),
      );
      return true;
    }
    const size = GraphSpec.defaultSize;
    canvas.addGraph(
      Rect.fromLTWH(bounds.left, bounds.bottom + 16, size.width, size.height),
      functions: [GraphFunction(text, style: written)],
    );
    return true;
  }

  /// A loop was closed with the lasso that converts at once ([CanvasController.beginInkCapture]).
  static Future<void> inkCaptured(
    BuildContext context,
    CanvasController canvas,
    ValueChanged<String> onMessage,
    InkCapture kind,
    int? graph,
  ) async {
    if (canvas.selectedStrokes.isEmpty) {
      onMessage(context.l10n.captureNothing);
      canvas.inkCaptureHandled(converted: false);
      return;
    }
    final converted = kind == InkCapture.geometry
        ? await convertToGeometry(context, canvas, onMessage)
        : await convertToFunction(context, canvas, onMessage, intoGraph: graph);
    canvas.inkCaptureHandled(converted: converted);
    // Back to the editor the function was asked for from, with it added.
    if (converted && graph != null && context.mounted) {
      await editGraph(context: context, canvas: canvas, index: graph);
    }
  }

  /// A written derivation is read line by line and every line is compared with the one above
  /// it. Nothing on the page changes: the result is shown, and misread lines can be corrected
  /// there.
  Future<void> _checkSteps(BuildContext context) async {
    final strokes = canvas.selectedStrokes;
    if (strokes.isEmpty) return;
    var lines = const <MathReading>[];
    await runWithLoading(context, () async => lines = await readLines(strokes));
    if (!context.mounted) return;
    await showStepCheck(
      context: context,
      lines: [
        for (final line in lines)
          if (line.readings.isNotEmpty) line,
      ],
    );
  }

  Future<void> _convertToText(BuildContext context) async {
    final l10n = context.l10n;
    try {
      final result = await OcrService.recognizeStrokes(
        canvas.selectedStrokes,
        sheetSize: canvas.sheetSize,
      );
      if (!context.mounted) return;
      if (result.isEmpty) {
        onMessage(context.l10n.selNoText);
        return;
      }
      // Allow to correct before replacing the write.
      final text = await showTextPrompt(
        context,
        title: context.l10n.selToText,
        initialValue: result.text,
        confirmLabel: context.l10n.selConvert,
        multiline: true,
      );
      if (text != null) canvas.convertSelectionToText(text);
    } catch (e) {
      onMessage(l10n.selRecognizeFailed('$e'));
    }
  }
}

/// How much is selected and what it is, in a small filled badge at the head of the bar: a part
/// of the bar like its buttons, where a bare number looked left over.
class _SelectionBadge extends StatelessWidget {
  const _SelectionBadge({required this.count, required this.icon});

  final int count;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      label: '$count',
      child: Container(
        height: 32,
        margin: const EdgeInsets.only(left: Spacing.xxs, right: Spacing.xs),
        padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
        decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(16)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: colors.onPrimaryContainer),
            const SizedBox(width: Spacing.xs),
            Text(
              '$count',
              style: context.text.labelLarge?.copyWith(color: colors.onPrimaryContainer),
            ),
          ],
        ),
      ),
    );
  }
}
