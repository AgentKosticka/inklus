// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';

/// Restrue [builder] only when you change the value that returns [selector] (compared with `==`),
/// and with each notification of [listenable].
///
/// The [CanvasController] notify at each point of the figure and widgets that only show, for
/// example, the title or zoom should be so bad. Using records to select several values:
/// `(c.canUndo, c.canRedo)`.
class ControllerSelector<L extends Listenable, T> extends StatefulWidget {
  const ControllerSelector({
    super.key,
    required this.listenable,
    required this.selector,
    required this.builder,
  });

  final L listenable;
  final T Function(L listenable) selector;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<ControllerSelector<L, T>> createState() =>
      _ControllerSelectorState<L, T>();
}

class _ControllerSelectorState<L extends Listenable, T>
    extends State<ControllerSelector<L, T>> {
  late T _value;

  @override
  void initState() {
    super.initState();
    _value = widget.selector(widget.listenable);
    widget.listenable.addListener(_onChange);
  }

  @override
  void didUpdateWidget(covariant ControllerSelector<L, T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable != widget.listenable) {
      oldWidget.listenable.removeListener(_onChange);
      widget.listenable.addListener(_onChange);
    }
    _value = widget.selector(widget.listenable);
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    final next = widget.selector(widget.listenable);
    if (next != _value) setState(() => _value = next);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
}
