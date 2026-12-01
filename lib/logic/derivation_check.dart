// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;

import 'function_plot.dart' show formatValue;
import 'math_expr.dart';

/// What a line of a derivation is, next to the line above it.
enum StepVerdict {
  /// Nothing above to compare with: where the derivation begins.
  start,

  /// Says the same as the line above.
  follows,

  /// An expression that is not equal to the one above.
  differs,

  /// An equation that no longer has a solution the line above had.
  loses,

  /// An equation with a solution the line above did not have.
  gains,

  /// Not understood as a formula.
  unread,

  /// Understood, but nothing could be decided (an inequality, no solutions found to compare).
  unknown,
}

/// The verdict on one line, with what shows it: `x = 2: 9 against 7`, `x = -3`.
class StepCheck {
  final StepVerdict verdict;
  final String detail;
  const StepCheck(this.verdict, [this.detail = '']);

  bool get wrong =>
      verdict == StepVerdict.differs || verdict == StepVerdict.loses || verdict == StepVerdict.gains;
}

/// A line as it is compared: a chain of expressions that should all be equal (`= 2x + 2`,
/// `a = b = c`, `f(x) = …`), or an equation between two sides.
class _Line {
  final List<Expr> chain;
  final Expr? left, right;

  /// Begins with `=`: it goes on from the end of the line above.
  final bool continues;
  const _Line.chain(this.chain, this.continues) : left = null, right = null;
  const _Line.equation(Expr this.left, Expr this.right) : chain = const [], continues = false;
  bool get isEquation => left != null;
}

final _name = RegExp(r"^[a-zα-ω]_?\d{0,2}'*\(\s*[a-zα-ω]\s*(,\s*[a-zα-ω]\s*)?\)$");

_Line? _read(String text) {
  var t = text.trim();
  if (t.isEmpty) return null;
  final continues = t.startsWith('=');
  if (continues) t = t.substring(1);
  // The sides, split at every = that is outside brackets and not part of ≤ or ≥.
  final parts = <String>[];
  var depth = 0, from = 0;
  for (var k = 0; k < t.length; k++) {
    final ch = t[k];
    if (ch == '(') depth++;
    if (ch == ')') depth--;
    if (depth != 0) continue;
    if ('<>≤≥'.contains(ch)) return null;
    if (ch == '=' && !(k > 0 && '<>'.contains(t[k - 1]))) {
      parts.add(t.substring(from, k));
      from = k + 1;
    }
  }
  parts.add(t.substring(from));
  // "f(x) = …" names what follows; it is not a side of an equation.
  final named = parts.length > 1 && _name.hasMatch(parts.first.trim().toLowerCase());
  if (named) parts.removeAt(0);
  final sides = <Expr>[];
  for (final part in parts) {
    final relation = parseRelation(part);
    if (relation == null || relation.kind != RelationKind.explicit || relation.left != null) {
      return null;
    }
    sides.add(relation.expr);
  }
  if (sides.isEmpty) return null;
  if (sides.length == 2 && !continues && !named) return _Line.equation(sides[0], sides[1]);
  return _Line.chain(sides, continues);
}

/// Checks a derivation line by line: every line is compared with the one above it.
///
/// Expressions (`(x+1)² ` then `= x² + 2x + 1`) must be equal for every value of their letters.
/// Equations (`2x + 3 = 11` then `2x = 8` then `x = 4`) must have the same solutions: a step
/// that loses one (dividing by x) or adds one (squaring both sides) is named with the solution
/// in question. Nothing is proved: the lines are worked out for many values of their letters and
/// their solutions are found by search, which finds a wrong step and cannot certify a right one
/// beyond that. What cannot be decided is said to be undecided, not right.
List<StepCheck> checkDerivation(List<String> lines) {
  final checks = <StepCheck>[];
  _Line? above;
  for (final text in lines) {
    if (text.trim().isEmpty) {
      checks.add(const StepCheck(StepVerdict.unread));
      continue;
    }
    final _Line? line;
    if (text.length > maxStatementLength) {
      line = null;
    } else {
      line = _read(text);
    }
    if (line == null) {
      // An inequality is read but not compared; anything else was not understood.
      final readable = parseRelation(text.trim().replaceFirst(RegExp(r'^='), '')) != null;
      checks.add(StepCheck(readable ? StepVerdict.unknown : StepVerdict.unread));
      continue;
    }
    checks.add(_compare(above, line));
    above = line;
  }
  return checks;
}

StepCheck _compare(_Line? above, _Line line) {
  try {
    final work = _Work();
    if (!line.isEquation) {
      // The line in itself: a = b = c.
      for (var k = 1; k < line.chain.length; k++) {
        final inside = work.equal(line.chain[k - 1], line.chain[k]);
        if (inside.verdict != StepVerdict.follows) return inside;
      }
      if (above == null) return const StepCheck(StepVerdict.start);
      final before = above.isEquation ? (line.continues ? above.right! : null) : above.chain.last;
      if (before == null) return const StepCheck(StepVerdict.start);
      return work.equal(before, line.chain.first);
    }
    if (above == null || !above.isEquation) return const StepCheck(StepVerdict.start);
    return work.sameSolutions(above.left!, above.right!, line.left!, line.right!);
  } on FormatException {
    return const StepCheck(StepVerdict.unknown);
  }
}

class _Work {
  final program = Program(const {});
  final random = math.Random(20261201);

  double Function() _compile(Expr e) {
    final f = program.compile(e);
    return () {
      program.refuel(200000);
      return f(program.env);
    };
  }

  void _set(Iterable<String> letters, double Function(String) value) {
    for (final letter in letters) {
      program.env[program.slot(letter)] = value(letter);
    }
  }

  static String _where(List<String> letters, double Function(String) value) =>
      [for (final l in letters) '$l = ${formatValue(value(l))}'].join(', ');

  /// Whether [a] and [b] are equal whatever their letters stand for.
  StepCheck equal(Expr a, Expr b) {
    final letters = {...freeVariables(a, const {}), ...freeVariables(b, const {})}.toList()..sort();
    final fa = _compile(a), fb = _compile(b);
    // Plain values first, so that a counterexample is one a person would try.
    const plain = [2.0, 3.0, 1.0, -1.0, 0.5, 4.0, -2.0, 1.5];
    var compared = 0;
    for (var trial = 0; trial < 28 && compared < 12; trial++) {
      final values = <String, double>{
        for (var k = 0; k < letters.length; k++)
          letters[k]: trial < plain.length
              ? plain[(trial + k) % plain.length]
              : (random.nextDouble() * 8 - 4),
      };
      _set(letters, (l) => values[l]!);
      final x = fa(), y = fb();
      if (!x.isFinite || !y.isFinite) continue;
      compared++;
      if ((x - y).abs() > 1e-6 * math.max(1.0, math.max(x.abs(), y.abs()))) {
        final at = letters.isEmpty ? '' : '${_where(letters, (l) => values[l]!)}: ';
        return StepCheck(StepVerdict.differs, '$at${formatValue(x)} ≠ ${formatValue(y)}');
      }
    }
    return StepCheck(compared >= (letters.isEmpty ? 1 : 4) ? StepVerdict.follows : StepVerdict.unknown);
  }

  /// Whether `l1 = r1` and `l2 = r2` are true for the same values of their letters.
  StepCheck sameSolutions(Expr l1, Expr r1, Expr l2, Expr r2) {
    final letters = {
      for (final e in [l1, r1, l2, r2]) ...freeVariables(e, const {}),
    }.toList()..sort();
    final a1 = _compile(l1), b1 = _compile(r1), a2 = _compile(l2), b2 = _compile(r2);
    double first() => a1() - b1();
    double second() => a2() - b2();
    if (letters.isEmpty) {
      // Two statements about numbers: both true or both false.
      final one = first().abs() < 1e-9, two = second().abs() < 1e-9;
      return StepCheck(one == two ? StepVerdict.follows : StepVerdict.differs);
    }
    // One side a multiple of the other everywhere: the same equation, rearranged or scaled.
    double? ratio;
    var scaled = true, seen = 0;
    for (var trial = 0; trial < 24 && scaled && seen < 8; trial++) {
      _set(letters, (_) => random.nextDouble() * 8 - 4);
      final x = first(), y = second();
      if (!x.isFinite || !y.isFinite || x.abs() < 1e-9 || y.abs() < 1e-9) continue;
      seen++;
      final r = x / y;
      ratio ??= r;
      if ((r - ratio).abs() > 1e-7 * math.max(1.0, ratio.abs())) scaled = false;
    }
    if (scaled && seen >= 4) return const StepCheck(StepVerdict.follows);

    // Otherwise the solutions themselves: along every letter, with the others held at a few
    // values, each equation's solutions must be the other's.
    var found = false;
    final trials = letters.length == 1 ? 1 : 4;
    for (final letter in letters.take(3)) {
      final slot = program.slot(letter);
      for (var trial = 0; trial < trials; trial++) {
        final others = <String, double>{
          for (final l in letters)
            if (l != letter) l: trial == 0 ? 1 : (random.nextInt(9) - 4).toDouble() + (trial == 3 ? 0.5 : 0),
        };
        _set(others.keys, (l) => others[l]!);
        double along(double Function() f, double v) {
          program.env[slot] = v;
          return f();
        }

        final roots1 = _zeros((v) => along(first, v)), roots2 = _zeros((v) => along(second, v));
        if (roots1.isEmpty && roots2.isEmpty) continue;
        found = true;
        bool has(List<double> roots, double r) =>
            roots.any((o) => (o - r).abs() <= 1e-5 * (1 + r.abs()));
        String at(double r) => _where([letter, ...others.keys], (l) => l == letter ? r : others[l]!);
        for (final r in roots1) {
          if (!has(roots2, r)) return StepCheck(StepVerdict.loses, at(r));
        }
        for (final r in roots2) {
          if (!has(roots1, r)) return StepCheck(StepVerdict.gains, at(r));
        }
      }
    }
    return StepCheck(found ? StepVerdict.follows : StepVerdict.unknown);
  }

  /// The zeros of [f] between -60 and 60: where it changes sign (and is small there, so that a
  /// pole is not taken for one), and where it touches zero without crossing.
  static List<double> _zeros(double Function(double) f) {
    const lo = -60.0, hi = 60.0, steps = 4800;
    const dx = (hi - lo) / steps;
    final roots = <double>[];
    void add(double r) {
      if (roots.every((o) => (o - r).abs() > 1e-5 * (1 + r.abs()))) roots.add(r);
    }

    var px = lo, py = f(lo), ppy = double.nan;
    for (var k = 1; k <= steps; k++) {
      final x = lo + dx * k, y = f(x);
      if (py == 0) {
        add(px);
      } else if (y.isFinite && py.isFinite && y != 0 && (y < 0) != (py < 0)) {
        var a = px, b = x, fa = py;
        for (var n = 0; n < 60; n++) {
          final m = (a + b) / 2, fm = f(m);
          if (fm == 0 || !fm.isFinite) {
            a = b = m;
            break;
          }
          if ((fm < 0) == (fa < 0)) {
            a = m;
            fa = fm;
          } else {
            b = m;
          }
        }
        final root = (a + b) / 2, value = f(root);
        if (value.isFinite && value.abs() <= 1e-6 * math.max(1.0, math.max(y.abs(), py.abs()))) {
          add(root);
        }
      } else if (ppy.isFinite && py.isFinite && y.isFinite) {
        // A dip that comes down to zero and turns: a double solution, (x - 1)² = 0.
        final a = ppy.abs(), b = py.abs(), c = y.abs();
        if (b < a && b < c && b < 1e-3 * math.max(1.0, math.max(a, c))) {
          var l = px - dx, r = px + dx;
          for (var n = 0; n < 60; n++) {
            final m1 = l + (r - l) / 3, m2 = r - (r - l) / 3;
            if (f(m1).abs() < f(m2).abs()) {
              r = m2;
            } else {
              l = m1;
            }
          }
          final root = (l + r) / 2;
          if (f(root).abs() < 1e-9) add(root);
        }
      }
      ppy = py;
      px = x;
      py = y;
    }
    return roots;
  }
}
