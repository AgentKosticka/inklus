// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/inklus_colors.dart';
import '../theme/tokens.dart';

/// Which letter of a graph's statements runs along which axis, shown as the axes themselves:
/// a small picture of the plane (or of space) with a place at the end of every axis, and the
/// letters that are left over underneath, where they are numbers to slide. A letter is dragged
/// onto an axis, or an axis is tapped to pick its letter from a list. The switch between the
/// plane and space sits on top, since it decides how many axes there are to fill.
class AxesBoard extends StatefulWidget {
  const AxesBoard({
    super.key,
    required this.title,
    required this.hint,
    required this.threeD,
    required this.onThreeD,
    required this.slots,
    required this.letters,
    required this.onAssign,
    this.fixed,
  });

  final String title, hint;
  final bool threeD;
  final ValueChanged<bool> onThreeD;

  /// The letters on the axes that can be chosen: across and up on a plane, the two axes of the
  /// floor in space.
  final List<String> slots;

  /// Every letter the statements use.
  final List<String> letters;

  /// In space, what stands on the upright axis: what the surface gives. Not chosen here.
  final String? fixed;
  final void Function(int slot, String letter) onAssign;

  @override
  State<AxesBoard> createState() => _AxesBoardState();
}

class _AxesBoardState extends State<AxesBoard> {
  static const _height = 132.0;

  String get title => widget.title;
  String get hint => widget.hint;
  bool get threeD => widget.threeD;
  ValueChanged<bool> get onThreeD => widget.onThreeD;
  List<String> get slots => widget.slots;
  List<String> get letters => widget.letters;
  String? get fixed => widget.fixed;
  void Function(int slot, String letter) get onAssign => widget.onAssign;

  /// The places at the ends of the axes, to find the one a letter is let go over.
  final _slotKeys = [GlobalKey(), GlobalKey()];
  final _area = GlobalKey();

  /// The letter in hand, where it is (on the screen), and the axis it is over.
  String? _held;
  Offset _at = Offset.zero;
  int? _over;

  int? _slotAt(Offset global) {
    for (var k = 0; k < _slotKeys.length; k++) {
      final box = _slotKeys[k].currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      final rect = (box.localToGlobal(Offset.zero) & box.size).inflate(14);
      if (rect.contains(global)) return k;
    }
    return null;
  }

  void _drag(String letter, Offset global) => setState(() {
    _held = letter;
    _at = global;
    _over = _slotAt(global);
  });

  void _drop(String letter, Offset global) {
    final slot = _slotAt(global);
    setState(() {
      _held = null;
      _over = null;
    });
    if (slot != null && slot < slots.length && slots[slot] != letter) onAssign(slot, letter);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final held = _held;
    final area = _area.currentContext?.findRenderObject() as RenderBox?;
    final rest = [
      for (final l in letters)
        if (!slots.contains(l) && l != fixed) l,
    ];
    return Stack(
      key: _area,
      clipBehavior: Clip.none,
      children: [
        _content(context, rest),
        // The letter in hand follows the finger, above everything.
        if (held != null && area != null && area.attached)
          Positioned(
            left: area.globalToLocal(_at).dx - 20,
            top: area.globalToLocal(_at).dy - 40,
            child: IgnorePointer(
              child: Material(
                color: Colors.transparent,
                elevation: 4,
                borderRadius: BorderRadius.circular(10),
                child: _Tile(letter: held, color: colors.primaryContainer, lit: true),
              ),
            ),
          ),
      ],
    );
  }

  Widget _content(BuildContext context, List<String> rest) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: context.text.titleSmall)),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: const [
                ButtonSegment(value: false, label: Text('2D')),
                ButtonSegment(value: true, label: Text('3D')),
              ],
              selected: {threeD},
              onSelectionChanged: (picked) => onThreeD(picked.single),
            ),
          ],
        ),
        const SizedBox(height: Spacing.sm),
        Container(
          height: _height,
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: Radii.mdAll,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth;
              // Where the axes meet and where each one ends; a slot sits at every end.
              final origin = threeD ? Offset(w * 0.42, _height - 52) : const Offset(52, _height - 30);
              final ends = threeD
                  ? [Offset(w * 0.42 - 92, _height - 22), Offset(w * 0.42 + 120, _height - 22)]
                  : [Offset(w - 78, _height - 30), const Offset(52, 26)];
              final up = Offset(origin.dx, 26);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _AxesPainter(
                        origin: origin,
                        ends: threeD ? [...ends, up] : ends,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  for (var k = 0; k < ends.length && k < slots.length; k++)
                    Positioned(
                      left: ends[k].dx + (threeD ? (k == 0 ? -46 : 6) : (k == 0 ? 8 : -20)),
                      top: ends[k].dy + (threeD ? -17 : (k == 0 ? -17 : -24)),
                      child: _Letter(
                        key: _slotKeys[k],
                        letter: slots[k],
                        color: colors.primaryContainer,
                        lit: _over == k && _held != slots[k],
                        faded: _held == slots[k],
                        onDrag: _drag,
                        onDrop: _drop,
                        // Tapped: every letter, to pick the one for this axis.
                        menu: [
                          for (final l in letters)
                            if (l != slots[k]) (l, null, () => onAssign(k, l)),
                        ],
                      ),
                    ),
                  if (threeD)
                    Positioned(
                      left: up.dx + 8,
                      top: up.dy - 20,
                      child: _Tile(letter: fixed ?? 'z', color: colors.surfaceContainerHigh, muted: true),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: Spacing.sm),
        if (rest.isNotEmpty)
          Wrap(
            spacing: Spacing.sm,
            runSpacing: Spacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.tune, size: 16, color: colors.onSurfaceVariant),
              for (final letter in rest)
                _Letter(
                  letter: letter,
                  color: colors.surfaceContainerHighest,
                  faded: _held == letter,
                  onDrag: _drag,
                  onDrop: _drop,
                  // Tapped: the axes it can go to.
                  menu: [
                    for (var k = 0; k < slots.length; k++)
                      (
                        '$letter  ⇄  ${slots[k]}',
                        (threeD ? const [Icons.south_west, Icons.south_east] : const [Icons.arrow_forward, Icons.arrow_upward])[k],
                        () => onAssign(k, letter),
                      ),
                  ],
                ),
            ],
          ),
        Padding(
          padding: const EdgeInsets.only(top: Spacing.xs),
          child: Text(hint, style: context.text.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
        ),
      ],
    );
  }
}

/// A letter as it is moved about: a small tile.
class _Tile extends StatelessWidget {
  const _Tile({required this.letter, required this.color, this.muted = false, this.lit = false});

  final String letter;
  final Color color;
  final bool muted, lit;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // (No alignment on the box itself: that would stretch it as wide as it is allowed to be.)
    return Container(
      constraints: const BoxConstraints(minWidth: 40, minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: lit ? colors.primary : colors.outlineVariant, width: lit ? 2 : 1),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          letter,
          style: TextStyle(
            fontFamily: 'Lora',
            fontStyle: FontStyle.italic,
            fontSize: 18,
            color: muted ? colors.onSurfaceVariant : colors.onSurface,
          ),
        ),
      ),
    );
  }
}

/// A letter that can be picked up: dragged to an axis, or tapped for a list of where it can go.
///
/// It takes the press for itself at once. The editor around it scrolls, and a letter that is
/// carried upwards must not scroll the editor instead.
class _Letter extends StatefulWidget {
  const _Letter({
    super.key,
    required this.letter,
    required this.color,
    required this.onDrag,
    required this.onDrop,
    required this.menu,
    this.lit = false,
    this.faded = false,
  });

  final String letter;
  final Color color;
  final bool lit, faded;
  final void Function(String letter, Offset global) onDrag, onDrop;
  final List<(String, IconData?, VoidCallback)> menu;

  @override
  State<_Letter> createState() => _LetterState();
}

class _LetterState extends State<_Letter> {
  Offset? _down;
  bool _moved = false;

  Future<void> _showMenu(Offset global) async {
    if (widget.menu.isEmpty) return;
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final picked = await showMenu<int>(
      context: context,
      position: RelativeRect.fromRect(global & Size.zero, Offset.zero & overlay.size),
      items: [
        for (var k = 0; k < widget.menu.length; k++)
          PopupMenuItem(
            value: k,
            child: Row(
              children: [
                if (widget.menu[k].$2 case final icon?) ...[Icon(icon, size: 18), const SizedBox(width: Spacing.sm)],
                Text(
                  widget.menu[k].$1,
                  style: const TextStyle(fontFamily: 'Lora', fontStyle: FontStyle.italic, fontSize: 18),
                ),
              ],
            ),
          ),
      ],
    );
    if (picked != null) widget.menu[picked].$3();
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    gestures: {
      EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
        EagerGestureRecognizer.new,
        (_) {},
      ),
    },
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        _down = e.position;
        _moved = false;
      },
      onPointerMove: (e) {
        final down = _down;
        if (down == null) return;
        if (!_moved && (e.position - down).distance < 8) return;
        _moved = true;
        widget.onDrag(widget.letter, e.position);
      },
      onPointerUp: (e) {
        if (_down == null) return;
        _down = null;
        if (_moved) {
          widget.onDrop(widget.letter, e.position);
        } else {
          _showMenu(e.position);
        }
      },
      onPointerCancel: (e) {
        if (_down != null && _moved) widget.onDrop(widget.letter, const Offset(-1e6, -1e6));
        _down = null;
      },
      child: Opacity(
        opacity: widget.faded ? 0.35 : 1,
        child: _Tile(letter: widget.letter, color: widget.color, lit: widget.lit),
      ),
    ),
  );
}

class _AxesPainter extends CustomPainter {
  const _AxesPainter({required this.origin, required this.ends, required this.color});

  final Offset origin;
  final List<Offset> ends;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final head = Paint()..color = color;
    for (final end in ends) {
      canvas.drawLine(origin, end, line);
      final along = end - origin;
      if (along.distance < 1) continue;
      final unit = along / along.distance, side = Offset(-unit.dy, unit.dx);
      canvas.drawPath(
        Path()
          ..moveTo(end.dx, end.dy)
          ..lineTo(end.dx - unit.dx * 9 + side.dx * 4, end.dy - unit.dy * 9 + side.dy * 4)
          ..lineTo(end.dx - unit.dx * 9 - side.dx * 4, end.dy - unit.dy * 9 - side.dy * 4)
          ..close(),
        head,
      );
    }
  }

  @override
  bool shouldRepaint(_AxesPainter old) => old.origin != origin || old.color != color || old.ends.length != ends.length;
}
