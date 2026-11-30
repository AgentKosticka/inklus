// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../logic/canvas_controller.dart';
import '../../models/image_item.dart';
import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';
import '../widgets/controller_selector.dart';
import '../widgets/floating_bar.dart';

/// What can be done with the picked picture: crop, lock in place, duplicate, delete.
///
/// It floats just above the picture (below when there is no room) and follows it as it is moved
/// or the page is scrolled. It is not a dialog: the page under it stays live, so a pen that starts
/// writing simply writes, and the menu goes away with the pick.
class ImageMenu extends StatelessWidget {
  const ImageMenu({super.key, required this.canvas});

  final CanvasController canvas;

  /// Room left above the picture for its rotate handle (stem plus knob).
  static const double _handleRoom = 56;

  @override
  Widget build(BuildContext context) {
    return ControllerSelector<CanvasController, (ImageItem?, Rect?, bool, bool)>(
      listenable: canvas,
      selector: (c) {
        final item = c.croppingImageId == null ? c.selectedImage : null;
        if (item == null) return (null, null, false, false);
        // The picture as it lies on the screen.
        final b = item.bounds;
        final onScreen = Rect.fromLTRB(
          b.left * c.scale + c.translate.dx,
          b.top * c.scale + c.translate.dy,
          b.right * c.scale + c.translate.dx,
          b.bottom * c.scale + c.translate.dy,
        );
        return (item, onScreen, item.locked, c.presentationMode);
      },
      builder: (context, state) {
        final (item, onScreen, locked, presenting) = state;
        final still = MediaQuery.disableAnimationsOf(context);
        return AnimatedSwitcher(
          duration: still ? Duration.zero : Motion.fast,
          reverseDuration: still ? Duration.zero : Motion.fast,
          transitionBuilder: (child, a) => _MenuTransition(animation: a, child: child),
          layoutBuilder: (current, previous) => Stack(
            fit: StackFit.expand,
            children: [...previous, ?current],
          ),
          child: item == null || onScreen == null || presenting
              ? const SizedBox.expand()
              : CustomSingleChildLayout(
                  key: ValueKey(item.id),
                  delegate: _AboveOrBelow(onScreen, locked ? Spacing.md : _handleRoom),
                  child: _Grow(
                    child: FloatingBar(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.xs,
                      vertical: Spacing.xxs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!locked)
                          FloatingBarAction(
                            icon: Icons.crop,
                            label: context.l10n.imgCrop,
                            onTap: () => canvas.beginImageCrop(item),
                          ),
                        FloatingBarAction(
                          icon: locked ? Icons.lock_open : Icons.lock_outline,
                          label: locked ? context.l10n.imgUnlock : context.l10n.imgLock,
                          onTap: () => canvas.setImageLocked(item, !locked),
                        ),
                        FloatingBarAction(
                          icon: Icons.copy_all_outlined,
                          label: context.l10n.libDuplicate,
                          onTap: () => canvas.duplicateImage(item),
                        ),
                        FloatingBarAction(
                          icon: Icons.delete_outline,
                          label: context.l10n.edDeleteImage,
                          color: context.inklus.danger,
                          onTap: () => canvas.removeImage(item),
                        ),
                      ],
                    ),
                  )),
                ),
        );
      },
    );
  }
}

/// Centres the menu over [anchor], [gap] above it; below when it would leave the top of the page
/// view, and always inside the view.
class _AboveOrBelow extends SingleChildLayoutDelegate {
  _AboveOrBelow(this.anchor, this.gap);

  final Rect anchor;
  final double gap;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen().deflate(const EdgeInsets.all(Spacing.sm));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    const edge = Spacing.sm;
    final maxX = max(edge, size.width - childSize.width - edge);
    final maxY = max(edge, size.height - childSize.height - edge);
    final x = (anchor.center.dx - childSize.width / 2).clamp(edge, maxX);
    var y = anchor.top - gap - childSize.height;
    if (y < edge) y = anchor.bottom + Spacing.lg;
    // A picture taller than the view: keep the menu on screen, over the picture.
    return Offset(x, y.clamp(edge, maxY));
  }

  @override
  bool shouldRelayout(_AboveOrBelow old) => old.anchor != anchor || old.gap != gap;
}

/// Hands the switcher's animation down to [_Grow], which sits where the menu is laid out.
class _MenuTransition extends InheritedWidget {
  const _MenuTransition({required this.animation, required super.child});

  final Animation<double> animation;

  @override
  bool updateShouldNotify(_MenuTransition old) => old.animation != animation;
}

/// Fades the menu in while it grows from the edge nearest its picture, and back the same way.
class _Grow extends StatelessWidget {
  const _Grow({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final a = context.dependOnInheritedWidgetOfExactType<_MenuTransition>()?.animation;
    if (a == null) return child;
    return FadeTransition(
      opacity: a,
      child: ScaleTransition(
        scale: Tween(begin: 0.94, end: 1.0).animate(
          CurvedAnimation(parent: a, curve: Curves.easeOutCubic),
        ),
        alignment: Alignment.bottomCenter,
        child: child,
      ),
    );
  }
}
