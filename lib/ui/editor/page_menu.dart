// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';

import '../../logic/canvas_controller.dart';
import '../canvas/geometry_visuals.dart';
import '../theme/tokens.dart';

/// The menu of the page itself, opened where a finger or the pen was held on an empty place:
/// paste what was copied (centred on [world], the place that was held), or select everything.
Future<void> showPageMenu({
  required BuildContext context,
  required CanvasController canvas,
  required Offset global,
  Offset? world,
}) async {
  final overlayState = Overlay.maybeOf(context);
  if (overlayState == null) return;
  final strings = geometryStrings(context);
  final overlay = overlayState.context.findRenderObject()! as RenderBox;
  final pos = overlay.globalToLocal(global);
  PopupMenuItem<String> item(String value, IconData icon, String label, {bool enabled = true}) =>
      PopupMenuItem(
        value: value,
        enabled: enabled,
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
      item('paste', Icons.content_paste, strings.selPaste, enabled: canvas.hasClipboard),
      item('all', Icons.select_all, strings.ctxSelectAll),
    ],
  );
  switch (action) {
    case 'paste':
      canvas.pasteStrokes(at: world);
    case 'all':
      canvas.selectAll();
  }
}
