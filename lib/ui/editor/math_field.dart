// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/math_expr.dart';
import '../canvas/geometry_visuals.dart';
import '../canvas/math_text.dart';
import '../theme/tokens.dart';

/// A field for a formula that shows it as mathematics while it is typed: `sqrt` becomes a root
/// sign with the cursor under it, `/` a fraction, `^` a raised power, the way a graphing
/// calculator does.
///
/// What is edited is still plain text in [controller] (the text the function parser reads), so
/// the keyboard, pasting and everything that reads the controller work as with any text field.
/// The text is typeset on every change, with a place to be filled in where something is still
/// missing, and the cursor is drawn where its place in the text lies in the formula. Two buttons
/// move the cursor left and right, since a formula has no arrow keys on a tablet.
class MathField extends StatefulWidget {
  const MathField({
    super.key,
    required this.controller,
    this.functions = const {},
    this.autofocus = false,
    this.hintText,
    this.errorText,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;

  /// Names of the other functions of the graph, which the formula may call.
  final Set<String> functions;
  final bool autofocus;
  final String? hintText, errorText;
  final ValueChanged<String>? onChanged, onSubmitted;

  @override
  State<MathField> createState() => _MathFieldState();
}

class _MathFieldState extends State<MathField> {
  final focus = FocusNode();
  final scroll = ScrollController();
  Timer? blink;
  bool caretOn = true;

  static const _size = 19.0;
  static const _pad = EdgeInsets.symmetric(horizontal: 12, vertical: 8);

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    focus.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(MathField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    blink?.cancel();
    focus.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    // The cursor shows at once after every key, then goes back to blinking.
    setState(() => caretOn = true);
  }

  void _focusChanged() {
    blink?.cancel();
    if (focus.hasFocus) {
      blink = Timer.periodic(const Duration(milliseconds: 530), (_) {
        if (mounted) setState(() => caretOn = !caretOn);
      });
    }
    if (mounted) setState(() => caretOn = true);
  }

  String get text => widget.controller.text;

  /// The place of the cursor in the text.
  int get offset {
    final at = widget.controller.selection.extentOffset;
    return at < 0 ? text.length : at.clamp(0, text.length);
  }

  void _moveTo(int at) {
    widget.controller.selection = TextSelection.collapsed(offset: at.clamp(0, text.length));
    if (!focus.hasFocus) focus.requestFocus();
  }

  /// The formula as it is shown, and where its cursor is; laid out at the origin.
  ({MathBox? box, TextPainter? plain, Size size, Rect caret}) _layout(Color color) {
    final relation = parseForDisplay(text, functions: widget.functions);
    if (relation != null) {
      final recorder = ui.PictureRecorder();
      final box = layoutTyped(Canvas(recorder), relation, color, size: _size);
      recorder.endRecording().dispose();
      final caret =
          MathCaret.rectFor(box, offset) ?? Rect.fromLTWH(box.width, 0, 1.5, box.height);
      return (box: box, plain: null, size: Size(box.width, box.height), caret: caret);
    }
    // Not a formula as it stands: shown as it was typed, so nothing typed is ever hidden.
    final plain = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: _size, fontFamily: 'SourceCodePro'),
      ),
      textDirection: ui.TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final at = plain.getOffsetForCaret(TextPosition(offset: offset), Rect.zero);
    final height = plain.height > 0 ? plain.height : _size * 1.3;
    return (
      box: null,
      plain: plain,
      size: Size(plain.width, height),
      caret: Rect.fromLTWH(at.dx - 0.75, 0, 1.5, height),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final strings = geometryStrings(context);
    final error = widget.errorText;
    final laid = _layout(colors.onSurface);
    final size = Size(laid.size.width + 4, laid.size.height < 28 ? 28 : laid.size.height);
    final caretX = laid.caret.center.dx;
    laid.box?.dispose();
    laid.plain?.dispose();
    // Keeps the cursor in sight when the formula is wider than the field.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients) return;
      final view = scroll.position.viewportDimension, at = scroll.offset;
      if (caretX < at + 8) {
        scroll.jumpTo((caretX - 24).clamp(0.0, scroll.position.maxScrollExtent));
      } else if (caretX > at + view - 8) {
        scroll.jumpTo((caretX - view + 24).clamp(0.0, scroll.position.maxScrollExtent));
      }
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (e) {
                  final here = _layout(colors.onSurface);
                  final local =
                      e.localPosition - Offset(_pad.left - (scroll.hasClients ? scroll.offset : 0), _pad.top);
                  final at = here.box != null
                      ? MathCaret.offsetAt(here.box!, local)
                      : here.plain!.getPositionForOffset(local).offset;
                  here.box?.dispose();
                  here.plain?.dispose();
                  _moveTo(at ?? text.length);
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: _pad,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest.withValues(alpha: 0.6),
                    borderRadius: Radii.mdAll,
                    border: Border.all(
                      color: error != null
                          ? colors.error
                          : (focus.hasFocus ? colors.primary : colors.outlineVariant),
                      width: focus.hasFocus || error != null ? 1.6 : 1,
                    ),
                  ),
                  child: Stack(
                    children: [
                      // The text field that takes the typing. It is there, has the focus and the
                      // keyboard, and is not seen: what is seen is the formula over it.
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: 0,
                            child: TextField(
                              controller: widget.controller,
                              focusNode: focus,
                              autofocus: widget.autofocus,
                              autocorrect: false,
                              enableSuggestions: false,
                              showCursor: false,
                              maxLines: 1,
                              textInputAction: TextInputAction.done,
                              keyboardType: TextInputType.visiblePassword,
                              inputFormatters: [
                                LengthLimitingTextInputFormatter(maxStatementLength),
                              ],
                              decoration: const InputDecoration.collapsed(hintText: ''),
                              style: const TextStyle(fontSize: 1),
                              onChanged: widget.onChanged,
                              onSubmitted: widget.onSubmitted,
                            ),
                          ),
                        ),
                      ),
                      SingleChildScrollView(
                        controller: scroll,
                        scrollDirection: Axis.horizontal,
                        child: CustomPaint(
                          size: size,
                          painter: _FieldPainter(
                            text: text,
                            offset: offset,
                            functions: widget.functions,
                            color: colors.onSurface,
                            caret: focus.hasFocus && caretOn ? colors.primary : null,
                            hint: text.isEmpty ? widget.hintText : null,
                            hintColor: colors.onSurfaceVariant.withValues(alpha: 0.7),
                            size: _size,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: strings.fnCursorLeft,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_left),
              onPressed: offset > 0 ? () => _moveTo(offset - 1) : null,
            ),
            IconButton(
              tooltip: strings.fnCursorRight,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_right),
              onPressed: offset < text.length ? () => _moveTo(offset + 1) : null,
            ),
          ],
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 4),
            child: Text(error, style: TextStyle(color: colors.error, fontSize: 12)),
          ),
      ],
    );
  }
}

class _FieldPainter extends CustomPainter {
  const _FieldPainter({
    required this.text,
    required this.offset,
    required this.functions,
    required this.color,
    required this.caret,
    required this.hint,
    required this.hintColor,
    required this.size,
  });

  final String text;
  final int offset;
  final Set<String> functions;
  final Color color, hintColor;

  /// The colour of the cursor, or null while it is not shown.
  final Color? caret;
  final String? hint;
  final double size;

  @override
  void paint(Canvas canvas, Size area) {
    Rect cursor;
    final relation = parseForDisplay(text, functions: functions);
    if (relation != null) {
      final box = layoutTyped(canvas, relation, color, size: size);
      final top = (area.height - box.height) / 2;
      box.paint(canvas, Offset(0, top));
      cursor = (MathCaret.rectFor(box, offset) ?? Rect.fromLTWH(box.width, 0, 1.5, box.height))
          .shift(Offset(0, top));
      box.dispose();
    } else {
      final shown = text.isEmpty ? (hint ?? '') : text;
      final plain = TextPainter(
        text: TextSpan(
          text: shown,
          style: TextStyle(
            color: text.isEmpty ? hintColor : color,
            fontSize: text.isEmpty ? size * 0.8 : size,
            fontFamily: text.isEmpty ? null : 'SourceCodePro',
          ),
        ),
        textDirection: ui.TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final top = (area.height - plain.height) / 2;
      plain.paint(canvas, Offset(0, top));
      final at = text.isEmpty
          ? Offset.zero
          : plain.getOffsetForCaret(TextPosition(offset: offset), Rect.zero);
      cursor = Rect.fromLTWH(at.dx - 0.75, (area.height - size * 1.2) / 2, 1.5, size * 1.2);
      plain.dispose();
    }
    final shownCaret = caret;
    if (shownCaret != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(cursor.inflate(0.25), const Radius.circular(1)),
        Paint()..color = shownCaret,
      );
    }
  }

  @override
  bool shouldRepaint(_FieldPainter old) =>
      old.text != text ||
      old.offset != offset ||
      old.caret != caret ||
      old.color != color ||
      old.hint != hint ||
      old.functions.length != functions.length;
}
