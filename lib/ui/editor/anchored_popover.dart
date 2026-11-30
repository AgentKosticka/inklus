// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';

/// Sample [builder] on a floating card ** anchored ** under the widget of [anchorContext] (e.g.
/// tool button). Closed at play outside or with back. Returns the value with which you do
/// `Navigator.pop`.
///
/// It's used for the options of each tool: so they don't have a fixed bar and the canvas's free (
/// GoodNotes/ Notability).
Future<T?> showAnchoredPopover<T>({
  required BuildContext context,
  BuildContext? anchorContext,
  Rect? anchorRect,
  required WidgetBuilder builder,
  double width = Sizes.popoverWidth,
}) {
  // Anchored to a widget, or to a spot on the page ([anchorRect], in overlay coordinates) when
  // what was touched is not a widget, like a point of a construction.
  final box = anchorContext?.findRenderObject() as RenderBox?;
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
  Rect anchor = anchorRect ?? Rect.zero;
  if (box != null && overlay != null) {
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    anchor = topLeft & box.size;
  }

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    // The page steps back a little while the popover is up, and stays readable.
    barrierColor: context.inklus.scrimPopover,
    transitionDuration: Motion.normal,
    pageBuilder: (dialogContext, _, _) {
      final screen = MediaQuery.sizeOf(dialogContext);
      final w = width.clamp(200.0, screen.width - 2 * Spacing.sm);
      final left = (anchor.center.dx - w / 2)
          .clamp(Spacing.sm, screen.width - w - Spacing.sm);
      // Below the anchor, but never so low that the popover has no room.
      final top = (anchor.bottom + Spacing.sm).clamp(Spacing.sm, screen.height - 220);
      return Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            width: w,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: (screen.height - top - Spacing.lg).clamp(160.0, 720.0),
              ),
              child: Material(
                color: dialogContext.inklus.popover,
                elevation: Elevations.popover,
                shadowColor: dialogContext.inklus.shadow,
                shape: dialogContext.surfaceShape(),
                clipBehavior: Clip.antiAlias,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(Spacing.lg),
                  child: builder(dialogContext),
                ),
              ),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.96, end: 1.0).animate(curved),
          alignment: Alignment.topCenter,
          child: child,
        ),
      );
    },
  );
}
