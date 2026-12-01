// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import '../../logic/derivation_check.dart';
import '../../logic/ink_memory.dart';
import '../../logic/math_ink.dart';
import '../canvas/geometry_visuals.dart';
import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';
import 'math_field.dart';

/// Shows a handwritten derivation line by line as it was read, with what the check makes of
/// every line next to the one above it. A line that was misread can be put right here; the check
/// follows as it is typed, and the app learns the handwriting from what is confirmed on closing.
Future<void> showStepCheck({
  required BuildContext context,
  required List<MathReading> lines,
}) async {
  final texts = await showDialog<List<String>>(
    context: context,
    builder: (_) => _StepCheckDialog(lines: lines),
  );
  if (texts == null) return;
  // What the lines turned out to say teaches how this hand writes them.
  final memory = await InkMemory.load();
  var learned = 0;
  for (var k = 0; k < lines.length && k < texts.length; k++) {
    learned += lines[k].teach(memory, texts[k]);
  }
  if (learned > 0) await memory.save();
}

class _StepCheckDialog extends StatefulWidget {
  const _StepCheckDialog({required this.lines});

  final List<MathReading> lines;

  @override
  State<_StepCheckDialog> createState() => _StepCheckDialogState();
}

class _StepCheckDialogState extends State<_StepCheckDialog> {
  late final fields = [
    for (final line in widget.lines)
      TextEditingController(text: line.readings.firstOrNull ?? ''),
  ];

  @override
  void dispose() {
    for (final f in fields) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = geometryStrings(context);
    final texts = [for (final f in fields) f.text];
    final checks = checkDerivation(texts);
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(strings.chkTitle),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fields.isEmpty ? strings.chkNothing : strings.chkHint,
                style: context.text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: Spacing.md),
              for (var k = 0; k < fields.length; k++) ...[
                MathField(controller: fields[k], onChanged: (_) => setState(() {})),
                _verdict(context, checks[k]),
                const SizedBox(height: Spacing.md),
              ],
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context, texts),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }

  Widget _verdict(BuildContext context, StepCheck check) {
    final strings = geometryStrings(context);
    final colors = Theme.of(context).colorScheme;
    final (icon, color, text) = switch (check.verdict) {
      StepVerdict.start => (Icons.flag_outlined, colors.onSurfaceVariant, strings.chkStart),
      StepVerdict.follows => (Icons.check_circle_outline, context.inklus.success, strings.chkFollows),
      StepVerdict.differs => (Icons.cancel_outlined, colors.error, strings.chkDiffers),
      StepVerdict.loses => (Icons.cancel_outlined, colors.error, strings.chkLoses),
      StepVerdict.gains => (Icons.cancel_outlined, colors.error, strings.chkGains),
      StepVerdict.unread => (Icons.help_outline, colors.onSurfaceVariant, strings.chkUnread),
      StepVerdict.unknown => (Icons.help_outline, colors.onSurfaceVariant, strings.chkUnknown),
    };
    return Padding(
      padding: const EdgeInsets.only(left: Spacing.sm, top: Spacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: Spacing.sm),
          Expanded(
            child: Text(
              check.detail.isEmpty ? text : '$text (${check.detail})',
              style: context.text.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
