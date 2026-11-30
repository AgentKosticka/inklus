// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/canvas_controller.dart';
import '../../logic/function_parser.dart';
import '../../models/construction.dart';
import '../../models/function_graph.dart';
import '../canvas/geometry_visuals.dart';
import '../canvas/graph_painter.dart';
import '../theme/dark_page.dart';
import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';
import 'anchored_popover.dart';
import 'geometry_popover.dart';

/// The graph at [index], as long as it is still the object [original] the user was shown.
Construction? _still(CanvasController canvas, int index, Construction original) {
  final nodes = canvas.page.geometry;
  return index < nodes.length && identical(nodes[index], original) ? original : null;
}

/// The menu of a function graph, opened where it was touched: the same place and shape as the
/// menu of any other construction object.
Future<void> showGraphMenu({
  required BuildContext context,
  required CanvasController canvas,
  required int index,
  required Offset global,
}) async {
  final nodes = canvas.page.geometry;
  if (index >= nodes.length || nodes[index].graph == null) return;
  final original = nodes[index];
  final strings = geometryStrings(context);
  final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
  final pos = overlay.globalToLocal(global);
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
    position: RelativeRect.fromRect(pos & Size.zero, Offset.zero & overlay.size),
    items: [
      item('functions', Icons.functions, strings.fnEditFunctions),
      item('window', Icons.straighten, strings.fnWindow),
      item('style', Icons.format_paint_outlined, strings.fnAxisStyle),
      item('delete', Icons.delete_outline, strings.libDelete),
    ],
  );
  if (!context.mounted || _still(canvas, index, original) == null) return;
  switch (action) {
    case 'functions':
      await editGraphFunctions(context: context, canvas: canvas, index: index);
    case 'window':
      await editGraphWindow(context: context, canvas: canvas, index: index);
    case 'style':
      await editGeometryStyle(
        context: context,
        canvas: canvas,
        indices: {index},
        anchorRect: pos & Size.zero,
      );
    case 'delete':
      canvas.setGeometry(deleteConstructions(canvas.page.geometry, {index}));
  }
}

/// Asks for the functions of the graph at [index] and puts them on the page as one undo step.
Future<void> editGraphFunctions({
  required BuildContext context,
  required CanvasController canvas,
  required int index,
}) async {
  final nodes = canvas.page.geometry;
  if (index >= nodes.length || nodes[index].graph == null) return;
  final original = nodes[index];
  final result = await showDialog<List<GraphFunction>>(
    context: context,
    builder: (_) => _FunctionsDialog(canvas: canvas, initial: original.graph!.functions),
  );
  if (result == null || _still(canvas, index, original) == null) return;
  canvas.setGeometry(
    [...canvas.page.geometry]
      ..[index] = original.edit(graph: original.graph!.copyWith(functions: result)),
  );
}

class _FunctionRow {
  _FunctionRow(String text, this.style) : field = TextEditingController(text: text);
  final TextEditingController field;
  GeoStyle style;
}

class _FunctionsDialog extends StatefulWidget {
  const _FunctionsDialog({required this.canvas, required this.initial});

  final CanvasController canvas;
  final List<GraphFunction> initial;

  @override
  State<_FunctionsDialog> createState() => _FunctionsDialogState();
}

class _FunctionsDialogState extends State<_FunctionsDialog> {
  late final rows = [
    for (final f in widget.initial) _FunctionRow(f.expression, f.style),
  ];

  @override
  void initState() {
    super.initState();
    if (rows.isEmpty) _add();
  }

  @override
  void dispose() {
    for (final row in rows) {
      row.field.dispose();
    }
    super.dispose();
  }

  void _add() => rows.add(
    _FunctionRow(
      '',
      widget.canvas.nextFunctionStyle([for (final r in rows) GraphFunction('', style: r.style)]),
    ),
  );

  bool _bad(_FunctionRow row) {
    final text = row.field.text.trim();
    return text.isNotEmpty && compileFunction(text) == null;
  }

  void _submit() {
    if (rows.any(_bad)) return;
    Navigator.pop(context, [
      for (final row in rows)
        if (row.field.text.trim().isNotEmpty) GraphFunction(row.field.text.trim(), style: row.style),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final strings = geometryStrings(context);
    return AlertDialog(
      title: Text(strings.fnEditFunctions),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var k = 0; k < rows.length; k++) _row(context, k),
              if (rows.length < GraphSpec.maxFunctions)
                TextButton.icon(
                  onPressed: () => setState(_add),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(strings.fnAddFunction),
                ),
              const SizedBox(height: Spacing.sm),
              Text(
                strings.fnSyntaxHelp,
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: rows.any(_bad) ? null : _submit,
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, int k) {
    final strings = geometryStrings(context);
    final row = rows[k];
    final name = graphFunctionNames[k % graphFunctionNames.length];
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Colour and pattern of this curve, right under its dot.
          Builder(
            builder: (anchor) => IconButton(
              tooltip: strings.fnCurveStyle,
              icon: GraphStyleDot(style: row.style),
              onPressed: () => showAnchoredPopover<void>(
                context: context,
                anchorContext: anchor,
                width: 300,
                builder: (_) => StatefulBuilder(
                  builder: (_, refresh) => GeometryStylePicker(
                    canvas: widget.canvas,
                    style: row.style,
                    onChanged: (style) {
                      refresh(() {});
                      setState(() => row.style = style);
                    },
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: row.field,
              autofocus: k == rows.length - 1 && row.field.text.isEmpty,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              inputFormatters: [LengthLimitingTextInputFormatter(80)],
              decoration: InputDecoration(
                prefixText: '$name(x) = ',
                hintText: strings.fnExpressionHint,
                errorText: _bad(row) ? strings.fnInvalid : null,
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
            ),
          ),
          IconButton(
            tooltip: strings.fnRemoveFunction,
            icon: const Icon(Icons.close, size: 20),
            onPressed: () => setState(() {
              rows.removeAt(k).field.dispose();
              if (rows.isEmpty) _add();
            }),
          ),
        ],
      ),
    );
  }
}

/// A curve's colour and pattern at a glance, as the page will show the colour.
class GraphStyleDot extends StatelessWidget {
  const GraphStyleDot({super.key, required this.style});

  final GeoStyle style;

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    padding: const EdgeInsets.all(1),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: context.colors.outlineVariant),
    ),
    child: DarkPageFilter(
      child: DecoratedBox(
        decoration: BoxDecoration(color: Color(style.color), shape: BoxShape.circle),
      ),
    ),
  );
}

/// Asks which part of the plane the graph at [index] shows, and what is drawn besides the curves.
Future<void> editGraphWindow({
  required BuildContext context,
  required CanvasController canvas,
  required int index,
}) async {
  final nodes = canvas.page.geometry;
  if (index >= nodes.length || nodes[index].graph == null) return;
  final original = nodes[index];
  final result = await showDialog<GraphSpec>(
    context: context,
    builder: (_) => _WindowDialog(spec: original.graph!),
  );
  if (result == null || _still(canvas, index, original) == null) return;
  canvas.setGeometry([...canvas.page.geometry]..[index] = original.edit(graph: result));
}

class _WindowDialog extends StatefulWidget {
  const _WindowDialog({required this.spec});

  final GraphSpec spec;

  @override
  State<_WindowDialog> createState() => _WindowDialogState();
}

class _WindowDialogState extends State<_WindowDialog> {
  static String _show(double v) => v.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');

  late final xMin = TextEditingController(text: _show(widget.spec.xMin));
  late final xMax = TextEditingController(text: _show(widget.spec.xMax));
  late final yMin = TextEditingController(text: _show(widget.spec.yMin));
  late final yMax = TextEditingController(text: _show(widget.spec.yMax));
  late bool grid = widget.spec.grid, numbers = widget.spec.numbers, legend = widget.spec.legend;

  @override
  void dispose() {
    for (final field in [xMin, xMax, yMin, yMax]) {
      field.dispose();
    }
    super.dispose();
  }

  static double? _read(TextEditingController field) =>
      double.tryParse(field.text.trim().replaceAll(',', '.').replaceAll('−', '-'));

  /// The spec as entered, or null while a range is not one.
  GraphSpec? get _result {
    final a = _read(xMin), b = _read(xMax), c = _read(yMin), d = _read(yMax);
    if (a == null || b == null || c == null || d == null) return null;
    if (!GraphSpec.validRange(a, b) || !GraphSpec.validRange(c, d)) return null;
    return widget.spec.copyWith(
      xMin: a,
      xMax: b,
      yMin: c,
      yMax: d,
      grid: grid,
      numbers: numbers,
      legend: legend,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = geometryStrings(context);
    final result = _result;
    Widget number(TextEditingController field, String label) => Expanded(
      child: TextField(
        controller: field,
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-−]'))],
        decoration: InputDecoration(labelText: label, isDense: true),
        onChanged: (_) => setState(() {}),
      ),
    );
    Widget toggle(String label, bool value, ValueChanged<bool> onChanged) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      value: value,
      onChanged: (v) => setState(() => onChanged(v)),
      title: Text(label),
    );
    return AlertDialog(
      title: Text(strings.fnWindow),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  number(xMin, strings.fnXMin),
                  const SizedBox(width: Spacing.md),
                  number(xMax, strings.fnXMax),
                ],
              ),
              const SizedBox(height: Spacing.md),
              Row(
                children: [
                  number(yMin, strings.fnYMin),
                  const SizedBox(width: Spacing.md),
                  number(yMax, strings.fnYMax),
                ],
              ),
              if (result == null)
                Padding(
                  padding: const EdgeInsets.only(top: Spacing.sm),
                  child: Text(
                    strings.fnRangeInvalid,
                    style: context.text.bodySmall?.copyWith(color: context.colors.error),
                  ),
                ),
              const SizedBox(height: Spacing.sm),
              toggle(strings.fnGrid, grid, (v) => grid = v),
              toggle(strings.fnNumbers, numbers, (v) => numbers = v),
              toggle(strings.fnLegend, legend, (v) => legend = v),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: result == null ? null : () => Navigator.pop(context, result),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}

/// What handwriting recognition made of a written function, ready to be checked by the user.
class FunctionReading {
  /// The text to start from: the best candidate that is a function, else the best one at all.
  final String text;

  /// Other candidates that are functions too.
  final List<String> others;

  /// Nothing was read, the best reading is not a function, or the recogniser saw several
  /// different functions in the same strokes.
  final bool unsure;
  const FunctionReading(this.text, this.others, this.unsure);

  /// Sorts the recogniser's [candidates] (best first). Nothing is corrected or guessed here: a
  /// reading either is a function as it stands or it is left for the user to fix.
  factory FunctionReading.from(List<String> candidates) {
    final seen = <String>{};
    final cleaned = [
      for (final c in candidates)
        if (c.trim().isNotEmpty && seen.add(c.trim())) c.trim(),
    ];
    final valid = [
      for (final c in cleaned)
        // A function of x: a bare number or word is more likely a misreading than a constant.
        if (compileFunction(c) != null && c.toLowerCase().contains('x')) c,
    ];
    if (cleaned.isEmpty) return const FunctionReading('', [], true);
    if (valid.isEmpty) return FunctionReading(cleaned.first, const [], true);
    return FunctionReading(
      valid.first,
      valid.skip(1).take(4).toList(),
      valid.first != cleaned.first || valid.length > 1,
    );
  }
}

/// Shows what was read from handwriting, with the graph it would give, and lets the user correct
/// it. Never plots on its own: returns the confirmed function text, or null when cancelled.
Future<String?> confirmFunctionReading({
  required BuildContext context,
  required CanvasController canvas,
  required FunctionReading reading,
}) => showDialog<String>(
  context: context,
  builder: (_) => _ReadingDialog(canvas: canvas, reading: reading),
);

class _ReadingDialog extends StatefulWidget {
  const _ReadingDialog({required this.canvas, required this.reading});

  final CanvasController canvas;
  final FunctionReading reading;

  @override
  State<_ReadingDialog> createState() => _ReadingDialogState();
}

class _ReadingDialogState extends State<_ReadingDialog> {
  late final field = TextEditingController(text: widget.reading.text);

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = geometryStrings(context);
    final reading = widget.reading;
    final text = field.text.trim();
    final valid = text.isNotEmpty && compileFunction(text) != null;
    const preview = Size(300, 170);
    return AlertDialog(
      title: Text(strings.fnReadTitle),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                reading.text.isEmpty ? strings.fnReadNothing : strings.fnReadBody,
                style: context.text.bodyMedium,
              ),
              if (reading.unsure && reading.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: Spacing.sm),
                  child: Row(
                    children: [
                      Icon(Icons.help_outline, size: 18, color: context.colors.error),
                      const SizedBox(width: Spacing.sm),
                      Expanded(
                        child: Text(
                          strings.fnReadUnsure,
                          style: context.text.bodySmall?.copyWith(color: context.colors.error),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: Spacing.md),
              TextField(
                controller: field,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                inputFormatters: [LengthLimitingTextInputFormatter(80)],
                decoration: InputDecoration(
                  prefixText: 'f(x) = ',
                  hintText: strings.fnExpressionHint,
                  errorText: text.isNotEmpty && !valid ? strings.fnInvalid : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (reading.others.isNotEmpty) ...[
                const SizedBox(height: Spacing.md),
                Text(strings.fnReadOthers, style: context.text.labelMedium),
                const SizedBox(height: Spacing.xs),
                Wrap(
                  spacing: Spacing.sm,
                  runSpacing: Spacing.xs,
                  children: [
                    for (final other in reading.others)
                      ActionChip(
                        label: Text(other),
                        onPressed: () => setState(() => field.text = other),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: Spacing.md),
              // What would be put on the page, before it is.
              Center(
                child: DarkPageFilter(
                  child: SizedBox.fromSize(
                    size: preview,
                    child: CustomPaint(
                      painter: _GraphPreview(
                        Construction(
                          GeoKind.graph,
                          style: CanvasController.graphFrameStyle,
                          graph: GraphSpec(
                            size: preview,
                            yMin: -5 * preview.height / preview.width,
                            yMax: 5 * preview.height / preview.width,
                            legend: false,
                            functions: [
                              if (valid) GraphFunction(text, style: widget.canvas.geoStyle),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: valid ? () => Navigator.pop(context, text) : null,
          child: Text(strings.fnPlot),
        ),
      ],
    );
  }
}

class _GraphPreview extends CustomPainter {
  const _GraphPreview(this.node);

  final Construction node;

  @override
  void paint(Canvas canvas, Size size) => paintGraph(canvas, node, Offset.zero & size);

  @override
  bool shouldRepaint(_GraphPreview old) =>
      old.node.graph!.functions.firstOrNull?.expression !=
      node.graph!.functions.firstOrNull?.expression;
}

/// The toolbox of the functions tool: its two tools, how to write a function, and the style and
/// behaviour shared with the geometry tools.
class FunctionsPopover extends StatelessWidget {
  const FunctionsPopover({super.key, required this.canvas});

  final CanvasController canvas;

  @override
  Widget build(BuildContext context) {
    final strings = geometryStrings(context);
    return ListenableBuilder(
      listenable: canvas,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(strings.fnTools, style: context.text.titleSmall),
          const SizedBox(height: Spacing.sm),
          Wrap(
            spacing: Spacing.sm,
            runSpacing: Spacing.sm,
            children: [
              for (final tool in GraphTool.values)
                ChoiceChip(
                  avatar: Icon(graphToolIcon(tool), size: 18),
                  label: Text(graphToolLabel(strings, tool)),
                  selected: canvas.graphTool == tool,
                  onSelected: (_) => canvas.setGraphTool(tool),
                ),
            ],
          ),
          const SizedBox(height: Spacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.md, vertical: Spacing.sm),
            decoration: BoxDecoration(
              color: context.colors.primaryContainer.withValues(alpha: 0.45),
              borderRadius: Radii.mdAll,
            ),
            child: Row(
              children: [
                Icon(Icons.functions, size: 18, color: context.colors.primary),
                const SizedBox(width: Spacing.sm),
                Expanded(child: Text(strings.fnSyntaxHelp, style: context.text.bodySmall)),
              ],
            ),
          ),
          const SizedBox(height: Spacing.md),
          Text(strings.fnCurveStyle, style: context.text.titleSmall),
          const SizedBox(height: Spacing.sm),
          GeometryStylePicker(canvas: canvas, style: canvas.geoStyle, onChanged: canvas.setGeoStyle),
          const SizedBox(height: Spacing.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: canvas.geoKeepTool,
            onChanged: canvas.setGeoKeepTool,
            title: Text(strings.geoKeepTool),
            subtitle: Text(strings.geoKeepToolHint),
          ),
        ],
      ),
    );
  }
}
