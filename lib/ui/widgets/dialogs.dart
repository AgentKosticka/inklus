// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../theme/inklus_colors.dart';

/// Reusable dialogues (before there were several copies about identical and none of them released
/// their TextEditingController).

/// Ask the user for text. Returns null if cancelled.
///
/// [secondaryLabel]/[secondaryValue]: Alternative left button (e.g. "No password" → '), instead of
/// "Cancel" → null.
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  String? hint,
  String initialValue = '',
  bool obscure = false,
  String? confirmLabel,
  String? cancelLabel,
  String? secondaryLabel,
  String? secondaryValue,
  bool multiline = false,
  TextInputType? keyboardType,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextPromptDialog(
      title: title,
      hint: hint,
      initialValue: initialValue,
      obscure: obscure,
      confirmLabel: confirmLabel ?? context.l10n.commonOk,
      cancelLabel: secondaryLabel ?? cancelLabel ?? context.l10n.commonCancel,
      cancelValue: secondaryLabel != null ? secondaryValue : null,
      multiline: multiline,
      keyboardType: keyboardType,
    ),
  );
}

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.hint,
    required this.initialValue,
    required this.obscure,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.cancelValue,
    this.multiline = false,
    this.keyboardType,
  });

  final String title;
  final String? hint;
  final String initialValue;
  final bool obscure;
  final String confirmLabel;
  final String cancelLabel;
  final String? cancelValue;
  final bool multiline;
  final TextInputType? keyboardType;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _text =
      TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _text,
        autofocus: true,
        obscureText: widget.obscure,
        decoration: InputDecoration(hintText: widget.hint),
        keyboardType: widget.keyboardType,
        maxLines: widget.multiline ? null : 1,
        minLines: widget.multiline ? 2 : 1,
        onSubmitted: widget.multiline ? null : (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, widget.cancelValue),
          child: Text(widget.cancelLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _text.text),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Request confirmation. [destructive] The button uses the hazard color of the topic (delete,
/// empty). Returns true only if confirmed.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
  String? cancelLabel,
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancelLabel ?? context.l10n.commonCancel),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: context.inklus.danger,
                  foregroundColor: context.colors.onError,
                )
              : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel ?? context.l10n.commonOk),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Sample a modal performance indicator while running [task] and close it after its end (also if it
/// fails and the error spreads to the phone call).
Future<T> runWithLoading<T>(BuildContext context, Future<T> Function() task) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  unawaited(showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => const PopScope(
      canPop: false,
      child: Center(child: CircularProgressIndicator()),
    ),
  ));
  try {
    return await task();
  } finally {
    navigator.pop();
  }
}

/// A short notice (snackbar) only from the app: replace the previous one if there is.
void showSnack(
  BuildContext context,
  String message, {
  SnackBarAction? action,
  Duration? duration,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      action: action,
      duration: duration ?? const Duration(seconds: 4),
    ));
}
