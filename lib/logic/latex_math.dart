// SPDX-License-Identifier: GPL-3.0-or-later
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
