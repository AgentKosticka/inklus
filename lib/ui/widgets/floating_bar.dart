// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';

/// The one look of everything that floats over the page: the geometry bar, the selection bar,
/// the audio bar, the zoom and page pills. Same surface, border, corners and shadow as the main
/// toolbar, so they read as parts of it.
class FloatingBar extends StatelessWidget {
  const FloatingBar({super.key, required this.child, this.padding = EdgeInsets.zero});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Material(
    color: context.inklus.toolbar,
    elevation: Elevations.floating,
    shadowColor: context.inklus.shadow,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: Radii.xlAll,
      side: BorderSide(color: context.inklus.toolbarBorder),
    ),
    child: Padding(padding: padding, child: child),
  );
}
