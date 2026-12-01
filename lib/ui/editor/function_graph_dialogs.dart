// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/canvas_controller.dart';
import '../../logic/function_parser.dart';
import '../../logic/function_plot.dart';
import '../../models/construction.dart';
import '../../models/function_graph.dart';
import '../../services/ocr_service.dart';
import '../canvas/geometry_visuals.dart';
import '../canvas/graph_painter.dart';
import '../canvas/math_text.dart';
import '../theme/dark_page.dart';
import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';
import 'anchored_popover.dart';
import 'axes_board.dart';
import 'geometry_popover.dart';
import 'math_field.dart';

/// The menu of a function graph, opened where it was held: the same place and shape as the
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
        Flexible(child: Text(label)),
      ],
    ),
  );
  final action = await showMenu<String>(
    context: context,
    position: RelativeRect.fromRect(pos & Size.zero, Offset.zero & overlay.size),
    items: [
      item('edit', Icons.tune, strings.fnEditGraph),
      item('fit', Icons.fit_screen_outlined, strings.fnFit),
      original.graph!.locked
          ? item('lock', Icons.lock_open, strings.fnUnlockGraph)
          : item('lock', Icons.lock_outline, strings.fnLockGraph),
      item('delete', Icons.delete_outline, strings.libDelete),
    ],
  );
  final now = canvas.page.geometry;
  if (!context.mounted || index >= now.length || !identical(now[index], original)) return;
  switch (action) {
    case 'edit':
      await editGraph(context: context, canvas: canvas, index: index);
    case 'fit':
      canvas.setGeometry([...now]..[index] = original.edit(graph: fitGraph(original.graph!)));
    case 'lock':
      final spec = original.graph!;
      canvas.setGeometry([...now]..[index] = original.edit(graph: spec.copyWith(locked: !spec.locked)));
    case 'delete':
      canvas.setGeometry(deleteConstructions(now, {index}));
  }
}

/// Everything about the graph at [index] in one place: its statements and their styles, the
/// sliders of their parameters, the axes, the range shown and the background. The page follows
/// every change as it is made; closing with OK leaves one undo step, cancelling leaves none.
Future<void> editGraph({
  required BuildContext context,
  required CanvasController canvas,
  required int index,
  int tab = 0,
}) async {
  final before = canvas.page.geometry;
  if (index < 0 || index >= before.length || before[index].graph == null) return;
  final live = ValueNotifier<List<Construction>>(before);
  final result = await showDialog<Object>(
    context: context,
    builder: (_) => _GraphDialog(canvas: canvas, index: index, before: before, live: live, tab: tab),
  );
  // Closed to circle a written function: what was changed so far stands, as with OK.
  final fromInk = result == _fromInk;
  final confirmed = result == true || fromInk;
  final applied = live.value;
  live.dispose();
  // Something else changed the page meanwhile: leave it alone.
  if (!identical(canvas.page.geometry, applied)) return;
  if (confirmed) {
    if (!identical(applied, before)) canvas.setGeometry(applied, before: before);
  } else if (!identical(applied, before)) {
    canvas.setGeometry(before, preview: true);
  }
  if (fromInk) canvas.beginInkCapture(InkCapture.function, graph: index);
}

/// What the graph editor closes with to have a function read from handwriting.
const _fromInk = 'ink';

/// Asks for the functions of the graph at [index]: the graph editor, opened on its statements.
Future<void> editGraphFunctions({
  required BuildContext context,
  required CanvasController canvas,
  required int index,
}) => editGraph(context: context, canvas: canvas, index: index);

class _FunctionRow {
  _FunctionRow(GraphFunction f) : field = TextEditingController(text: f.expression), settings = f;
  final TextEditingController field;

  /// Style and what is shown with the curve; the text lives in [field].
  GraphFunction settings;
}

class _GraphDialog extends StatefulWidget {
  const _GraphDialog({
    required this.canvas,
    required this.index,
    required this.before,
    required this.live,
    required this.tab,
  });

  final CanvasController canvas;
  final int index;
  final List<Construction> before;

  /// What the dialog last put on the page.
  final ValueNotifier<List<Construction>> live;
  final int tab;

  @override
  State<_GraphDialog> createState() => _GraphDialogState();
}

class _GraphDialogState extends State<_GraphDialog> {
  Construction get original => widget.before[widget.index];
  late GraphSpec spec = original.graph!;
  late GeoStyle axes = original.style;
  late int tab = widget.tab;
  late final rows = [for (final f in spec.functions) _FunctionRow(f)];

  /// Counts changes made to the range from outside its fields, which then show the new numbers.
  int rangeRevision = 0;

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
      GraphFunction(
        '',
        style: widget.canvas.nextFunctionStyle([for (final r in rows) r.settings]),
      ),
    ),
  );

  List<String> get _texts => [for (final r in rows) r.field.text.trim()];
  GraphProgram get _program => GraphProgram.of(_texts, threeD: spec.threeD, axes: spec.axes);

  bool _bad(int k) => _texts[k].isNotEmpty && _program.relations[k] == null;
  bool get _anyBad => [for (var k = 0; k < rows.length; k++) _bad(k)].contains(true);

  /// Puts the graph as it now stands on the page, without an undo step.
  void _apply([VoidCallback? change]) {
    setState(() {
      change?.call();
      final program = _program;
      spec = spec.copyWith(
        functions: [
          for (final row in rows)
            if (row.field.text.trim().isNotEmpty)
              row.settings.copyWith(expression: row.field.text.trim()),
        ],
        // Every parameter in use has a value to show and to slide.
        params: {
          for (final name in program.parameters) name: spec.params[name] ?? const GraphParam(),
        },
      );
    });
    final canvas = widget.canvas;
    if (!identical(canvas.page.geometry, widget.live.value)) return;
    final next = [...widget.before]..[widget.index] = original.edit(style: axes, graph: spec);
    widget.live.value = next;
    canvas.setGeometry(next, preview: true);
  }

  @override
  Widget build(BuildContext context) {
    final strings = geometryStrings(context);
    return AlertDialog(
      title: Text(strings.fnEditGraph),
      contentPadding: const EdgeInsets.fromLTRB(Spacing.lg, Spacing.md, Spacing.lg, 0),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, icon: const Icon(Icons.functions, size: 18), label: Text(strings.fnTabFunctions)),
                ButtonSegment(value: 1, icon: const Icon(Icons.straighten, size: 18), label: Text(strings.fnTabAxes)),
              ],
              selected: {tab},
              onSelectionChanged: (picked) => setState(() => tab = picked.single),
            ),
            const SizedBox(height: Spacing.md),
            Flexible(
              child: SingleChildScrollView(
                child: tab == 0 ? _functionsTab(context) : _axesTab(context),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: _anyBad ? null : () => Navigator.pop(context, true),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- functions

  /// The two letters on the axes that are chosen: across and up on a plane, the floor in space.
  List<String> _axisLetters(GraphProgram program) {
    if (spec.threeD) {
      final floor = program.axes;
      return [floor.first, floor.length > 1 ? floor[1] : (floor.first == 'y' ? 'x' : 'y')];
    }
    final across = spec.axes.isNotEmpty ? spec.axes[0] : program.axes.first;
    var up = spec.axes.length > 1 ? spec.axes[1] : program.vertical;
    if (up == across) up = across == 'y' ? 'x' : 'y';
    return [across, up];
  }

  /// What a surface gives, which stands on the upright axis in space.
  String _surfaceOutput(GraphProgram program) {
    for (final r in program.relations) {
      if (r != null && r.kind == RelationKind.explicit) return r.output ?? 'z';
    }
    return 'z';
  }

  Widget _functionsTab(BuildContext context) {
    final strings = geometryStrings(context);
    final program = _program;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var k = 0; k < rows.length; k++) _row(context, k, program),
        if (rows.length < GraphSpec.maxFunctions)
          Wrap(
            children: [
              TextButton.icon(
                onPressed: () => setState(_add),
                icon: const Icon(Icons.add, size: 18),
                label: Text(strings.fnAddFunction),
              ),
              // The editor steps aside, a written function is circled on the page and read, and
              // the editor comes back with it.
              if (OcrService.isSupported)
                TextButton.icon(
                  onPressed: _anyBad || _texts.where((t) => t.isNotEmpty).length >= GraphSpec.maxFunctions
                      ? null
                      : () => Navigator.pop(context, _fromInk),
                  icon: const Icon(Icons.gesture, size: 18),
                  label: Text(strings.fnAddFromInk),
                ),
            ],
          ),
        // Which letters run along the axes, on a plane or in space; every other one is a number
        // set with a slider.
        if (program.variables.isNotEmpty) ...[
          const SizedBox(height: Spacing.sm),
          Builder(
            builder: (context) {
              final slots = _axisLetters(program);
              return AxesBoard(
                title: strings.fnAxisVariables,
                hint: strings.fnAxesDragHint,
                threeD: spec.threeD,
                // The letters keep their axes only where there are as many: starting afresh.
                onThreeD: (on) => _apply(() => spec = spec.copyWith(threeD: on, axes: const [])),
                slots: slots,
                letters: {...program.variables, ...slots}.toList()..sort(),
                fixed: spec.threeD ? _surfaceOutput(program) : null,
                onAssign: (slot, letter) => _apply(() {
                  final axes = [...slots];
                  final other = 1 - slot;
                  // A letter that comes from the other axis changes places with this one.
                  if (axes[other] == letter) axes[other] = axes[slot];
                  axes[slot] = letter;
                  spec = spec.copyWith(axes: axes);
                }),
              );
            },
          ),
        ],
        if (program.parameters.isNotEmpty) ...[
          const SizedBox(height: Spacing.sm),
          Text(strings.fnParameters, style: context.text.titleSmall),
          for (final name in program.parameters) _slider(context, name),
        ],
        const SizedBox(height: Spacing.sm),
        Text(
          strings.fnSyntaxHelp,
          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: Spacing.sm),
      ],
    );
  }

  Widget _row(BuildContext context, int k, GraphProgram program) {
    final strings = geometryStrings(context);
    final row = rows[k];
    final relation = program.relations[k];
    final plain = relation != null && relation.kind == RelationKind.explicit && !relation.isInequality;
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Colour and pattern of this curve, right under its dot.
          _styleButton(
            context,
            tooltip: strings.fnCurveStyle,
            style: row.settings.style,
            onChanged: (style) => _apply(() => row.settings = row.settings.copyWith(style: style)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The statement as the graph will write it, while it is typed.
                MathField(
                  controller: row.field,
                  functions: {
                    for (var j = 0; j < program.names.length; j++)
                      if (j != k && program.relations[j]?.kind == RelationKind.explicit)
                        program.names[j],
                  },
                  autofocus: k == rows.length - 1 && row.field.text.isEmpty,
                  hintText: strings.fnExpressionHint,
                  errorText: _bad(k) ? strings.fnInvalid : null,
                  onChanged: (_) => _apply(),
                  onSubmitted: (_) {
                    if (!_anyBad) Navigator.pop(context, true);
                  },
                ),
              ],
            ),
          ),
          if (plain)
            Builder(
              builder: (anchor) => IconButton(
                tooltip: strings.fnOptions,
                isSelected: row.settings.derivative || row.settings.area,
                icon: const Icon(Icons.tune, size: 20),
                onPressed: () => showAnchoredPopover<void>(
                  context: context,
                  anchorContext: anchor,
                  width: 300,
                  builder: (_) => StatefulBuilder(
                    builder: (_, refresh) => _functionOptions(context, row, refresh),
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: strings.fnRemoveFunction,
            icon: const Icon(Icons.close, size: 20),
            onPressed: () => _apply(() {
              rows.removeAt(k).field.dispose();
              if (rows.isEmpty) _add();
            }),
          ),
        ],
      ),
    );
  }

  Widget _functionOptions(BuildContext context, _FunctionRow row, StateSetter refresh) {
    final strings = geometryStrings(context);
    void change(GraphFunction next) {
      refresh(() {});
      _apply(() => row.settings = next);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: row.settings.derivative,
          onChanged: (v) => change(row.settings.copyWith(derivative: v)),
          title: Text(strings.fnDerivative),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: row.settings.area,
          onChanged: (v) => change(row.settings.copyWith(area: v)),
          title: Text(strings.fnArea),
        ),
        if (row.settings.area)
          Row(
            children: [
              Expanded(
                child: NumberField(
                  label: strings.fnAreaFrom,
                  value: row.settings.areaFrom,
                  onChanged: (v) {
                    if (v != null) change(row.settings.copyWith(areaFrom: v));
                  },
                ),
              ),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: NumberField(
                  label: strings.fnAreaTo,
                  value: row.settings.areaTo,
                  onChanged: (v) {
                    if (v != null) change(row.settings.copyWith(areaTo: v));
                  },
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _slider(BuildContext context, String name) {
    final strings = geometryStrings(context);
    final p = spec.params[name] ?? const GraphParam();
    void set(GraphParam next) =>
        _apply(() => spec = carryPins(spec, spec.copyWith(params: {...spec.params, name: next})));
    return Row(
      children: [
        SizedBox(
          width: 86,
          child: Text('$name = ${formatValue(p.value)}', style: context.text.bodyMedium),
        ),
        Expanded(
          child: Slider(
            value: p.value.clamp(p.min, p.max),
            min: p.min,
            max: p.max,
            // Locked: the value stands, here as on the graph.
            onChanged: p.locked
                ? null
                : (v) {
                    // To a hundredth of the range: numbers a person would set.
                    final step = (p.max - p.min) / 100;
                    set(p.copyWith(value: (p.min + ((v - p.min) / step).roundToDouble() * step).clamp(p.min, p.max)));
                  },
          ),
        ),
        IconButton(
          tooltip: p.locked ? strings.fnUnlockParam : strings.fnLockParam,
          isSelected: p.locked,
          icon: const Icon(Icons.lock_open_outlined, size: 18),
          selectedIcon: const Icon(Icons.lock, size: 18),
          onPressed: () => set(p.copyWith(locked: !p.locked)),
        ),
        Builder(
          builder: (anchor) => IconButton(
            tooltip: strings.fnParamRange,
            icon: const Icon(Icons.settings_ethernet, size: 18),
            onPressed: () => showAnchoredPopover<void>(
              context: context,
              anchorContext: anchor,
              width: 260,
              builder: (_) {
                var range = spec.params[name] ?? const GraphParam();
                void limits({double? min, double? max}) {
                  final lo = min ?? range.min, hi = max ?? range.max;
                  if (!(hi > lo) || lo.abs() > 1e6 || hi.abs() > 1e6) return;
                  range = GraphParam(value: range.value.clamp(lo, hi), min: lo, max: hi);
                  set(range);
                }

                return Row(
                  children: [
                    Expanded(
                      child: NumberField(
                        label: strings.fnParamMin,
                        value: range.min,
                        onChanged: (v) => limits(min: v),
                      ),
                    ),
                    const SizedBox(width: Spacing.md),
                    Expanded(
                      child: NumberField(
                        label: strings.fnParamMax,
                        value: range.max,
                        onChanged: (v) => limits(max: v),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _styleButton(
    BuildContext context, {
    required String tooltip,
    required GeoStyle style,
    required ValueChanged<GeoStyle> onChanged,
  }) => Builder(
    builder: (anchor) => IconButton(
      tooltip: tooltip,
      icon: GraphStyleDot(style: style),
      onPressed: () {
        var shown = style;
        showAnchoredPopover<void>(
          context: context,
          anchorContext: anchor,
          width: 300,
          builder: (_) => StatefulBuilder(
            builder: (_, refresh) => GeometryStylePicker(
              canvas: widget.canvas,
              style: shown,
              onChanged: (next) {
                refresh(() => shown = next);
                onChanged(next);
              },
            ),
          ),
        );
      },
    ),
  );

  // ---------------------------------------------------------------- axes and style

  void _range({double? xMin, double? xMax, double? yMin, double? yMax, double? zMin, double? zMax}) {
    final a = xMin ?? spec.xMin, b = xMax ?? spec.xMax;
    final c = yMin ?? spec.yMin, d = yMax ?? spec.yMax;
    final e = zMin ?? spec.zMin, f = zMax ?? spec.zMax;
    if (!GraphSpec.validRange(a, b) || !GraphSpec.validRange(c, d) || !GraphSpec.validRange(e, f)) {
      return;
    }
    _apply(() => spec = spec.copyWith(xMin: a, xMax: b, yMin: c, yMax: d, zMin: e, zMax: f));
  }

  Widget _axesTab(BuildContext context) {
    final strings = geometryStrings(context);
    Widget toggle(String label, bool value, GraphSpec Function(bool) change) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      value: value,
      onChanged: (v) => _apply(() => spec = change(v)),
      title: Text(label),
    );
    Widget number(String label, double value, void Function(double) set) => Expanded(
      child: NumberField(
        key: ValueKey((label, rangeRevision)),
        label: label,
        value: value,
        onChanged: (v) {
          if (v != null) set(v);
        },
      ),
    );
    void view(GraphSpec next) => _apply(() {
      spec = next;
      rangeRevision++;
    });
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            number(strings.fnXMin, spec.xMin, (v) => _range(xMin: v)),
            const SizedBox(width: Spacing.md),
            number(strings.fnXMax, spec.xMax, (v) => _range(xMax: v)),
          ],
        ),
        const SizedBox(height: Spacing.md),
        Row(
          children: [
            number(strings.fnYMin, spec.yMin, (v) => _range(yMin: v)),
            const SizedBox(width: Spacing.md),
            number(strings.fnYMax, spec.yMax, (v) => _range(yMax: v)),
          ],
        ),
        if (spec.threeD) ...[
          const SizedBox(height: Spacing.md),
          Row(
            children: [
              number(strings.fnZMin, spec.zMin, (v) => _range(zMin: v)),
              const SizedBox(width: Spacing.md),
              number(strings.fnZMax, spec.zMax, (v) => _range(zMax: v)),
            ],
          ),
        ],
        const SizedBox(height: Spacing.sm),
        Wrap(
          spacing: Spacing.sm,
          children: [
            ActionChip(
              avatar: const Icon(Icons.fit_screen_outlined, size: 18),
              label: Text(strings.fnFit),
              onPressed: () => view(fitGraph(spec)),
            ),
            ActionChip(
              avatar: const Icon(Icons.aspect_ratio, size: 18),
              label: Text(strings.fnEqualScale),
              onPressed: () {
                // One unit is as long on one axis as on the other.
                final half = (spec.xMax - spec.xMin) / 2 * spec.size.height / spec.size.width;
                final mid = (spec.yMin + spec.yMax) / 2;
                view(spec.copyWith(yMin: mid - half, yMax: mid + half));
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.restart_alt, size: 18),
              label: Text(strings.fnResetView),
              onPressed: () {
                const usual = GraphSpec();
                final half = (usual.xMax - usual.xMin) / 2 * spec.size.height / spec.size.width;
                view(
                  spec.copyWith(
                    xMin: usual.xMin,
                    xMax: usual.xMax,
                    yMin: -half,
                    yMax: half,
                    zMin: usual.zMin,
                    zMax: usual.zMax,
                    yaw: usual.yaw,
                    pitch: usual.pitch,
                  ),
                );
              },
            ),
          ],
        ),
        const Divider(),
        Row(
          children: [
            _styleButton(
              context,
              tooltip: strings.fnAxisStyle,
              style: axes,
              onChanged: (style) => _apply(() => axes = style),
            ),
            Expanded(child: Text(strings.fnAxisStyle)),
            _styleButton(
              context,
              tooltip: strings.fnBackground,
              style: GeoStyle(color: spec.background == 0 ? 0xFFFFFFFF : spec.background),
              onChanged: (style) => _apply(() => spec = spec.copyWith(background: style.color)),
            ),
            Text(strings.fnBackground),
            if (spec.background != 0)
              IconButton(
                tooltip: strings.fnNoBackground,
                icon: const Icon(Icons.format_color_reset_outlined, size: 20),
                onPressed: () => _apply(() => spec = spec.copyWith(background: 0)),
              ),
          ],
        ),
        toggle(strings.fnGrid, spec.grid, (v) => spec.copyWith(grid: v)),
        toggle(strings.fnNumbers, spec.numbers, (v) => spec.copyWith(numbers: v)),
        toggle(strings.fnLegend, spec.legend, (v) => spec.copyWith(legend: v)),
        toggle(strings.fnAxisNames, spec.axisNames, (v) => spec.copyWith(axisNames: v)),
        if (spec.axisNames && !spec.threeD)
          Padding(
            padding: const EdgeInsets.only(bottom: Spacing.sm),
            child: Row(
              children: [
                for (final horizontal in [true, false]) ...[
                  if (!horizontal) const SizedBox(width: Spacing.md),
                  Expanded(
                    child: TextFormField(
                      initialValue: horizontal ? spec.xName : spec.yName,
                      inputFormatters: [LengthLimitingTextInputFormatter(16)],
                      decoration: InputDecoration(
                        labelText: horizontal ? strings.fnXName : strings.fnYName,
                        hintText: strings.fnAutomatic,
                        isDense: true,
                      ),
                      onChanged: (v) => _apply(
                        () => spec = horizontal
                            ? spec.copyWith(xName: v.trim())
                            : spec.copyWith(yName: v.trim()),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (!spec.threeD) ...[
          toggle(strings.fnPoints, spec.points, (v) => spec.copyWith(points: v)),
          toggle(strings.fnHoles, spec.holes, (v) => spec.copyWith(holes: v)),
        ],
        toggle(strings.fnLockGraph, spec.locked, (v) => spec.copyWith(locked: v)),
        const SizedBox(height: Spacing.sm),
      ],
    );
  }
}

/// A field for one number, with a decimal point or comma. Reports null while what it holds is
/// not a number.
class NumberField extends StatefulWidget {
  const NumberField({super.key, required this.label, required this.value, required this.onChanged});

  final String label;
  final double value;
  final ValueChanged<double?> onChanged;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  static String _show(double v) => v.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
  late final field = TextEditingController(text: _show(widget.value));

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: field,
    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-−]'))],
    decoration: InputDecoration(labelText: widget.label, isDense: true),
    onChanged: (text) {
      final v = double.tryParse(text.trim().replaceAll(',', '.').replaceAll('−', '-'));
      widget.onChanged(v != null && v.isFinite ? v : null);
    },
  );
}

/// A statement typeset the way a graph writes it.
class MathView extends StatelessWidget {
  const MathView({super.key, required this.relation, required this.name, required this.color, this.size = 15});

  final Relation relation;
  final String name;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _MathPainter(relation, name, color, size),
    size: _MathPainter(relation, name, color, size).measure(),
  );
}

class _MathPainter extends CustomPainter {
  const _MathPainter(this.relation, this.name, this.color, this.size);

  final Relation relation;
  final String name;
  final Color color;
  final double size;

  Size measure() {
    final recorder = ui.PictureRecorder();
    final box = layoutRelation(Canvas(recorder), relation, name, color, size: size);
    final measured = Size(box.width, box.height);
    box.dispose();
    recorder.endRecording().dispose();
    return measured;
  }

  @override
  void paint(Canvas canvas, Size area) {
    final box = layoutRelation(canvas, relation, name, color, size: size);
    box.paint(canvas, Offset.zero);
    box.dispose();
  }

  @override
  bool shouldRepaint(_MathPainter old) =>
      !identical(old.relation, relation) || old.name != name || old.color != color || old.size != size;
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
    final readable = [
      for (final c in cleaned)
        // Something of x: a bare number or word is more likely a misreading than a constant, and
        // so is a statement full of letters that would all become sliders.
        if (readableStatement(c)) c,
    ];
    // A letter that would become a slider is more often a misread digit (a 2 taken for a z) than
    // meant: readings without one come first.
    bool bare(String c) => GraphProgram.of([c]).parameters.isEmpty;
    final ordered = [...readable.where(bare), ...readable.where((c) => !bare(c))];
    // Other readings are worth showing only if they are the same kind of statement as the
    // best one: next to "f(x) = …", a "5(x) = …" is a misread name, not another function.
    RelationKind? kind(String c) => GraphProgram.of([c]).relations.single?.kind;
    final valid = [
      for (final c in ordered)
        if (kind(c) == kind(ordered.first)) c,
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

/// Whether [text] is a statement a graph can draw that is plausibly what was written: it is
/// understood, is about x, and has at most two other letters in it.
bool readableStatement(String text) {
  if (!text.toLowerCase().contains('x')) return false;
  if (compileFunction(text) != null) return true;
  final program = GraphProgram.of([text]);
  return program.relations.single != null && program.parameters.length <= 2;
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
    final program = GraphProgram.of([text]);
    final relation = text.isEmpty ? null : program.relations.single;
    final valid = relation != null;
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
              // The reading written out as mathematics: a lost power or fraction shows at once.
              MathField(
                controller: field,
                autofocus: true,
                hintText: strings.fnExpressionHint,
                errorText: text.isNotEmpty && !valid ? strings.fnInvalid : null,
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
              ChoiceChip(
                avatar: Icon(graphToolIcon(GraphTool.edit), size: 18),
                label: Text(graphToolLabel(strings, GraphTool.edit)),
                selected: canvas.cursorActive,
                onSelected: (_) => canvas.setGraphTool(GraphTool.edit),
              ),
              ChoiceChip(
                avatar: Icon(graphToolIcon(GraphTool.create), size: 18),
                label: Text(graphToolLabel(strings, GraphTool.create)),
                selected: canvas.graphTool == GraphTool.create,
                onSelected: (_) => canvas.setGraphTool(GraphTool.create),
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
