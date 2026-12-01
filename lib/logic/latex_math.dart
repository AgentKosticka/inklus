// SPDX-License-Identifier: GPL-3.0-or-later
import 'math_expr.dart';
import 'math_ink.dart' show mathBar, mathBigOperators;

/// LaTeX as a formula recogniser writes it, turned into what the function parser reads.
class LatexReading {
  /// `((9x^(2)-5x)/(3x))`, `lim(…,x->inf)`, `sqrt(…)`.
  final String text;

  /// Nothing in the LaTeX had to be dropped or guessed: every command was one that has a
  /// meaning here. A reading that is not clean is still offered, but not ahead of others.
  final bool clean;
  const LatexReading(this.text, this.clean);
}

const _names = {
  'sin', 'cos', 'tan', 'cot', 'sec', 'csc', 'ln', 'log', 'exp', 'max', 'min',
  'arcsin', 'arccos', 'arctan', 'sinh', 'cosh', 'tanh',
};

const _symbols = {
  'cdot': '*', 'times': '*', 'ast': '*', 'div': '/',
  'leq': '<=', 'le': '<=', 'leqslant': '<=', 'geq': '>=', 'ge': '>=', 'geqslant': '>=',
  'lt': '<', 'gt': '>',
  'pi': 'pi', 'infty': 'inf',
  'alpha': 'α', 'beta': 'β', 'gamma': 'γ', 'delta': 'δ', 'epsilon': 'ε', 'varepsilon': 'ε',
  'theta': 'θ', 'vartheta': 'θ', 'lambda': 'λ', 'mu': 'μ', 'sigma': 'σ', 'omega': 'ω',
  'phi': 'φ', 'varphi': 'φ', 'rho': 'ρ', 'tau': 'τ',
  'to': '->', 'rightarrow': '->', 'longrightarrow': '->',
  'lbrace': '(', 'rbrace': ')', 'lbrack': '(', 'rbrack': ')', 'vert': '|', 'mid': '|',
  '{': '(', '}': ')', '%': '',
  // Spacing.
  ',': '', ';': '', '!': '', ':': '', ' ': '', 'quad': '', 'qquad': '', 'displaystyle': '',
  'left': '', 'right': '', 'bigl': '', 'bigr': '', 'big': '', 'Big': '',
};

/// Commands that only say how what follows is set: the content is kept.
const _wrappers = {
  'mathrm', 'mathbf', 'mathit', 'mathsf', 'mathtt', 'text', 'textrm', 'operatorname', 'boldsymbol',
  'vec', 'bar', 'hat', 'overline', 'tilde', 'underline', 'it', 'rm', 'bf', 'tt',
};

/// A handwritten x is often given as the Greek chi it resembles.
const _lookalikes = {'chi': 'x', 'ell': 'l', 'imath': 'i', 'jmath': 'j'};

class _Latex {
  _Latex(this.s);
  final String s;
  int i = 0;
  bool clean = true;

  void space() {
    while (i < s.length && s[i] == ' ') {
      i++;
    }
  }

  /// The command at the cursor without its backslash, or null.
  String? command() {
    if (i >= s.length || s[i] != r'\') return null;
    var k = i + 1;
    if (k < s.length && !RegExp('[a-zA-Z]').hasMatch(s[k])) {
      i = k + 1;
      return s[k];
    }
    while (k < s.length && RegExp('[a-zA-Z]').hasMatch(s[k])) {
      k++;
    }
    final name = s.substring(i + 1, k);
    i = k;
    return name;
  }

  /// What follows as one argument: a group in braces, or a single item.
  String argument() {
    space();
    if (i < s.length && s[i] == '{') {
      i++;
      final inner = sequence('}');
      if (i < s.length) i++;
      return inner;
    }
    return item();
  }

  /// Everything up to [end] (not consumed), or to the end of the text.
  String sequence(String? end) {
    final out = StringBuffer();
    while (true) {
      space();
      if (i >= s.length || s[i] == end) break;
      // A closing brace nothing opened is dropped rather than read as part of the formula.
      if (s[i] == '}') {
        i++;
        clean = false;
        continue;
      }
      out.write(item(rest: () => sequence(end)));
    }
    return out.toString();
  }

  /// One item. [rest] reads everything after it in the same group, for the signs that take
  /// what follows them (a sum, an integral, a limit).
  String item({String Function()? rest}) {
    space();
    if (i >= s.length) return '';
    final ch = s[i];
    if (ch == '{') {
      i++;
      final inner = sequence('}');
      if (i < s.length) i++;
      return inner.isEmpty ? '' : '($inner)';
    }
    if (ch == '^' || ch == '_') {
      i++;
      final arg = argument();
      if (ch == '_' && RegExp(r'^[0-9a-zα-ω]$').hasMatch(arg)) return '_$arg';
      return '$ch($arg)';
    }
    if (ch == '[' || ch == ']') {
      i++;
      return ch == '[' ? '(' : ')';
    }
    if (ch != r'\') {
      i++;
      if (ch == '&' || ch == '~') return '';
      return ch;
    }
    final name = command()!;
    switch (name) {
      case 'frac' || 'dfrac' || 'tfrac':
        final top = argument(), bottom = argument();
        if (top.isEmpty || bottom.isEmpty) clean = false;
        return '(($top)/($bottom))';
      case 'sqrt':
        space();
        if (i < s.length && s[i] == '[') {
          i++;
          final index = sequence(']');
          if (i < s.length) i++;
          return 'root($index,${argument()})';
        }
        return 'sqrt(${argument()})';
      case 'lim' || 'log' when _limitAhead():
        // A recogniser often takes a handwritten "lim" for "log"; only a limit has an arrow
        // under it.
        space();
        i++;
        final under = argument();
        var body = rest?.call() ?? '';
        // "lim … = 3": what the limit is of ends at the equals sign.
        var after = '';
        var depth = 0;
        for (var k = 0; k < body.length; k++) {
          if (body[k] == '(') depth++;
          if (body[k] == ')') depth--;
          if (depth == 0 && body[k] == '=') {
            after = body.substring(k);
            body = body.substring(0, k);
            break;
          }
        }
        if (body.isEmpty) clean = false;
        return 'lim($body,$under)$after';
      case 'sum' || 'prod' || 'int':
        String? low, high;
        for (var n = 0; n < 2; n++) {
          space();
          if (i < s.length && s[i] == '_') {
            i++;
            low = argument();
          } else if (i < s.length && s[i] == '^') {
            i++;
            high = argument();
          }
        }
        final body = rest?.call() ?? '';
        if (low == null || high == null || body.isEmpty || name == 'prod') {
          clean = false;
          return body;
        }
        return '${name == 'sum' ? 'Σ' : '∫'}($low$mathBar$high$mathBar$body)';
      case 'begin' || 'end':
        clean = false;
        argument();
        return '';
      case r'\':
        clean = false;
        return '';
    }
    if (_names.contains(name)) return name;
    if (_symbols.containsKey(name)) return _symbols[name]!;
    if (_lookalikes.containsKey(name)) return _lookalikes[name]!;
    if (_wrappers.contains(name)) return argument();
    // Anything else has no meaning in a formula here.
    clean = false;
    return '';
  }

  /// A subscript with an arrow in it follows: the limit of something.
  bool _limitAhead() {
    var k = i;
    while (k < s.length && s[k] == ' ') {
      k++;
    }
    if (k >= s.length || s[k] != '_') return false;
    final close = s.indexOf('}', k);
    final under = close < 0 ? s.substring(k) : s.substring(k, close);
    return under.contains('arrow') || under.contains(r'\to');
  }
}

/// Converts [latex] as a recogniser gives it. Null when nothing usable is left.
LatexReading? latexToMath(String latex) {
  final reader = _Latex(latex.trim());
  String text;
  try {
    text = reader.sequence(null);
  } on RangeError {
    return null;
  }
  text = mathBigOperators(text.replaceAll(' ', ''));
  // A trailing sign that waits for something (the "=" at the end of a line of working) is not
  // part of the statement.
  text = text.replaceFirst(RegExp(r'=$'), '');
  if (text.isEmpty) return null;
  return LatexReading(text, reader.clean);
}


// ---------------------------------------------------------------- writing LaTeX

const _latexNames = {
  'sin', 'cos', 'tan', 'cot', 'sec', 'csc', 'ln', 'log', 'exp', 'max', 'min',
  'arcsin', 'arccos', 'arctan', 'sinh', 'cosh', 'tanh',
};
const _latexGreek = {
  'α': r'\alpha', 'β': r'\beta', 'γ': r'\gamma', 'δ': r'\delta', 'ε': r'\varepsilon',
  'θ': r'\theta', 'λ': r'\lambda', 'μ': r'\mu', 'σ': r'\sigma', 'ω': r'\omega',
  'φ': r'\varphi', 'ρ': r'\rho', 'τ': r'\tau', 'π': r'\pi',
};
const _latexComparisons = {'=': '=', '<': '<', '>': '>', '<=': r'\leq ', '>=': r'\geq '};

class _LatexWriter {
  static int rank(Expr e) => switch (e.op) {
    Op.add || Op.sub => 1,
    Op.neg => 2,
    Op.mul => 3,
    Op.div => 5,
    Op.pow => 4,
    _ => 6,
  };

  String fenced(Expr e) => '\\left(${write(e)}\\right)';
  String atLeast(Expr e, int least) => rank(e) < least ? fenced(e) : write(e);

  String number(double v) {
    final s = v.toString();
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  String identifier(String name) {
    final head = _latexGreek[name[0]] ?? name[0];
    final rest = name.substring(1).replaceFirst('_', '');
    return rest.isEmpty ? head : '${head}_{$rest}';
  }

  String named(String name) => _latexNames.contains(name) ? '\\$name' : '\\operatorname{$name}';

  String write(Expr e) {
    final a = e.args;
    switch (e.op) {
      case Op.number:
        return number(e.value);
      case Op.variable:
        return e.name.isEmpty ? '' : identifier(e.name);
      case Op.constant:
        return switch (e.name) {
          'pi' => r'\pi ',
          'inf' => r'\infty ',
          _ => e.name,
        };
      case Op.neg:
        return '-${atLeast(a[0], 3)}';
      case Op.add:
        return '${write(a[0])}+${atLeast(a[1], 2)}';
      case Op.sub:
        return '${write(a[0])}-${atLeast(a[1], 2)}';
      case Op.mul:
        final dot = a[1].op == Op.number || (a[1].op == Op.pow && a[1].args[0].op == Op.number);
        return '${atLeast(a[0], 3)}${dot ? r'\cdot ' : ' '}${atLeast(a[1], 3)}';
      case Op.div:
        return '\\frac{${write(a[0])}}{${write(a[1])}}';
      case Op.pow:
        final base = rank(a[0]) < 6 || (a[0].op == Op.number && a[0].value < 0) ? fenced(a[0]) : write(a[0]);
        return '$base^{${write(a[1])}}';
      case Op.abs:
        return '\\left|${write(a[0])}\\right|';
      case Op.factorial:
        return '${atLeast(a[0], 6)}!';
      case Op.call:
        if (e.name == 'sqrt') return '\\sqrt{${write(a[0])}}';
        if (e.name == 'cbrt') return '\\sqrt[3]{${write(a[0])}}';
        if (e.name == 'root' || e.name == 'nthroot') return '\\sqrt[${write(a[0])}]{${write(a[1])}}';
        if (e.name == 'abs') return '\\left|${write(a[0])}\\right|';
        if (e.name == 'log' && a.length == 2) return '\\log_{${write(a[0])}}${fenced(a[1])}';
        return '${named(e.name)}\\left(${a.map(write).join(',')}\\right)';
      case Op.user:
        return "${identifier(e.name)}${"'" * e.order}\\left(${a.map(write).join(',')}\\right)";
      case Op.derivative:
        return '\\frac{d}{d${identifier(e.name.isEmpty ? 'x' : e.name)}}${fenced(a[0])}';
      case Op.integral:
        return '\\int_{${write(a[1])}}^{${write(a[2])}}${atLeast(a[0], 2)}\\,d${identifier(e.name.isEmpty ? 'x' : e.name)}';
      case Op.limit:
        final side = e.order == 0 ? '' : (e.order > 0 ? '^{+}' : '^{-}');
        return '\\lim_{${identifier(e.name.isEmpty ? 'x' : e.name)}\\to ${write(a[1])}$side}${atLeast(a[0], 3)}';
      case Op.series:
        return '${e.order == 0 ? r'\sum' : r'\prod'}_{${identifier(e.name)}=${write(a[0])}}^{${write(a[1])}}${atLeast(a[2], 3)}';
    }
  }
}

/// The statement [text], as the function parser reads it, written as LaTeX: what is copied out
/// of a function field, so that it can be pasted into anything that takes a formula. Null when
/// [text] is not a statement.
String? mathToLatex(String text, {Set<String> functions = const {}}) {
  final relation = parseRelation(text, functions: functions);
  if (relation == null) return null;
  final w = _LatexWriter();
  final sign = _latexComparisons[relation.comparison] ?? relation.comparison;
  final left = relation.left, name = relation.name;
  final right = w.write(relation.right);
  if (left != null) return '${w.write(left)}$sign$right'.trim();
  if (name == null) return right.trim();
  return '${w.identifier(name)}\\left(${relation.inputs.map(w.identifier).join(',')}\\right)$sign$right'.trim();
}

/// What a formula copied from somewhere else says in the text a function field holds. LaTeX
/// (with or without its dollar signs) is converted; anything else is taken as it is, on one line.
String pastedMath(String clipboard) {
  var text = clipboard.trim().replaceAll(RegExp(r'\s*\n\s*'), ' ');
  text = text.replaceAll(RegExp(r'^\$\$?|\$\$?$'), '').trim();
  text = text.replaceAll(RegExp(r'^\\[\(\[]|\\[\)\]]$'), '').trim();
  if (!looksLikeLatex(text)) return text;
  return latexToMath(text)?.text ?? text;
}

/// A backslash or a brace: something the function parser never has in its own text.
bool looksLikeLatex(String text) => text.contains(r'\') || text.contains('{');
