// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/latex_math.dart';
import '../../logic/math_expr.dart';
import '../canvas/geometry_visuals.dart';
import '../canvas/math_text.dart';
import '../theme/tokens.dart';

/// What was last copied out of a function field: as it went to the clipboard, and as it was
/// typed. Pasted back into a field it is the typed text again, whatever LaTeX can carry of it.
(String, String)? _lastCopied;

/// [clipboard] as the text a function field holds.
String mathFromClipboard(String clipboard) {
  final copied = _lastCopied;
  if (copied != null && clipboard.trim() == copied.$1) return copied.$2;
  return pastedMath(clipboard);
}

/// Puts [text] on the clipboard as LaTeX, when it is a statement; as it is otherwise.
Future<void> copyMath(String text, {Set<String> functions = const {}}) async {
  final latex = mathToLatex(text, functions: functions) ?? text;
  _lastCopied = (latex, text);
  await Clipboard.setData(ClipboardData(text: latex));
}

/// The elements a formula is typed in, as `(from, to)` places in [text]: a function name with
/// its opening bracket (`abs(`), a sign written with two characters (`<=`), or one character.
/// The cursor rests only between elements and deleting takes a whole one, since what is seen is
/// the formula, in which `abs` or `≤` is one thing.
List<(int, int)> mathElements(String text) {
  final lower = text.toLowerCase();
  final out = <(int, int)>[];
  var i = 0;
  while (i < text.length) {
    var end = i + 1;
    final two = i + 2 <= text.length ? text.substring(i, i + 2) : '';
    if (two == '<=' || two == '>=' || two == '->' || two == '^(') {
      end = i + 2;
    } else if (MathInputFormatter._letter.hasMatch(text[i])) {
      for (final name in MathInputFormatter._wholeNames) {
        if (!lower.startsWith(name, i)) continue;
        end = i + name.length;
        if (end < text.length && text[end] == '(' && bracketedNames.contains(name)) end++;
        break;
      }
    }
    out.add((i, end));
    i = end;
  }
  return out;
}

/// The place the cursor may rest that is nearest to [offset] ([toward] 0), the next one to its
/// left (-1) or to its right (1).
int mathStop(String text, int offset, {int toward = 0}) {
  final at = offset.clamp(0, text.length);
  for (final (from, to) in mathElements(text)) {
    if (at < from || at > to) continue;
    if (toward < 0) {
      if (at > from) return from;
      continue;
    }
    if (toward > 0) {
      if (at < to) return to;
      continue;
    }
    if (at == from || at == to) return at;
    return at - from <= to - at ? from : to;
  }
  if (toward < 0) {
    var best = 0;
    for (final (from, _) in mathElements(text)) {
      if (from < at) best = from;
    }
    return best;
  }
  return toward > 0 ? text.length : at;
}

/// [text] with every power that is a bare number or letter put in brackets: `x^2` → `x^(2)`.
/// The meaning is the same; the cursor gets a place behind the power.
String bracketPowers(String text) => text.replaceAllMapped(
  RegExp(r'\^(-?(?:[0-9]+(?:[.,][0-9]+)?|[a-zA-Zα-ω](?![a-zA-Z(])))'),
  (m) => '^(${m[1]})',
);

/// Where the bracket that closes the one at [open] is, or -1.
int _closing(String text, int open) {
  var depth = 0;
  for (var k = open; k < text.length; k++) {
    if (text[k] == '(') depth++;
    if (text[k] == ')' && --depth == 0) return k;
  }
  return -1;
}

/// Where the bracket that the one at [close] closes is, or -1.
int _opening(String text, int close) {
  var depth = 0;
  for (var k = close; k >= 0; k--) {
    if (text[k] == ')') depth++;
    if (text[k] == '(' && --depth == 0) return k;
  }
  return -1;
}

/// What typing in a function field does beyond putting letters in:
///
/// * the name of a function gets its brackets at once, with the cursor between them: `abs`
///   becomes `abs(|)`. What the function is of is then plain to see, and `abs x - 4` cannot be
///   meant as one thing and read as another;
/// * a `(` typed out of habit right after that is not doubled, a `)` typed at one that is
///   already there steps over it, and deleting the `(` of an empty pair takes the `)` with it;
/// * LaTeX that is pasted in is converted to what the field holds.
class MathInputFormatter extends TextInputFormatter {
  /// Where the `(` stands that was just put in for the user, while nothing else has happened.
  int? _fresh;

  static final _names = bracketedNames.toList()..sort((a, b) => b.length.compareTo(a.length));
  static final _run = RegExp(r'[a-zA-Z][a-zA-Z0-9]*$');
  static final _letter = RegExp(r'^[a-zA-Z]$');

  /// A logarithm with its base behind an underscore, at the end of what is typed: `log_2`.
  static final _subscript = RegExp(r'log_[0-9a-zA-Z]+$');

  /// Every name that is one element of a formula, longest first.
  static final _wholeNames = [...bracketedNames, 'pi', 'inf']..sort((a, b) => b.length.compareTo(a.length));
  static final _wordChar = RegExp(r'^[a-zA-Z0-9]$');

  /// The longest function name [before] ends with, or null.
  static String? nameEnding(String before) {
    final run = _run.firstMatch(before)?[0]?.toLowerCase();
    if (run == null) return null;
    for (final name in _names) {
      if (run.endsWith(name)) return name;
    }
    return null;
  }

  static bool _balanced(String text) => '('.allMatches(text).length == ')'.allMatches(text).length;

  static TextEditingValue _value(String text, int cursor) =>
      TextEditingValue(text: text, selection: TextSelection.collapsed(offset: cursor));

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final old = oldValue.text, now = newValue.text;
    if (old == now) return newValue;
    final fresh = _fresh;
    _fresh = null;
    var pre = 0;
    while (pre < old.length && pre < now.length && old[pre] == now[pre]) {
      pre++;
    }
    var suf = 0;
    while (suf < old.length - pre && suf < now.length - pre && old[old.length - 1 - suf] == now[now.length - 1 - suf]) {
      suf++;
    }
    // One character typed or deleted at the cursor: where is known, even among equal neighbours.
    final was = oldValue.selection, isNow = newValue.selection;
    if (was.isValid && was.isCollapsed && isNow.isValid && isNow.isCollapsed) {
      final o = was.extentOffset.clamp(0, old.length), n = isNow.extentOffset.clamp(0, now.length);
      if (now.length == old.length + 1 && n == o + 1 && now.substring(0, o) == old.substring(0, o) && now.substring(n) == old.substring(o)) {
        pre = o;
        suf = old.length - o;
      } else if (now.length == old.length - 1) {
        if (o > 0 && n == o - 1 && old.substring(0, o - 1) + old.substring(o) == now) {
          pre = o - 1;
          suf = old.length - o;
        } else if (n == o && o < old.length && old.substring(0, o) + old.substring(o + 1) == now) {
          pre = o;
          suf = old.length - o - 1;
        }
      }
    }
    final inserted = now.substring(pre, now.length - suf);
    final removed = old.substring(pre, old.length - suf);

    if (inserted.length > 1) {
      if (!looksLikeLatex(inserted)) return newValue;
      final converted = mathFromClipboard(inserted);
      return _value('${now.substring(0, pre)}$converted${now.substring(now.length - suf)}', pre + converted.length);
    }

    if (inserted.isEmpty) {
      if (removed.length != 1 || !oldValue.selection.isCollapsed) return newValue;
      // A closing bracket is not taken away from what it closes: the cursor steps inside.
      if (removed == ')' && _opening(old, pre) >= 0 && oldValue.selection.extentOffset == pre + 1) {
        return _value(old, pre);
      }
      // Deleting takes the whole element: `abs(` with the bracket that closes it, `<=` at once.
      for (final (from, to) in mathElements(old)) {
        if (pre < from || pre >= to) continue;
        var text = old.substring(0, from) + old.substring(to);
        if (old[to - 1] == '(') {
          final close = _closing(old, to - 1);
          if (close >= 0) text = old.substring(0, from) + old.substring(to, close) + old.substring(close + 1);
        }
        return _value(text, from);
      }
      return newValue;
    }

    if (removed.isNotEmpty) return newValue;
    final c = inserted, before = now.substring(0, pre + 1), after = now.substring(pre + 1);
    final inPair = pre > 0 && pre < old.length && old[pre - 1] == '(' && old[pre] == ')';
    if (c == '(' && inPair && fresh == pre - 1) return oldValue;
    // `log(|)` and an underscore: the base comes first, `log_|`, and the brackets after it.
    if (c == '_' && inPair && fresh == pre - 1) {
      return _value('${old.substring(0, pre - 1)}_${old.substring(pre + 1)}', pre);
    }
    if (c == ')' && after.startsWith(')') && _balanced(old)) return _value(old, pre + 1);
    // A power is a place of its own, as in a formula: `^` opens it, `)` leaves it. Inside it and
    // behind it are then two places for the cursor, where `x^2` has only one.
    if (c == '^' && !after.startsWith('(')) {
      _fresh = pre + 1;
      return _value('$before()$after', pre + 2);
    }
    if (!_wordChar.hasMatch(c)) return newValue;
    if (inPair && fresh == pre - 1) {
      // `sin(|)` and an h: the name was not finished, `sinh(|)`.
      final head = old.substring(0, pre - 1);
      // `log_1(|)` and a 0: the base was not finished either.
      if (_subscript.hasMatch(head) && RegExp(r'^\d$').hasMatch(c)) {
        _fresh = pre;
        return _value('$head$c()${old.substring(pre + 1)}', pre + 1);
      }
      final shorter = nameEnding(head)?.length ?? 0, longer = nameEnding('$head$c')?.length ?? 0;
      if (longer > shorter) {
        _fresh = pre;
        return _value('$head$c()${old.substring(pre + 1)}', pre + 1);
      }
      return newValue;
    }
    // The base of `log_` is typed: now its brackets.
    if (_subscript.hasMatch(before) && (after.isEmpty || after[0] != '(')) {
      _fresh = pre + 1;
      return _value('$before()$after', pre + 2);
    }
    // `cos(e|)` and a c: what was typed is the longer name, `cosec(|)`.
    if (after.startsWith(')')) {
      final open = _opening(now, pre + 1);
      final content = open < 0 ? '' : now.substring(open + 1, pre);
      if (content.isNotEmpty && RegExp(r'^[a-zA-Z]+$').hasMatch(content)) {
        final head = now.substring(0, open);
        final name = nameEnding('$head$content$c');
        if (name != null && nameEnding(head) != null && name.length > content.length + 1) {
          _fresh = open + content.length + 1;
          return _value('$head$content$c()${now.substring(pre + 2)}', open + content.length + 2);
        }
      }
    }
    if (nameEnding(before) == null) return newValue;
    // In the middle of a word, or in front of brackets that are there already: left alone.
    if (after.isNotEmpty && (after[0] == '(' || _wordChar.hasMatch(after[0]))) return newValue;
    _fresh = pre + 1;
    return _value('$before()$after', pre + 2);
  }
}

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
  final formatter = MathInputFormatter();
  Timer? blink;
  bool caretOn = true;

  static const _size = 19.0;
  static const _pad = EdgeInsets.symmetric(horizontal: 12, vertical: 8);

  @override
  void initState() {
    super.initState();
    // Powers written without brackets (`x^2`, as read from handwriting or typed before) get
    // them, so that every power has a place inside it and a place behind it.
    final bracketed = bracketPowers(widget.controller.text);
    if (bracketed != widget.controller.text) widget.controller.text = bracketed;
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

  int _lastOffset = 0;

  void _changed() {
    if (!mounted) return;
    // However the cursor got where it is (a key, an arrow of a keyboard), it rests between two
    // elements of the formula, never inside the name of a function.
    final selection = widget.controller.selection;
    if (selection.isValid && selection.isCollapsed) {
      final at = selection.extentOffset.clamp(0, text.length);
      // Where it is may be a resting place already: only from inside an element is it moved on.
      final stop = mathStop(text, at) == at
          ? at
          : mathStop(text, at, toward: at < _lastOffset ? -1 : (at > _lastOffset ? 1 : 0));
      _lastOffset = stop;
      if (stop != at) {
        widget.controller.selection = TextSelection.collapsed(offset: stop);
        return;
      }
    }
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
    final stop = mathStop(text, at);
    _lastOffset = stop;
    widget.controller.selection = TextSelection.collapsed(offset: stop);
    _showKeyboard();
  }

  /// The place the cursor may rest that is drawn nearest to [p]: every one of them is tried, so
  /// a tap goes where the cursor would be seen, behind a power as well as inside it.
  int _placeAt(MathBox box, Offset p) {
    var best = text.length;
    var nearest = double.infinity;
    final stops = {0, for (final (_, to) in mathElements(text)) to};
    for (final stop in stops) {
      final r = MathCaret.rectFor(box, stop, text: text);
      if (r == null) continue;
      final dx = (p.dx - r.center.dx).abs();
      final dy = p.dy < r.top ? r.top - p.dy : (p.dy > r.bottom ? p.dy - r.bottom : 0.0);
      final distance = dx + dy * 2;
      if (distance < nearest) {
        nearest = distance;
        best = stop;
      }
    }
    return best;
  }

  /// Takes the focus, and asks for the keyboard even when the field has the focus already: a
  /// keyboard that went away (the pen was used, or it was dismissed) comes back at a tap, as it
  /// does in any text field.
  void _showKeyboard() {
    if (!focus.hasFocus) {
      focus.requestFocus();
      return;
    }
    focus.context?.findAncestorStateOfType<EditableTextState>()?.requestKeyboard();
  }

  /// Replaces what is selected (or puts in at the cursor) and tells who listens, as typing does.
  void _replace(int from, int to, String put) {
    var next = '${text.substring(0, from)}$put${text.substring(to)}';
    var cursor = from + put.length;
    if (next.length > maxStatementLength) {
      next = next.substring(0, maxStatementLength);
      cursor = cursor.clamp(0, next.length);
    }
    widget.controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: cursor),
    );
    widget.onChanged?.call(next);
  }

  Future<void> _copy({bool cut = false}) async {
    if (text.trim().isEmpty) return;
    await copyMath(text.trim(), functions: widget.functions);
    if (cut) _replace(0, text.length, '');
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final clip = data?.text;
    if (clip == null || clip.trim().isEmpty || !mounted) return;
    final at = offset;
    _replace(at, at, mathFromClipboard(clip));
    _showKeyboard();
  }

  /// Held: copy, cut and paste. The formula is copied whole, as LaTeX.
  Future<void> _menu(Offset global) async {
    final labels = MaterialLocalizations.of(context);
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final picked = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(global & Size.zero, Offset.zero & overlay.size),
      items: [
        PopupMenuItem(value: 'copy', enabled: text.trim().isNotEmpty, child: Text(labels.copyButtonLabel)),
        PopupMenuItem(value: 'cut', enabled: text.trim().isNotEmpty, child: Text(labels.cutButtonLabel)),
        PopupMenuItem(value: 'paste', child: Text(labels.pasteButtonLabel)),
      ],
    );
    if (!mounted) return;
    switch (picked) {
      case 'copy':
        await _copy();
      case 'cut':
        await _copy(cut: true);
      case 'paste':
        await _paste();
    }
  }

  /// The formula as it is shown, and where its cursor is; laid out at the origin.
  ({MathBox? box, TextPainter? plain, Size size, Rect caret}) _layout(Color color) {
    final relation = parseForDisplay(text, functions: widget.functions);
    if (relation != null) {
      final recorder = ui.PictureRecorder();
      final box = layoutTyped(Canvas(recorder), relation, color, size: _size);
      recorder.endRecording().dispose();
      final caret =
          MathCaret.rectFor(box, offset, text: text) ?? Rect.fromLTWH(box.width, 0, 1.5, box.height);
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
                      ? _placeAt(here.box!, local)
                      : here.plain!.getPositionForOffset(local).offset;
                  here.box?.dispose();
                  here.plain?.dispose();
                  _moveTo(at);
                },
                onLongPressStart: (e) => _menu(e.globalPosition),
                onSecondaryTapUp: (e) => _menu(e.globalPosition),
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
                                formatter,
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
              onPressed: offset > 0 ? () => _moveTo(mathStop(text, offset, toward: -1)) : null,
            ),
            IconButton(
              tooltip: strings.fnCursorRight,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_right),
              onPressed: offset < text.length ? () => _moveTo(mathStop(text, offset, toward: 1)) : null,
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
      cursor = (MathCaret.rectFor(box, offset, text: text) ?? Rect.fromLTWH(box.width, 0, 1.5, box.height))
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
