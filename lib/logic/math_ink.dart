// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math' as math;
import 'dart:ui';

import '../models/stroke.dart';
import 'ink_memory.dart';
import 'math_expr.dart' show parseRelation;

/// Reads a run of handwriting that stands on one line and returns candidates, best first.
typedef InkLineReader = Future<List<String>> Function(List<Stroke> strokes);

/// Reads a handwritten formula the way it is laid out on paper: a fraction with its bar, a power
/// raised next to its base, an index lowered, a root with what stands under it.
///
/// A handwriting recogniser reads one line of text. Written mathematics is not one line, so the
/// strokes are first taken apart by where they lie: every fraction bar, every root sign and every
/// raised or lowered group is found from the geometry, and only the plain runs between them are
/// handed to [readLine]. The parts are put back together as text the function parser reads:
/// `((1)/(2))`, `x^(2)`, `sqrt(x+1)`, `log_2(x)`.
///
/// Returns the readings worth offering, best first; empty when nothing was read. Nothing is
/// corrected or guessed here beyond the layout.
Future<List<String>> readMathInk(
  List<Stroke> strokes,
  InkLineReader readLine, {
  InkMemory? memory,
}) async => (await readMath(strokes, readLine, memory: memory)).readings;

/// A run of symbols on one line, as it was read.
class MathRun {
  /// The strokes of every symbol of the run, left to right.
  final List<List<Stroke>> symbols;

  /// How far each symbol hangs below and rises above the line its neighbours stand on.
  final List<double> low, high;

  /// What it may say, best first.
  final List<String> options;
  const MathRun(this.symbols, this.low, this.high, this.options);
}

/// A formula read from handwriting: what it says, and enough of how it was taken apart to learn
/// from the user's correction of it.
class MathReading {
  MathReading._(this._pieces, this.runs, {this.personal = false, this.first = const [], this.last = const []});

  static final empty = MathReading._(const [], const []);

  /// A symbol in it was read from the user's own samples rather than by the recogniser.
  final bool personal;

  /// Readings from elsewhere (the formula model), offered before and after this one's own.
  final List<String> first, last;

  /// This reading with [other], what the formula model made of the same strokes, among the
  /// readings on offer. A clean reading of the model that is a statement goes first: it sees the
  /// whole layout. Unless the user's own samples had a say in this one and the two differ:
  /// what the user taught outweighs what the model thinks. An unclean one is offered last.
  MathReading preferring(String? other, {required bool clean}) {
    if (other == null || other.isEmpty || parseRelation(other) == null) return this;
    final own = readings.firstOrNull;
    final leads = clean && !(personal && own != null && own != other && parseRelation(own) != null);
    return MathReading._(
      _pieces,
      runs,
      personal: personal,
      first: leads ? [other] : const [],
      last: leads ? const [] : [other],
    );
  }

  /// The formula as pieces of text: what the layout put there (brackets, `/`, `sqrt(`) and, as
  /// numbers, the runs that were read.
  final List<Object> _pieces;
  final List<MathRun> runs;

  /// The readings worth offering, best first.
  late final List<String> readings = () {
    if (runs.isEmpty) return [...first, ...last];
    String join(int? swap, [String? other]) => [
      for (final p in _pieces) p is int ? (p == swap ? other! : runs[p].options.first) : p as String,
    ].join();
    final best = join(null);
    final all = <String>{if (best.trim().isNotEmpty) best};
    // Then the ones that differ from the best in a single run.
    for (var k = 0; k < runs.length && all.length < 6; k++) {
      // Only readings as plausible as the best one: a stray letter more is a worse guess.
      final limit = _strays(runs[k].options.first);
      for (final other in runs[k].options.skip(1).where((o) => _strays(o) <= limit).take(2)) {
        all.add(join(k, other));
      }
    }
    final list = [
      for (final r in all)
        if (r.trim().isNotEmpty) mathBigOperators(r),
    ];
    for (final extra in last) {
      if (!list.contains(extra)) list.add(extra);
    }
    for (final extra in first.reversed) {
      list
        ..remove(extra)
        ..insert(0, extra);
    }
    // A lone 9 or 4 said to equal something in x is a y that was misread: no function is
    // written "9 = …".
    if (RegExp(r'^[94gq]=.*x').hasMatch(best)) list.insert(0, 'y${best.substring(1)}');
    return list;
  }();

  /// What every run says in [confirmed], the text the user accepted or corrected, where that
  /// text still has the layout that was read. Null when it was rewritten beyond that.
  Map<int, String>? _runsIn(String confirmed) {
    final pattern = StringBuffer('^');
    final order = <int>[];
    for (final p in _pieces) {
      if (p is int) {
        pattern.write('(.*?)');
        order.add(p);
      } else {
        pattern.write(RegExp.escape((p as String).replaceAll(' ', '')));
      }
    }
    pattern.write(r'$');
    final match = RegExp(pattern.toString()).firstMatch(confirmed.replaceAll(' ', ''));
    if (match == null) return null;
    return {for (var k = 0; k < order.length; k++) order[k]: match[k + 1]!};
  }

  /// Teaches [memory] what the symbols of this formula are, from [confirmed], the text the user
  /// plotted: every symbol of every run that has as many characters as it has symbols is kept
  /// with its character. That covers what was read right and, above all, what was corrected.
  /// Returns how many symbols were learned.
  int teach(InkMemory memory, String confirmed) {
    final said = _runsIn(confirmed.toLowerCase());
    if (said == null) return 0;
    var learned = 0;
    for (final entry in said.entries) {
      final run = runs[entry.key], text = entry.value;
      if (text.length != run.symbols.length) continue;
      for (var k = 0; k < text.length; k++) {
        memory.learn(text[k], run.symbols[k], low: run.low[k], high: run.high[k]);
        learned++;
      }
    }
    return learned;
  }
}

/// Sums and integrals as the layout wrote them, `Σ(from|to|body)` and `∫(from|to|body)` with
/// [mathBar] between the parts, as the parser reads them: `sum(k, 1, n, body)` when the lower limit
/// says `k=1`, and `int(body, x, from, to)` with the variable taken from the `dx` the body ends in.
String mathBigOperators(String text) {
  var out = text;
  for (var guard = 0; guard < 8; guard++) {
    final at = out.lastIndexOf(RegExp('[Σ∫]\\('));
    if (at < 0) break;
    var depth = 0, end = -1;
    for (var k = at + 1; k < out.length; k++) {
      if (out[k] == '(') depth++;
      if (out[k] == ')' && --depth == 0) {
        end = k;
        break;
      }
    }
    if (end < 0) break;
    final parts = out.substring(at + 2, end).split(mathBar);
    if (parts.length != 3) break;
    final from = parts[0], to = parts[1];
    var body = parts[2];
    String written;
    if (out[at] == 'Σ') {
      final equals = from.indexOf('=');
      final letter = equals == 1 ? from[0] : 'k';
      written = 'sum($letter,${equals == 1 ? from.substring(2) : from},$to,$body)';
    } else {
      var letter = 'x';
      final dx = RegExp(r'd([a-zα-ω])$').firstMatch(body);
      if (dx != null && body.length > 2) {
        letter = dx[1]!;
        body = body.substring(0, dx.start);
      }
      written = 'int($body,$letter,$from,$to)';
    }
    out = out.substring(0, at) + written + out.substring(end + 1);
  }
  return out;
}

/// Stands between the parts of a sum or integral before [mathBigOperators] writes it out.
const mathBar = '\uE002';

/// The height of an ordinary symbol in [strokes].
double typicalInkHeight(List<Stroke> strokes) {
  final marks = [
    for (final s in strokes)
      if (s.points.isNotEmpty) _Mark(s),
  ];
  return marks.isEmpty ? 20 : _typicalHeight(marks);
}

/// [strokes] with the flat lead-in cut off every root sign that has one. Many hands start a
/// root with a short horizontal stroke; left in, a recogniser reads a minus in front of the root.
List<Stroke> trimRootLeads(List<Stroke> strokes) {
  final marks = [
    for (final s in strokes)
      if (s.points.isNotEmpty) _Mark(s),
  ];
  if (marks.isEmpty) return strokes;
  final typical = _typicalHeight(marks);
  final reader = _Reader((_) async => const [], typical, null);
  return [
    for (final s in strokes)
      if (s.points.isEmpty) s else reader._withoutLead(_Mark(s)),
  ];
}

/// The lines of a piece of handwriting, top to bottom: a derivation, or a system of equations.
/// Strokes belong to one line as long as each begins before the ones above it have ended, give
/// or take; a clear gap starts the next line. A fraction, with what is over and under its bar,
/// is one line.
List<List<Stroke>> mathLines(List<Stroke> strokes) {
  final marks = [
    for (final s in strokes)
      if (s.points.isNotEmpty) _Mark(s),
  ]..sort((a, b) => a.box.top.compareTo(b.box.top));
  if (marks.isEmpty) return const [];
  final typical = _typicalHeight(marks);
  final lines = <List<_Mark>>[];
  var bottom = double.negativeInfinity;
  for (final m in marks) {
    if (lines.isEmpty || m.box.top > bottom + typical * 0.55) {
      lines.add([m]);
      bottom = m.box.bottom;
    } else {
      lines.last.add(m);
      bottom = math.max(bottom, m.box.bottom);
    }
  }
  return [
    for (final line in lines) [for (final m in line) m.stroke],
  ];
}

/// Reads every line of [strokes] as a formula of its own. See [mathLines].
Future<List<MathReading>> readMathLines(
  List<Stroke> strokes,
  InkLineReader readLine, {
  InkMemory? memory,
}) async => [
  for (final line in mathLines(strokes)) await readMath(line, readLine, memory: memory),
];

/// [readMathInk] with what is needed to learn from the outcome. With [memory], symbols that look
/// like ones the user has confirmed before are read as those were.
Future<MathReading> readMath(
  List<Stroke> strokes,
  InkLineReader readLine, {
  InkMemory? memory,
}) async {
  final marks = [
    for (final s in strokes)
      if (s.points.isNotEmpty) _Mark(s),
  ];
  if (marks.isEmpty) return MathReading.empty;
  final reader = _Reader(readLine, _typicalHeight(marks), memory);
  final text = [for (final p in await reader.layout(marks, 0)) p.first].join();
  // The text holds a token for every run; between them is what the layout wrote.
  final pieces = <Object>[];
  var at = 0;
  for (final token in _Reader.token.allMatches(text)) {
    if (token.start > at) pieces.add(text.substring(at, token.start));
    pieces.add(int.parse(token[1]!));
    at = token.end;
  }
  if (at < text.length) pieces.add(text.substring(at));
  // An index that is one digit or letter is written without brackets: f_1, log_2.
  for (var k = 1; k + 1 < pieces.length; k++) {
    final run = pieces[k], before = pieces[k - 1], after = pieces[k + 1];
    if (run is! int || before is! String || after is! String) continue;
    if (!before.endsWith('_(') || !after.startsWith(')')) continue;
    if (!RegExp(r'^[0-9a-z]$').hasMatch(reader.runs[run].options.first)) continue;
    pieces[k - 1] = before.substring(0, before.length - 1);
    pieces[k + 1] = after.substring(1);
  }
  return MathReading._(pieces, reader.runs, personal: reader.personal);
}

const _signs = {
  '×': 'x', '✕': 'x', '✗': 'x', 'χ': 'x', 'X': 'x', 'Х': 'x', 'х': 'x',
  '—': '-', '–': '-', '−': '-', '_': '-', '~': '-', '¬': '-', '‐': '-', '⁻': '-', '→': '-',
  '≈': '=', '≡': '=', '﹦': '=', '＝': '=',
  '{': '(', '[': '(', '}': ')', ']': ')',
  '²': '2', '³': '3', '¹': '1', '⁰': '0',
  'ˆ': '^', '·': '*', '•': '*', '∙': '*', '÷': '/', ':': '/', '\\': '/',
  '"': '', "'": '', '`': '', ' ': '', '!': '1',
};

/// Letters a text recogniser often gives for a badly written digit or sign.
const _lookalikes = {
  'g': '9', 'q': '9', 'z': '2', 'Z': '2', 'l': '1', 'I': '1', '|': '1', 'i': '1',
  'O': '0', 'o': '0', 'S': '5', 's': '5', 'B': '8', 'G': '6', 'T': '+', 't': '+', 'J': '3',
};

/// Names that are words in a formula; their letters are not misread digits.
final _words = RegExp(
  r'sqrt|sinh|cosh|tanh|sin|sen|cos|tan|tg|cot|sec|csc|ln|log|lim|exp|abs|max|min|mod|int|sum|pi',
  caseSensitive: false,
);

/// What a text recogniser made of a piece of a formula ([raw], best first), as readings in the
/// signs formulas are written in, most plausible first.
///
/// A recogniser of words reads handwriting as words: a minus comes back as a tilde or an
/// underscore, x as a multiplication sign, and among its first guesses for a hasty 9 there is an
/// a or a g before the 9. So the signs are made plain, and of the recogniser's first three
/// guesses the one that looks most like mathematics is taken: the fewer stray letters, the
/// better. Beyond that its order stands. Letters are not turned into the digits they resemble:
/// a letter is as good a symbol as a digit (the app learns from corrections which one this hand
/// means, see [InkMemory]). Such readings are only added at the very end, as a last offer.
List<String> mathReadings(List<String> raw) {
  final plain = <String>[], last = <String>[];
  for (final candidate in raw) {
    var text = candidate.trim();
    _signs.forEach((from, to) => text = text.replaceAll(from, to));
    if (text.isEmpty) continue;
    if (!plain.contains(text)) plain.add(text);
    // Outside the words of mathematics, a letter that looks like a digit may be one.
    final coerced = StringBuffer();
    var at = 0;
    for (final word in _words.allMatches(text)) {
      coerced.write(_coerce(text.substring(at, word.start)));
      coerced.write(word[0]!.toLowerCase());
      at = word.end;
    }
    coerced.write(_coerce(text.substring(at)));
    if (coerced.isNotEmpty) last.add(coerced.toString());
  }
  final head = plain.take(3).toList();
  final order = [for (var k = 0; k < head.length; k++) k]
    ..sort((a, b) {
      final byStrays = _strays(head[a]).compareTo(_strays(head[b]));
      return byStrays != 0 ? byStrays : a.compareTo(b);
    });
  final out = [for (final k in order) head[k], ...plain.skip(3)];
  for (final text in last) {
    if (!out.contains(text)) out.add(text);
  }
  return out;
}

String _coerce(String text) {
  final out = StringBuffer();
  for (var k = 0; k < text.length; k++) {
    final ch = text[k];
    // The name of a function in front of its bracket stays a letter: f(x), g(x).
    final names = k + 1 < text.length && text[k + 1] == '(' && RegExp('[a-zA-Z]').hasMatch(ch);
    out.write(names ? ch : (_lookalikes[ch] ?? ch));
  }
  return out.toString();
}

/// How many characters of [text] are not what a formula in x is usually made of.
int _strays(String text) {
  final rest = text.replaceAll(_words, '');
  var count = 0;
  for (var k = 0; k < rest.length; k++) {
    final ch = rest[k];
    if ('0123456789xye+-*/^=().,<>'.contains(ch)) continue;
    // A letter right before a bracket names a function.
    if (k + 1 < rest.length && rest[k + 1] == '(' && RegExp('[a-z]').hasMatch(ch)) continue;
    count += RegExp('[a-zA-Z]').hasMatch(ch) ? 1 : 2;
  }
  return count;
}

/// One stroke with what the layout needs to know about it.
class _Mark {
  _Mark(this.stroke) : box = _boundsOf(stroke);
  final Stroke stroke;
  final Rect box;

  static Rect _boundsOf(Stroke s) {
    var l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
    for (final p in s.points) {
      l = math.min(l, p.x);
      t = math.min(t, p.y);
      r = math.max(r, p.x);
      b = math.max(b, p.y);
    }
    return Rect.fromLTRB(l, t, r, b);
  }

  /// A straight stroke lying flat: a minus, half of an equals sign, or a fraction bar.
  bool flat(double typical) {
    if (box.width < typical * 0.35) return false;
    if (box.height > math.max(box.width * 0.22, typical * 0.12)) return false;
    // Drawn in one go from one end to the other, not back and forth.
    final travelled = _length(stroke);
    return travelled < box.width * 1.35;
  }
}

double _length(Stroke s) {
  var total = 0.0;
  for (var k = 1; k < s.points.length; k++) {
    total += (s.points[k].offset - s.points[k - 1].offset).distance;
  }
  return total;
}

/// The height of an ordinary written symbol: the median of the strokes that are not flat or dots.
double _typicalHeight(List<_Mark> marks) {
  final heights = [
    for (final m in marks)
      if (m.box.height > m.box.width * 0.5 && m.box.height > 2) m.box.height,
  ]..sort();
  if (heights.isEmpty) {
    final widths = [for (final m in marks) m.box.width]..sort();
    return math.max(8, widths[widths.length ~/ 2] * 0.8);
  }
  return heights[heights.length ~/ 2];
}

Rect _union(Iterable<_Mark> marks) => marks.map((m) => m.box).reduce((a, b) => a.expandToInclude(b));

/// A piece of the formula with its place: a symbol, or a whole fraction or root.
class _Atom {
  _Atom(this.marks, this.box, {this.text, this.plain = false});

  /// The strokes of a plain symbol, read later together with its neighbours.
  final List<_Mark> marks;
  final Rect box;

  /// What a structure (fraction, root) reads as: its candidates. Null for a plain symbol.
  final List<String>? text;
  final bool plain;
}

class _Reader {
  _Reader(this.readLine, this.typical, this.memory);

  final InkLineReader readLine;
  final double typical;
  final InkMemory? memory;

  /// Every run read so far. In the text being put together a run is a token with its number,
  /// so that it can be found again whatever it ends up inside.
  final runs = <MathRun>[];

  /// The user's samples changed what a run says.
  bool personal = false;
  static final token = RegExp('\uE000([0-9]+)\uE001');

  /// The symbols of a run in the light of what is known about this hand: the best reading with
  /// as many characters as there are symbols, with every symbol the samples are sure of put
  /// right, comes first.
  List<String> _personal(List<String> options, MathRun run) {
    final n = run.symbols.length;
    final sure = List<String?>.filled(n, null);
    var any = false;
    for (var k = 0; k < n; k++) {
      final match = memory?.match(run.symbols[k], low: run.low[k], high: run.high[k]);
      if (match != null && match.sure) {
        sure[k] = match.label;
        any = true;
      }
    }
    final base = options.where((o) => o.length == n).firstOrNull;
    final out = StringBuffer();
    for (var k = 0; k < n; k++) {
      var ch = sure[k] ?? (base == null ? null : base[k]);
      if (ch == null) return options;
      // Nothing that stands on the line hangs below it: a "9" or "4" with a tail down there
      // is a y, unless the samples say otherwise.
      if (sure[k] == null && '94gq'.contains(ch) && run.low[k] > 0.3) {
        ch = 'y';
        any = true;
      }
      out.write(ch);
    }
    if (!any) return options;
    final better = out.toString();
    if (options.isEmpty || better != options.first) personal = true;
    return [better, ...options.where((o) => o != better)];
  }

  /// Structures inside structures deeper than this are not followed: nobody writes them, and
  /// a page of scribble must not send the reader in circles.
  static const _maxDepth = 5;

  /// The readings of [marks], piece by piece from left to right. Every piece is a list of
  /// candidates, best first, never empty.
  Future<List<List<String>>> layout(List<_Mark> marks, int depth) async {
    if (marks.isEmpty) return const [];
    final atoms = await _atoms(marks, depth);
    atoms.sort((a, b) => a.box.left.compareTo(b.box.left));
    return _line(atoms, depth);
  }

  Future<String> _text(List<_Mark> marks, int depth) async =>
      [for (final p in await layout(marks, depth)) p.first].join();

  Future<List<_Atom>> _atoms(List<_Mark> marks, int depth) async {
    final rest = [...marks];
    final atoms = <_Atom>[];
    if (depth < _maxDepth) {
      // Sums and integrals: a tall sign with something small at its head and at its foot. What
      // follows it on the line is what is summed or integrated.
      for (final sign in [...rest]) {
        if (!rest.contains(sign) || sign.flat(typical) || sign.box.height < typical * 1.5) continue;
        bool beside(_Mark m) =>
            !identical(m, sign) &&
            m.box.height < sign.box.height * 0.6 &&
            m.box.center.dx > sign.box.left - typical &&
            m.box.center.dx < sign.box.right + typical * 1.3;
        final head = [
          for (final m in rest)
            if (beside(m) && m.box.center.dy < sign.box.top + sign.box.height * 0.2) m,
        ];
        final foot = [
          for (final m in rest)
            if (beside(m) && m.box.center.dy > sign.box.bottom - sign.box.height * 0.2) m,
        ];
        if (head.isEmpty || foot.isEmpty) continue;
        final limits = [...head, ...foot];
        final edge = limits.map((m) => m.box.right).fold(sign.box.right, math.max);
        final body = [
          for (final m in rest)
            if (!identical(m, sign) && !limits.contains(m) && m.box.left > sign.box.center.dx) m,
        ];
        if (body.isEmpty || body.any((m) => m.box.center.dx < edge - typical)) continue;
        // Under or over a longer fraction bar it belongs to that fraction, and is read with it.
        final spanned = rest.any(
          (m) =>
              m.flat(typical) &&
              !limits.contains(m) &&
              m.box.left < sign.box.left - typical * 0.2 &&
              m.box.right > sign.box.right,
        );
        if (spanned) continue;
        final from = await _text(foot, depth + 1), to = await _text(head, depth + 1);
        final inside = await _text(body, depth + 1);
        if (from.trim().isEmpty || to.trim().isEmpty || inside.trim().isEmpty) continue;
        // A sum sign is about as wide as it is tall; an integral sign is slim.
        final sum = sign.box.width > sign.box.height * 0.5;
        final used = [sign, ...limits, ...body];
        rest.removeWhere(used.contains);
        atoms.add(
          _Atom(used, _union(used), text: ['${sum ? 'Σ' : '∫'}($from$mathBar$to$mathBar$inside)']),
        );
      }
    }
    if (depth < _maxDepth) {
      // Roots are found first, but only to know what lies under their roofs: a fraction bar in
      // there belongs to the root and is read with it.
      final roots = _roots(rest);
      bool underRoof(_Mark m) =>
          roots.any((r) => !r.sign.contains(m) && r.under.contains(m.box.center));
      // Fractions, the widest bar first: the bar of a fraction inside another is shorter.
      final bars = [
        for (final m in rest)
          if (m.flat(typical) && !underRoof(m) && !roots.any((r) => r.sign.contains(m))) m,
      ]..sort((a, b) => b.box.width.compareTo(a.box.width));
      for (final bar in bars) {
        if (!rest.contains(bar)) continue;
        final over = <_Mark>[], under = <_Mark>[];
        // Far enough for a numerator that is itself tall (powers, a hat on a 5).
        final reach = typical * 4.5;
        // A bar drawn by hand slopes: what is over and under it is judged where it stands.
        final first = bar.stroke.points.first, last = bar.stroke.points.last;
        double barY(double x) => (last.x - first.x).abs() < 1
            ? bar.box.center.dy
            : first.y + (last.y - first.y) * ((x - first.x) / (last.x - first.x)).clamp(0.0, 1.0);
        for (final m in rest) {
          if (identical(m, bar)) continue;
          final x = m.box.center.dx;
          // Only what stands over or under the bar itself: an equals sign in front of a long
          // bar is beside it.
          if (x < bar.box.left - typical * 0.25 || x > bar.box.right + typical * 0.25) continue;
          final y = barY(x);
          if (m.box.center.dy < y && m.box.bottom <= y + typical * 0.3 && y - m.box.bottom < reach) {
            over.add(m);
          } else if (m.box.center.dy > y && m.box.top >= y - typical * 0.3 && m.box.top - y < reach) {
            under.add(m);
          }
        }
        if (over.isEmpty || under.isEmpty) continue;
        // Two flat strokes one above the other with nothing else are an equals sign.
        if (_equalsPair(bar, over, under)) continue;
        final top = await _text(over, depth + 1), bottom = await _text(under, depth + 1);
        if (top.trim().isEmpty || bottom.trim().isEmpty) continue;
        final used = [bar, ...over, ...under];
        rest.removeWhere(used.contains);
        atoms.add(_Atom(used, _union(used), text: ['(($top)/($bottom))']));
      }
      // Roots: everything under the roof is what the root is taken of.
      for (final root in _roots(rest)) {
        if (!root.sign.every(rest.contains)) continue;
        final inside = [
          for (final m in rest)
            if (!root.sign.contains(m) && root.under.contains(m.box.center)) m,
        ];
        if (inside.isEmpty) continue;
        final body = await _text(inside, depth + 1);
        if (body.trim().isEmpty) continue;
        final used = [...root.sign, ...inside];
        rest.removeWhere(used.contains);
        atoms.add(_Atom(used, _union(used), text: ['sqrt($body)']));
      }
    }
    // What is left are symbols: strokes that touch or cross belong to one.
    final groups = <List<_Mark>>[];
    for (final m in rest..sort((a, b) => a.box.left.compareTo(b.box.left))) {
      final home = groups.where((g) => g.any((o) => _sameSymbol(o, m))).toList();
      if (home.isEmpty) {
        groups.add([m]);
      } else {
        home.first.add(m);
        for (final other in home.skip(1)) {
          home.first.addAll(other);
          groups.remove(other);
        }
      }
    }
    for (final g in groups) {
      atoms.add(_Atom(g, _union(g), plain: true));
    }
    return atoms;
  }

  bool _equalsPair(_Mark bar, List<_Mark> over, List<_Mark> under) {
    final others = [...over, ...under];
    if (others.length != 1) return false;
    final other = others.single;
    if (!other.flat(typical)) return false;
    final gap = (other.box.center.dy - bar.box.center.dy).abs();
    return gap < typical * 0.8 &&
        other.box.width > bar.box.width * 0.5 &&
        other.box.width < bar.box.width * 2;
  }

  /// The root signs among [marks], with what lies under each.
  List<_Root> _roots(List<_Mark> marks) {
    final found = <_Root>[];
    for (final m in marks) {
      final one = _rootInOne(m);
      if (one != null) found.add(one);
    }
    // A sign made of two strokes: a tick, and a roof drawn separately from its top.
    for (final roof in marks) {
      if (!roof.flat(typical) || roof.box.width < typical * 1.1) continue;
      if (found.any((r) => r.sign.contains(roof) || r.under.contains(roof.box.center))) continue;
      final y = roof.box.center.dy;
      bool inSpan(_Mark m) => m.box.center.dx > roof.box.left && m.box.center.dx < roof.box.right;
      final above = marks.any(
        (m) => !identical(m, roof) && inSpan(m) && m.box.bottom < y && y - m.box.bottom < typical * 2,
      );
      if (above) continue;
      final ticks = [
        for (final m in marks)
          if (!identical(m, roof) &&
              !m.flat(typical) &&
              m.box.height > typical * 0.5 &&
              (m.box.right - roof.box.left).abs() < typical * 0.7 &&
              m.box.top < y + typical * 0.5 &&
              m.box.bottom > y + typical * 0.5)
            m,
      ];
      if (ticks.isEmpty) continue;
      final tick = ticks.first;
      found.add(
        _Root(
          [tick, roof],
          Rect.fromLTRB(
            math.min(roof.box.left, tick.box.right) - typical * 0.1,
            y,
            roof.box.right + typical * 0.3,
            math.max(tick.box.bottom, y + typical * 1.6) + typical * 0.4,
          ),
        ),
      );
    }
    return found;
  }

  /// The stroke of [m] without the lead-in of the root sign it is, or as it is.
  Stroke _withoutLead(_Mark m) {
    if (_rootInOne(m) == null) return m.stroke;
    final points = m.stroke.points;
    // The foot of the tick: the lowest point in the first half of the stroke.
    var low = 0;
    for (var k = 1; k < points.length ~/ 2; k++) {
      if (points[k].y > points[low].y) low = k;
    }
    final kept = [
      for (var k = 0; k < points.length; k++)
        if (k >= low || points[k].x >= points[low].x - typical * 0.2) points[k],
    ];
    if (kept.length == points.length || kept.length < 4) return m.stroke;
    return m.stroke.copyWith(points: kept);
  }

  /// A root sign drawn in one stroke: a tick that comes up from below and runs on into a long
  /// roof along the top. However it starts (a small hook, or a minus sign it was joined to) and
  /// however it ends (many people close the roof with a stroke down), the roof is what counts.
  _Root? _rootInOne(_Mark m) {
    final box = m.box;
    if (box.width < typical * 1.3 || box.height < typical * 0.6) return null;
    final points = m.stroke.points;
    if (points.length < 4) return null;
    // The roof: the longest stretch that stays in the top quarter of the stroke.
    final band = box.top + math.max(box.height * 0.25, typical * 0.2);
    var bestFrom = -1, bestTo = -1, from = -1;
    for (var k = 0; k <= points.length; k++) {
      final inBand = k < points.length && points[k].y <= band;
      if (inBand && from < 0) from = k;
      if (!inBand && from >= 0) {
        final to = k - 1;
        if (bestFrom < 0 ||
            (points[to].x - points[from].x).abs() > (points[bestTo].x - points[bestFrom].x).abs()) {
          bestFrom = from;
          bestTo = to;
        }
        from = -1;
      }
    }
    if (bestFrom <= 0) return null;
    final roofLeft = math.min(points[bestFrom].x, points[bestTo].x);
    final roofRight = math.max(points[bestFrom].x, points[bestTo].x);
    if (roofRight - roofLeft < math.max(typical * 1.1, box.width * 0.4)) return null;
    // Before the roof the stroke comes up from the bottom, close to where the roof begins.
    var low = 0;
    for (var k = 1; k < bestFrom; k++) {
      if (points[k].y > points[low].y) low = k;
    }
    if (points[low].y < box.top + box.height * 0.6) return null;
    if ((points[low].x - roofLeft).abs() > typical * 1.2) return null;
    // However long the stroke runs in before the tick, it is the sign's own beginning: many
    // hands start a root with a flat lead-in, and it is not a minus.
    return _Root(
      [m],
      Rect.fromLTRB(roofLeft - typical * 0.1, box.top, roofRight + typical * 0.3, box.bottom + typical * 0.5),
    );
  }

  /// Whether two strokes are parts of one symbol: they overlap (an x, a plus), or one sits right
  /// over the other (an equals sign, the dot of an i).
  bool _sameSymbol(_Mark a, _Mark b) {
    final slack = typical * 0.08;
    final overlap = math.min(a.box.right, b.box.right) - math.max(a.box.left, b.box.left);
    final narrow = math.min(a.box.width, b.box.width);
    // The strokes of one symbol lie over each other sideways too. A power touches the corner of
    // its base and no more: that is two symbols.
    if (a.box.inflate(slack).overlaps(b.box.inflate(slack)) && overlap > narrow * 0.3) {
      // A long flat stroke that merely passes under or over something is not part of it.
      final wide = a.box.width > b.box.width ? a : b, small = identical(wide, a) ? b : a;
      // (The bar of a plus or of an f is flat too, but no longer than a symbol is.)
      if (wide.flat(typical) &&
          wide.box.width > math.max(small.box.width * 2.2, typical * 2) &&
          !small.flat(typical)) {
        return false;
      }
      return true;
    }
    final gap = math.max(a.box.top, b.box.top) - math.min(a.box.bottom, b.box.bottom);
    // Stacked: an equals sign, or a dot over its stem.
    if (overlap > math.max(narrow * 0.6, 0) && gap < typical * 0.55) {
      final bothFlat = a.flat(typical) && b.flat(typical);
      final dot = math.min(a.box.longestSide, b.box.longestSide) < typical * 0.3;
      return bothFlat || dot;
    }
    return false;
  }

  /// Reads [atoms], which lie left to right, as a line with raised and lowered groups.
  Future<List<List<String>>> _line(List<_Atom> atoms, int depth) async {
    final out = <List<String>>[];
    var run = <_Atom>[];
    Future<void> flush() async {
      if (run.isEmpty) return;
      final atomsOfRun = run;
      run = <_Atom>[];
      final strokes = [for (final a in atomsOfRun) ...a.marks.map((m) => m.stroke)];
      final read = mathReadings(await readLine(strokes));
      if (read.isEmpty) return;
      // The line the run stands on: where most of its full-sized symbols begin and end.
      final tall = [
        for (final a in atomsOfRun)
          if (a.box.height > typical * 0.55) a.box,
      ];
      double middle(Iterable<double> values) {
        final sorted = values.toList()..sort();
        return sorted[sorted.length ~/ 2];
      }

      final lined = tall.length >= 2;
      final top = lined ? middle(tall.map((b) => b.top)) : 0.0;
      final bottom = lined ? middle(tall.map((b) => b.bottom)) : 0.0;
      final symbols = MathRun(
        [
          for (final a in atomsOfRun) [for (final m in a.marks) m.stroke],
        ],
        [for (final a in atomsOfRun) lined ? (a.box.bottom - bottom) / typical : 0.0],
        [for (final a in atomsOfRun) lined ? (top - a.box.top) / typical : 0.0],
        const [],
      );
      runs.add(MathRun(symbols.symbols, symbols.low, symbols.high, _personal(read, symbols)));
      out.add(['\uE000${runs.length - 1}\uE001']);
    }

    // The symbol the next one is measured against: the last one standing on the line that is
    // tall enough to have a top and a bottom (a minus sign has neither).
    Rect? base;
    var k = 0;
    while (k < atoms.length) {
      final atom = atoms[k];
      final level = base == null || depth >= _maxDepth ? 0 : _levelOf(atom, base);
      if (level != 0) {
        // Everything raised (or lowered) against the same base goes together.
        final group = <_Atom>[];
        while (k < atoms.length && _levelOf(atoms[k], base!) == level) {
          group.add(atoms[k++]);
        }
        await flush();
        final inner = [
          for (final p in await _line(group, depth + 1)) p.first,
        ].join();
        if (inner.trim().isEmpty) continue;
        // (An index of one digit or letter loses its brackets once the runs are known.)
        out.add([level > 0 ? '^(${inner.trim()})' : '_(${inner.trim()})']);
        continue;
      }
      if (atom.plain) {
        run.add(atom);
      } else {
        await flush();
        out.add(atom.text!);
      }
      if (atom.box.height > typical * 0.55) base = atom.box;
      k++;
    }
    await flush();
    return out;
  }

  /// [_level] of an atom. A minus or an equals sign is never an index: written a little low it
  /// is still on the line.
  int _levelOf(_Atom atom, Rect base) {
    final level = _level(atom.box, base);
    if (level < 0 && atom.plain && atom.marks.every((m) => m.flat(typical))) return 0;
    return level;
  }

  /// 1 when [box] is raised against [base] like a power, -1 when lowered like an index, else 0.
  int _level(Rect box, Rect base) {
    // A dot or a comma is where it is because of what it is, not because it was raised.
    if (box.longestSide < typical * 0.3) return 0;
    final h = math.max(base.height, typical * 0.7);
    // Raised: it ends above the middle of the base and is centred near or above its top.
    if (box.bottom < base.center.dy + h * 0.05 && box.center.dy < base.top + h * 0.2) return 1;
    // Lowered: clearly smaller than its base, starting below its middle and reaching below its
    // foot. Handwriting that merely sinks along the line is not an index.
    if (box.height < base.height * 0.72 &&
        box.top > base.center.dy + h * 0.1 &&
        box.center.dy > base.bottom - h * 0.1) {
      return -1;
    }
    return 0;
  }
}

/// A root sign: the strokes it is made of, and the area under its roof.
class _Root {
  const _Root(this.sign, this.under);
  final List<_Mark> sign;
  final Rect under;
}
