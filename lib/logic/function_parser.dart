// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;

/// A function of one real variable. Gives NaN where it is not defined.
typedef RealFunction = double Function(double x);

final _cache = <String, RealFunction?>{};

/// Reads what a person would write for a function of x: `2x^2 - 3`, `sin(x)/x`, `|x - 1|`,
/// `y = 0,5x`, `f(x) = e^-x`, `√x`. Null when the text is not understood: nothing is guessed.
///
/// Compiled once per text; the page paints the same few functions over and over.
RealFunction? compileFunction(String source) {
  if (_cache.containsKey(source)) return _cache[source];
  RealFunction? result;
  try {
    result = _Parser(_normalise(source)).parse();
  } on FormatException {
    result = null;
  }
  if (_cache.length >= 256) _cache.remove(_cache.keys.first);
  return _cache[source] = result;
}

/// The typed signs people and keyboards use, as the plain ones the parser knows.
String _normalise(String source) {
  var s = source.toLowerCase().trim();
  const signs = {
    '×': '*', '·': '*', '⋅': '*', '∙': '*', '÷': '/', ':': '/',
    '−': '-', '–': '-', '—': '-', 'π': 'pi', '√': 'sqrt',
    '²': '^2', '³': '^3', '**': '^',
  };
  signs.forEach((from, to) => s = s.replaceAll(from, to));
  // "y =" or "f(x) =" in front says what is being defined; only the right side is the function.
  s = s.replaceFirst(RegExp(r'^\s*(y|[a-z]\s*\(\s*x\s*\))\s*='), '');
  return s;
}

typedef _Unary = double Function(double);

double _sign(double v) => v > 0 ? 1 : (v < 0 ? -1 : (v.isNaN ? double.nan : 0));
double _cbrt(double v) => _sign(v) * math.pow(v.abs(), 1 / 3).toDouble();
double _log10(double v) => math.log(v) / math.ln10;

final _functions = <String, _Unary>{
  'sin': math.sin,
  'sen': math.sin,
  'cos': math.cos,
  'tan': math.tan,
  'tg': math.tan,
  'cot': (v) => 1 / math.tan(v),
  'cotg': (v) => 1 / math.tan(v),
  'ctg': (v) => 1 / math.tan(v),
  'sec': (v) => 1 / math.cos(v),
  'csc': (v) => 1 / math.sin(v),
  'cosec': (v) => 1 / math.sin(v),
  'asin': math.asin,
  'arcsin': math.asin,
  'arcsen': math.asin,
  'acos': math.acos,
  'arccos': math.acos,
  'atan': math.atan,
  'arctan': math.atan,
  'arctg': math.atan,
  'sinh': (v) => (math.exp(v) - math.exp(-v)) / 2,
  'cosh': (v) => (math.exp(v) + math.exp(-v)) / 2,
  'tanh': (v) {
    if (v > 20) return 1;
    if (v < -20) return -1;
    final a = math.exp(v), b = math.exp(-v);
    return (a - b) / (a + b);
  },
  'sqrt': math.sqrt,
  'cbrt': _cbrt,
  'abs': (v) => v.abs(),
  'ln': math.log,
  'log': _log10,
  'lg': _log10,
  'exp': math.exp,
  'floor': (v) => v.isFinite ? v.floorToDouble() : double.nan,
  'ceil': (v) => v.isFinite ? v.ceilToDouble() : double.nan,
  'round': (v) => v.isFinite ? v.roundToDouble() : double.nan,
  'sign': _sign,
  'sgn': _sign,
};

final _binary = <String, double Function(double, double)>{
  'min': math.min,
  'max': math.max,
  'mod': (a, b) => b == 0 ? double.nan : a - b * (a / b).floorToDouble(),
};

/// Longest first, so `sinh` is not read as `sin` times `h`.
final _names = [..._functions.keys, ..._binary.keys, 'pi', 'x', 'e']
  ..sort((a, b) => b.length.compareTo(a.length));

class _Parser {
  _Parser(this.s);

  final String s;
  int i = 0;

  /// Open `|…|` pairs: inside one, a bar closes it instead of opening the next.
  int bars = 0;

  /// Whether a comma separates arguments here (`max(1, 2)`) or is a decimal comma (`0,5x`).
  final separating = <bool>[false];

  Never fail() => throw FormatException('at $i', s);

  void space() {
    while (i < s.length && s.codeUnitAt(i) <= 32) {
      i++;
    }
  }

  bool eat(String sign) {
    space();
    if (!s.startsWith(sign, i)) return false;
    i += sign.length;
    return true;
  }

  static bool _digit(int c) => c >= 48 && c <= 57;
  static bool _letter(int c) => c >= 97 && c <= 122;
  bool digitAt(int at) => at < s.length && _digit(s.codeUnitAt(at));

  RealFunction parse() {
    final f = expression();
    space();
    if (i != s.length) fail();
    return f;
  }

  RealFunction expression() {
    var left = term();
    while (true) {
      final a = left;
      if (eat('+')) {
        final b = term();
        left = (x) => a(x) + b(x);
      } else if (eat('-')) {
        final b = term();
        left = (x) => a(x) - b(x);
      } else {
        return left;
      }
    }
  }

  /// Something a factor can start with, so `2x`, `x(x+1)` and `3 sin x` multiply.
  bool factorAhead() {
    space();
    if (i >= s.length) return false;
    final c = s.codeUnitAt(i);
    return _digit(c) ||
        _letter(c) ||
        s[i] == '(' ||
        (s[i] == '.' && digitAt(i + 1)) ||
        (s[i] == '|' && bars == 0);
  }

  RealFunction term() {
    var left = unary();
    while (true) {
      final a = left;
      if (eat('*')) {
        final b = unary();
        left = (x) => a(x) * b(x);
      } else if (eat('/')) {
        final b = unary();
        left = (x) => a(x) / b(x);
      } else if (factorAhead()) {
        final b = power();
        left = (x) => a(x) * b(x);
      } else {
        return left;
      }
    }
  }

  RealFunction unary() {
    if (eat('-')) {
      final a = unary();
      return (x) => -a(x);
    }
    if (eat('+')) return unary();
    return power();
  }

  RealFunction power() {
    final base = primary();
    if (!eat('^')) return base;
    // Right to left, and the exponent may carry its own sign: 2^-x, x^2^3.
    final exponent = unary();
    return (x) => math.pow(base(x), exponent(x)).toDouble();
  }

  RealFunction primary() {
    space();
    if (i >= s.length) fail();
    final c = s.codeUnitAt(i);
    if (_digit(c) || s[i] == '.') return number();
    if (eat('(')) {
      separating.add(false);
      final saved = bars;
      bars = 0;
      final inner = expression();
      if (!eat(')')) fail();
      bars = saved;
      separating.removeLast();
      return inner;
    }
    if (s[i] == '|' && bars == 0) {
      i++;
      bars++;
      final inner = expression();
      if (!eat('|')) fail();
      bars--;
      return (x) => inner(x).abs();
    }
    if (_letter(c)) return name();
    fail();
  }

  RealFunction number() {
    final start = i;
    while (digitAt(i)) {
      i++;
    }
    final comma = i < s.length && s[i] == ',' && !separating.last;
    if (i < s.length && (s[i] == '.' || comma) && digitAt(i + 1)) {
      i++;
      while (digitAt(i)) {
        i++;
      }
    }
    final value = double.tryParse(s.substring(start, i).replaceFirst(',', '.'));
    if (value == null) fail();
    return (_) => value;
  }

  RealFunction name() {
    final word = _names.firstWhere((n) => s.startsWith(n, i), orElse: fail);
    i += word.length;
    if (word == 'x') return (x) => x;
    if (word == 'pi') return (_) => math.pi;
    if (word == 'e') return (_) => math.e;
    final two = _binary[word];
    if (two != null) {
      if (!eat('(')) fail();
      separating.add(true);
      final saved = bars;
      bars = 0;
      final a = expression();
      if (!eat(',') && !eat(';')) fail();
      final b = expression();
      if (!eat(')')) fail();
      bars = saved;
      separating.removeLast();
      return (x) => two(a(x), b(x));
    }
    final one = _functions[word]!;
    // With brackets the argument is what they hold; without, the next factor: sin x, cos x^2.
    space();
    if (i < s.length && s[i] == '^') fail();
    final RealFunction argument;
    if (i < s.length && s[i] == '(') {
      argument = primary();
    } else {
      argument = unary();
    }
    return (x) => one(argument(x));
  }
}
