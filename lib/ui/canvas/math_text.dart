// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../logic/math_expr.dart';
import 'dark_canvas.dart';

/// A piece of typeset mathematics: fractions stacked, powers raised, roots under their sign.
///
/// Laid out once and painted on any canvas, so the page, the previews and every export show a
/// statement the same way. [dispose] it when done.
abstract class MathBox {
  double get width;
  double get height;

  /// From the top down to the line the letters stand on.
  double get baseline;
  void paint(Canvas canvas, Offset at);
  void dispose() {}

  /// Calls [visit] for every box directly inside this one, with where it stands when this box
  /// stands at [at].
  void children(Offset at, void Function(MathBox child, Offset at) visit) {}
}

/// A place in a typeset formula that stands for a place in the text it was typeset from.
class MathCaret {
  /// Where the cursor at [offset] of the typed text is drawn when [root] stands at the origin:
  /// a thin upright rectangle. Null when nothing in the formula comes from the text.
  ///
  /// With the [text] the formula was typeset from, the place behind a closing bracket is told
  /// from the place in front of it, which in a formula look alike: behind the bracket of an
  /// exponent the cursor stands on the line again, after the power, and behind the bracket of
  /// `abs(…)` or `sqrt(…)` it stands outside the bars or the root.
  static Rect? rectFor(MathBox root, int offset, {String? text}) {
    _Leaf? best;
    var bestGap = 1 << 30, bestAfter = false;
    for (final leaf in _leaves(root)) {
      final box = leaf.box;
      final inside = offset >= box.start && offset <= box.end;
      final gap = inside ? 0 : (offset < box.start ? box.start - offset : offset - box.end);
      // Between two pieces the cursor belongs to the end of the one before it.
      final after = offset >= box.end;
      if (best == null || gap < bestGap || (gap == bestGap && after && !bestAfter)) {
        best = leaf;
        bestGap = gap;
        bestAfter = after;
      }
    }
    if (best == null) return null;
    final leaf = best.box, at = best.at;
    final span = leaf.end - leaf.start;
    final t = span <= 0 ? 0.0 : ((offset - leaf.start) / span).clamp(0.0, 1.0);
    final plain = Rect.fromLTWH(at.dx + leaf.width * t - 0.75, at.dy, 1.5, leaf.height);
    if (text == null || bestGap == 0) return plain;
    if (offset > leaf.end && offset <= text.length) {
      // Out through as many of what encloses it as brackets were closed on the way.
      final between = text.substring(leaf.end.clamp(0, text.length), offset);
      if (between.isEmpty || between.replaceAll(')', '').isNotEmpty) return plain;
      final out = between.length.clamp(0, best.around.length);
      if (out == 0) return plain;
      final (box, where) = best.around[out - 1];
      if (box is _Script) {
        // On the line of what was raised, right behind it.
        final line = where.dy + box._lift;
        return Rect.fromLTWH(where.dx + box.width + 0.5, line, 1.5, box.base.height);
      }
      return Rect.fromLTWH(where.dx + box.width - 0.75, where.dy, 1.5, box.height);
    }
    if (offset < leaf.start && leaf.start <= text.length) {
      final between = text.substring(offset.clamp(0, text.length), leaf.start);
      final opened = '('.allMatches(between).length;
      if (opened == 0 || between.contains(')')) return plain;
      // In front of the brackets that were opened: outside the bars, the root, the fence.
      final fences = [
        for (final e in best.around)
          if (e.$1 is! _Script) e,
      ];
      if (fences.isEmpty) return plain;
      final (box, where) = fences[(opened - 1).clamp(0, fences.length - 1)];
      return Rect.fromLTWH(where.dx - 0.75, where.dy, 1.5, box.height);
    }
    return plain;
  }

  /// The place in the typed text nearest to the point [p] of the formula.
  static int? offsetAt(MathBox root, Offset p) {
    int? best;
    var nearest = double.infinity;
    for (final found in _leaves(root)) {
      final leaf = found.box, at = found.at;
      final box = at & Size(leaf.width, leaf.height);
      final dx = p.dx < box.left ? box.left - p.dx : (p.dx > box.right ? p.dx - box.right : 0.0);
      final dy = p.dy < box.top ? box.top - p.dy : (p.dy > box.bottom ? p.dy - box.bottom : 0.0);
      final distance = dx + dy * 2;
      if (distance >= nearest) continue;
      nearest = distance;
      final t = leaf.width <= 0 ? 0.0 : ((p.dx - box.left) / leaf.width).clamp(0.0, 1.0);
      best = leaf.start + (t * (leaf.end - leaf.start)).round();
    }
    return best;
  }

  static List<_Leaf> _leaves(MathBox root) {
    final found = <_Leaf>[];
    void walk(MathBox box, Offset at, List<(MathBox, Offset)> around) {
      if (box is _Text && box.start >= 0) found.add(_Leaf(box, at, around));
      // What brackets in the text stand for in the formula: a fence, a root, and what is raised
      // or lowered next to something (but not that something itself).
      if (box is _Script) {
        box.children(at, (child, where) {
          walk(child, where, identical(child, box.base) ? around : [(box, at), ...around]);
        });
        return;
      }
      final inner = box is _Fence || box is _Radical ? [(box, at), ...around] : around;
      box.children(at, (child, where) => walk(child, where, inner));
    }

    walk(root, Offset.zero, const []);
    return found;
  }
}

/// A piece of a formula that came from the typed text, where it stands, and what it stands in,
/// innermost first.
class _Leaf {
  const _Leaf(this.box, this.at, this.around);
  final _Text box;
  final Offset at;
  final List<(MathBox, Offset)> around;
}

class _Text extends MathBox {
  _Text(
    String text,
    double size,
    Color color, {
    bool italic = false,
    FontWeight? weight,
    this.start = -1,
    this.end = -1,
  }) : _painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontSize: size,
            height: 1.15,
            fontFamily: 'Lora',
            fontStyle: italic ? FontStyle.italic : FontStyle.normal,
            fontWeight: weight,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
        maxLines: 1,
      )..layout();

  final TextPainter _painter;

  /// The part of the typed text this stands for, or -1.
  final int start, end;
  @override
  double get width => _painter.width;
  @override
  double get height => _painter.height;
  @override
  late final double baseline = _painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  @override
  void paint(Canvas canvas, Offset at) => _painter.paint(canvas, at);
  @override
  void dispose() => _painter.dispose();
}

class _Gap extends MathBox {
  _Gap(this.width);
  @override
  final double width;
  @override
  double get height => 0;
  @override
  double get baseline => 0;
  @override
  void paint(Canvas canvas, Offset at) {}
}

class _Row extends MathBox {
  _Row(this.parts) {
    var up = 0.0, down = 0.0, w = 0.0;
    for (final c in parts) {
      up = math.max(up, c.baseline);
      down = math.max(down, c.height - c.baseline);
      w += c.width;
    }
    baseline = up;
    height = up + down;
    width = w;
  }

  final List<MathBox> parts;
  @override
  late final double width, height, baseline;
  @override
  void paint(Canvas canvas, Offset at) => children(at, (c, p) => c.paint(canvas, p));

  @override
  void children(Offset at, void Function(MathBox child, Offset at) visit) {
    var x = at.dx;
    for (final c in parts) {
      visit(c, Offset(x, at.dy + baseline - c.baseline));
      x += c.width;
    }
  }

  @override
  void dispose() {
    for (final c in parts) {
      c.dispose();
    }
  }
}

class _Fraction extends MathBox {
  _Fraction(this.top, this.bottom, this.size, this.color);
  final MathBox top, bottom;
  final double size;
  final Color color;
  double get _pad => size * 0.12;
  @override
  double get width => math.max(top.width, bottom.width) + size * 0.3;
  @override
  double get height => top.height + bottom.height + _pad * 2;

  /// The bar sits where a minus sign would.
  @override
  double get baseline => top.height + _pad + size * 0.3;
  @override
  void children(Offset at, void Function(MathBox child, Offset at) visit) {
    visit(top, Offset(at.dx + (width - top.width) / 2, at.dy));
    visit(bottom, Offset(at.dx + (width - bottom.width) / 2, at.dy + top.height + _pad * 2));
  }

  @override
  void paint(Canvas canvas, Offset at) {
    children(at, (c, p) => c.paint(canvas, p));
    final y = at.dy + top.height + _pad;
    canvas.drawLine(
      Offset(at.dx + size * 0.06, y),
      Offset(at.dx + width - size * 0.06, y),
      Paint()
        ..color = color
        ..strokeWidth = math.max(0.8, size * 0.07),
    );
  }

  @override
  void dispose() {
    top.dispose();
    bottom.dispose();
  }
}

/// A base with something raised and something lowered after it.
class _Script extends MathBox {
  _Script(this.base, this.raised, this.lowered, this.size);
  final MathBox base;
  final MathBox? raised, lowered;
  final double size;
  double get _lift => raised == null ? 0 : math.max(0, raised!.height - base.baseline + size * 0.42);
  double get _drop =>
      lowered == null ? 0 : math.max(0, lowered!.height - (base.height - base.baseline) - size * 0.1);
  @override
  double get width => base.width + math.max(raised?.width ?? 0, lowered?.width ?? 0) + size * 0.04;
  @override
  double get height => _lift + base.height + _drop;
  @override
  double get baseline => _lift + base.baseline;
  @override
  void paint(Canvas canvas, Offset at) => children(at, (c, p) => c.paint(canvas, p));

  @override
  void children(Offset at, void Function(MathBox child, Offset at) visit) {
    visit(base, Offset(at.dx, at.dy + _lift));
    final x = at.dx + base.width + size * 0.04;
    final high = raised, low = lowered;
    if (high != null) visit(high, Offset(x, at.dy));
    if (low != null) visit(low, Offset(x, at.dy + height - low.height));
  }

  @override
  void dispose() {
    base.dispose();
    raised?.dispose();
    lowered?.dispose();
  }
}

/// A sign with its limits above and below, like a sum or "lim".
class _Stack extends MathBox {
  _Stack(this.middle, this.over, this.under);
  final MathBox middle;
  final MathBox? over, under;
  @override
  double get width => [middle.width, over?.width ?? 0, under?.width ?? 0].reduce(math.max);
  @override
  double get height => middle.height + (over?.height ?? 0) + (under?.height ?? 0);
  @override
  double get baseline => (over?.height ?? 0) + middle.baseline;
  @override
  void paint(Canvas canvas, Offset at) => children(at, (c, p) => c.paint(canvas, p));

  @override
  void children(Offset at, void Function(MathBox child, Offset at) visit) {
    var y = at.dy;
    final above = over, below = under;
    if (above != null) {
      visit(above, Offset(at.dx + (width - above.width) / 2, y));
      y += above.height;
    }
    visit(middle, Offset(at.dx + (width - middle.width) / 2, y));
    if (below != null) visit(below, Offset(at.dx + (width - below.width) / 2, y + middle.height));
  }

  @override
  void dispose() {
    middle.dispose();
    over?.dispose();
    under?.dispose();
  }
}

class _Radical extends MathBox {
  _Radical(this.body, this.index, this.size, this.color);
  final MathBox body;
  final MathBox? index;
  final double size;
  final Color color;
  double get _hook => size * 0.55;
  double get _top => size * 0.16;
  double get _lead => math.max(0, (index?.width ?? 0) - _hook * 0.45);
  @override
  double get width => _lead + _hook + body.width + size * 0.08;
  @override
  double get height => body.height + _top;
  @override
  double get baseline => body.baseline + _top;
  @override
  void paint(Canvas canvas, Offset at) {
    final x = at.dx + _lead, bottom = at.dy + height, mid = at.dy + height * 0.55;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, size * 0.07)
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(x, mid + size * 0.08)
        ..lineTo(x + _hook * 0.22, mid)
        ..lineTo(x + _hook * 0.52, bottom - size * 0.04)
        ..lineTo(x + _hook * 0.92, at.dy + _top * 0.45)
        ..lineTo(at.dx + width, at.dy + _top * 0.45),
      stroke,
    );
    children(at, (c, p) => c.paint(canvas, p));
  }

  @override
  void children(Offset at, void Function(MathBox child, Offset at) visit) {
    final small = index;
    if (small != null) visit(small, Offset(at.dx, at.dy + height * 0.55 - small.height));
    visit(body, Offset(at.dx + _lead + _hook, at.dy + _top));
  }

  @override
  void dispose() {
    body.dispose();
    index?.dispose();
  }
}

/// Brackets or bars that grow with what they hold.
class _Fence extends MathBox {
  _Fence(this.body, this.size, this.color, {this.bars = false});
  final MathBox body;
  final double size;
  final Color color;
  final bool bars;
  double get _side => bars ? size * 0.22 : size * 0.3;
  @override
  double get width => body.width + _side * 2;
  @override
  double get height => body.height;
  @override
  double get baseline => body.baseline;
  @override
  void paint(Canvas canvas, Offset at) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, size * 0.07)
      ..strokeCap = StrokeCap.round;
    final top = at.dy + size * 0.1, bottom = at.dy + height - size * 0.06;
    for (final left in [true, false]) {
      final outer = left ? at.dx + _side * 0.3 : at.dx + width - _side * 0.3;
      final inner = left ? at.dx + _side * 0.8 : at.dx + width - _side * 0.8;
      if (bars) {
        final x = (outer + inner) / 2;
        canvas.drawLine(Offset(x, top), Offset(x, bottom), stroke);
      } else {
        canvas.drawPath(
          Path()
            ..moveTo(inner, top)
            ..quadraticBezierTo(2 * outer - inner, (top + bottom) / 2, inner, bottom),
          stroke,
        );
      }
    }
    body.paint(canvas, Offset(at.dx + _side, at.dy));
  }

  @override
  void children(Offset at, void Function(MathBox child, Offset at) visit) =>
      visit(body, Offset(at.dx + _side, at.dy));

  @override
  void dispose() => body.dispose();
}

const _greek = {'pi': 'π', 'inf': '∞', 'e': 'e', 'i': 'i'};
const _comparisons = {'=': '=', '<': '<', '>': '>', '<=': '≤', '>=': '≥'};

class _Typesetter {
  _Typesetter(this.color, this.lines);

  /// [color] is for text (already turned for a dark page), [lines] for what the canvas draws.
  final Color color, lines;

  /// [from] is the piece of the typed text this stands for, if it stands for one.
  MathBox text(String value, double size, {bool italic = false, Expr? from, int? end}) => _Text(
    value,
    size,
    value == placeholder ? color.withValues(alpha: 0.45) : color,
    italic: italic,
    start: from?.start ?? -1,
    end: end ?? from?.end ?? -1,
  );

  MathBox identifier(String name, double size, [Expr? from]) {
    if (name == placeholder) return text(name, size, from: from);
    // a1 is a with a small 1 below it.
    if (name.length > 1 && RegExp(r'^[a-z]\d+$').hasMatch(name)) {
      return _Script(
        text(name[0], size, italic: true, from: from),
        null,
        text(name.substring(1), size * 0.7),
        size,
      );
    }
    return text(name, size, italic: true, from: from);
  }

  static int _rank(Expr e) => switch (e.op) {
    Op.add || Op.sub => 1,
    Op.neg => 2,
    Op.mul => 3,
    Op.div => 5,
    Op.pow => 4,
    _ => 6,
  };

  MathBox fenced(Expr e, double size) => _Fence(build(e, size), size, lines);
  MathBox atLeast(Expr e, int rank, double size) =>
      _rank(e) < rank ? fenced(e, size) : build(e, size);

  String number(double v) {
    var s = v.toString();
    if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
    return s.replaceFirst('-', '−');
  }

  MathBox build(Expr e, double size) {
    final a = e.args;
    final small = math.max(size * 0.72, 6.0);
    switch (e.op) {
      case Op.number:
        return text(number(e.value), size, from: e);
      case Op.variable:
        return identifier(e.name, size, e);
      case Op.constant:
        return text(
          _greek[e.name] ?? e.name,
          size,
          italic: e.name != 'pi' && e.name != 'inf',
          from: e,
        );
      case Op.neg:
        return _Row([text('−', size), atLeast(a[0], 3, size)]);
      case Op.add:
        return _Row([build(a[0], size), text(' + ', size), atLeast(a[1], 2, size)]);
      case Op.sub:
        return _Row([build(a[0], size), text(' − ', size), atLeast(a[1], 2, size)]);
      case Op.mul:
        final left = atLeast(a[0], 3, size), right = atLeast(a[1], 3, size);
        // Two numbers side by side would read as one: a dot goes between.
        final dot = a[1].op == Op.number || (a[1].op == Op.pow && a[1].args[0].op == Op.number);
        final call = a[1].op == Op.call || a[1].op == Op.user;
        return _Row([left, if (dot) text('·', size) else if (call) _Gap(size * 0.14), right]);
      case Op.div:
        return _Fraction(build(a[0], small), build(a[1], small), size, lines);
      case Op.pow:
        final base = _rank(a[0]) < 6 || (a[0].op == Op.number && a[0].value < 0)
            ? fenced(a[0], size)
            : build(a[0], size);
        return _Script(base, build(a[1], small), null, size);
      case Op.abs:
        return _Fence(build(a[0], size), size, lines, bars: true);
      case Op.factorial:
        return _Row([atLeast(a[0], 6, size), text('!', size)]);
      case Op.call:
        if (e.name == 'sqrt') return _Radical(build(a[0], size), null, size, lines);
        if (e.name == 'cbrt') return _Radical(build(a[0], size), text('3', small * 0.8), size, lines);
        if (e.name == 'root' || e.name == 'nthroot') {
          return _Radical(build(a[1], size), build(a[0], small * 0.8), size, lines);
        }
        if (e.name == 'abs') return _Fence(build(a[0], size), size, lines, bars: true);
        if (e.name == 'log' && a.length == 2) {
          return _Row([
            _Script(text('log', size, from: e), null, build(a[0], small), size),
            fenced(a[1], size),
          ]);
        }
        if (a.length == 2) {
          return _Row([
            text(e.name, size, from: e),
            _Fence(_Row([build(a[0], size), text(', ', size), build(a[1], size)]), size, lines),
          ]);
        }
        return _Row([text(e.name, size, from: e), fenced(a[0], size)]);
      case Op.user:
        return _Row([
          identifier(e.name, size, e),
          if (e.order > 0) text('′' * e.order, size),
          _Fence(
            _Row([
              for (var k = 0; k < a.length; k++) ...[if (k > 0) text(', ', size), build(a[k], size)],
            ]),
            size,
            lines,
          ),
        ]);
      case Op.derivative:
        return _Row([
          _Fraction(
            text('d', small, italic: true),
            _Row([text('d', small, italic: true), identifier(e.name.isEmpty ? 'x' : e.name, small)]),
            size,
            lines,
          ),
          fenced(a[0], size),
        ]);
      case Op.integral:
        return _Row([
          _Script(text('∫', size * 1.5), build(a[2], small), build(a[1], small), size),
          _Gap(size * 0.1),
          atLeast(a[0], 2, size),
          _Gap(size * 0.16),
          text('d', size, italic: true),
          identifier(e.name.isEmpty ? 'x' : e.name, size),
        ]);
      case Op.limit:
        return _Row([
          _Stack(
            text('lim', size),
            null,
            _Row([
              identifier(e.name.isEmpty ? 'x' : e.name, small),
              text('→', small),
              build(a[1], small),
              if (e.order != 0) text(e.order > 0 ? '⁺' : '⁻', small),
            ]),
          ),
          _Gap(size * 0.16),
          atLeast(a[0], 3, size),
        ]);
      case Op.series:
        return _Row([
          _Stack(
            text(e.order == 0 ? '∑' : '∏', size * 1.4),
            build(a[1], small),
            _Row([identifier(e.name, small), text('=', small), build(a[0], small)]),
          ),
          _Gap(size * 0.12),
          atLeast(a[2], 3, size),
        ]);
    }
  }
}

/// [relation] typeset for the legend of a graph: `f(x) = x²` with the name it goes by, or the
/// statement as it was written when it names its own left side. [color] is the stored colour.
MathBox layoutRelation(
  Canvas canvas,
  Relation relation,
  String name,
  Color color, {
  double size = 12,
  List<String>? inputs,
}) {
  final t = _Typesetter(inkOn(canvas, color), color);
  final left = relation.left;
  // What the function is drawn over: in a view of space both letters on the axes, f(x, y).
  final over = inputs ?? relation.inputs;
  final sign = t.text(' ${_comparisons[relation.comparison]} ', size);
  if (left != null) {
    return _Row([
      if (relation.name != null) ...[t.identifier(name, size), t.text(': ', size)],
      t.build(left, size),
      sign,
      t.build(relation.right, size),
    ]);
  }
  return _Row([
    t.identifier(name, size),
    _Fence(
      _Row([
        for (var k = 0; k < over.length; k++) ...[
          if (k > 0) t.text(', ', size),
          t.identifier(over[k], size),
        ],
      ]),
      size,
      color,
    ),
    sign,
    t.build(relation.right, size),
  ]);
}

/// Plain text in the same face, for what could not be read.
MathBox layoutPlain(Canvas canvas, String text, Color color, {double size = 12}) =>
    _Text(text, size, inkOn(canvas, color));

/// [relation] typeset as it was typed, for a field that shows a formula while it is written:
/// nothing is put in front that the text does not say. Every number, letter and function name
/// knows its place in the text, so [MathCaret] can show the cursor in it.
MathBox layoutTyped(Canvas canvas, Relation relation, Color color, {double size = 18}) {
  final t = _Typesetter(inkOn(canvas, color), color);
  final sign = t.text(' ${_comparisons[relation.comparison]} ', size);
  final left = relation.left, name = relation.name;
  if (left != null) {
    // In the order it was typed: `2x = y` is read as y = 2x, and still shown as it was written,
    // or the cursor would run through the text one way and through the formula the other.
    int first(Expr e) => e.nodes.where((n) => n.start >= 0).fold(1 << 30, (a, n) => math.min(a, n.start));
    if (first(relation.right) < first(left)) {
      const turned = {'<': '>', '>': '<', '<=': '>=', '>=': '<=', '=': '='};
      final back = t.text(' ${_comparisons[turned[relation.comparison]]} ', size);
      return _Row([t.build(relation.right, size), back, t.build(left, size)]);
    }
    return _Row([t.build(left, size), sign, t.build(relation.right, size)]);
  }
  if (name == null) return t.build(relation.right, size);
  return _Row([
    t.identifier(name, size),
    _Fence(
      _Row([
        for (var k = 0; k < relation.inputs.length; k++) ...[
          if (k > 0) t.text(', ', size),
          t.identifier(relation.inputs[k], size),
        ],
      ]),
      size,
      color,
    ),
    sign,
    t.build(relation.right, size),
  ]);
}
