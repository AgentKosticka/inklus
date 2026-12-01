// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../services/model_downloads.dart';
import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';

/// Shows the two recognition downloads: how far each is, what it is for, and what is lost
/// without it. Each can be cancelled or removed, and fetched again. Closing the dialog leaves
/// the downloads running.
Future<void> showModelDownloads(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => const _ModelDownloadsDialog(),
);

class _ModelDownloadsDialog extends StatelessWidget {
  const _ModelDownloadsDialog();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final downloads = ModelDownloads.instance;
    return AlertDialog(
      title: Text(l10n.mdlTitle),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: ListenableBuilder(
            listenable: downloads,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.mdlIntro, style: context.text.bodyMedium),
                const SizedBox(height: Spacing.lg),
                _item(
                  context,
                  RecognitionModel.handwriting,
                  Icons.draw_outlined,
                  l10n.mdlHandwriting,
                  l10n.mdlHandwritingSource,
                  l10n.mdlHandwritingLose,
                ),
                const Divider(height: Spacing.xl),
                _item(
                  context,
                  RecognitionModel.math,
                  Icons.functions,
                  l10n.mdlMath,
                  l10n.mdlMathSource,
                  l10n.mdlMathLose,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }

  Widget _item(
    BuildContext context,
    RecognitionModel model,
    IconData icon,
    String title,
    String source,
    String lose,
  ) {
    final l10n = context.l10n;
    final downloads = ModelDownloads.instance;
    final status = downloads.status(model);
    final colors = Theme.of(context).colorScheme;
    final (state, stateColor) = switch (status) {
      ModelStatus.ready => (l10n.mdlReady, context.inklus.success),
      ModelStatus.downloading => (l10n.mdlDownloading, colors.primary),
      ModelStatus.failed => (l10n.mdlFailed, colors.error),
      ModelStatus.declined || ModelStatus.missing => (l10n.mdlDeclined, colors.onSurfaceVariant),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: colors.primary),
            const SizedBox(width: Spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.titleSmall),
                  Text(source, style: context.text.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                ],
              ),
            ),
            switch (status) {
              ModelStatus.downloading => TextButton(
                onPressed: () => downloads.decline(model),
                child: Text(l10n.mdlCancel),
              ),
              ModelStatus.ready => TextButton(
                onPressed: () => downloads.decline(model),
                child: Text(l10n.mdlRemove),
              ),
              _ => FilledButton.tonal(
                onPressed: () => downloads.start(model),
                child: Text(l10n.mdlDownload),
              ),
            },
          ],
        ),
        const SizedBox(height: Spacing.sm),
        if (status == ModelStatus.downloading)
          Padding(
            padding: const EdgeInsets.only(bottom: Spacing.sm),
            child: LinearProgressIndicator(value: downloads.progress(model)),
          ),
        Text(state, style: context.text.labelMedium?.copyWith(color: stateColor)),
        const SizedBox(height: Spacing.xs),
        // What cancelling costs, said before it is cancelled.
        Text(lose, style: context.text.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
      ],
    );
  }
}
