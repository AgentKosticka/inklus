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
    color: context.inklus.floating,
    elevation: Elevations.floating,
    shadowColor: context.inklus.shadow,
    clipBehavior: Clip.antiAlias,
    shape: context.surfaceShape(),
    child: Padding(padding: padding, child: child),
  );
}

/// One action of a [FloatingBar]: an icon that says what it does when held or hovered.
class FloatingBarAction extends StatelessWidget {
  const FloatingBarAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.iconSize = 22,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final double iconSize;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onTap,
    icon: Icon(icon, size: iconSize, color: color ?? context.colors.onSurfaceVariant),
  );
}
