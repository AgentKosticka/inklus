// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/function_parser.dart';
import 'package:inklus/logic/latex_math.dart';

void main() {
  // What the formula model really answered for handwriting taken from a tablet.
  test('what the model reads becomes what the parser reads', () {
    final fraction = latexToMath(
      r'f ( x ) = \frac { 9 x ^ { 2 } - 9 x ^ { 2 } - 5 x } { 3 x + x \sqrt { 9 + \frac { 5 } { x } } }',
    )!;
    expect(fraction.text, 'f(x)=((9x^(2)-9x^(2)-5x)/(3x+xsqrt(9+((5)/(x)))))');
    expect(fraction.clean, isTrue);
    expect(compileFunction(fraction.text)!(1), closeTo(-5 / (3 + 3.7416573867739413), 1e-9));

    expect(latexToMath(r'f ( x ) = \frac { 2 x ^ { 2 } + 3 x + 1 } { 5 x }')!.text, 'f(x)=((2x^(2)+3x+1)/(5x))');
    expect(latexToMath(r'\frac { 3 a + 2 b } { 3 c }')!.text, '((3a+2b)/(3c))');
    expect(latexToMath('y = 2 x')!.text, 'y=2x');
    expect(latexToMath('1 2 3 4 5 6 7 8 9 0')!.text, '1234567890');
  });

  test('limits, also when "lim" was taken for "log"', () {
    final limit = latexToMath(r'\lim _ { x \rightarrow - \infty } \frac { 3 x ^ { 2 } + 3 x + 2 } { x + 1 }')!;
    expect(limit.text, 'lim(((3x^(2)+3x+2)/(x+1)),x->-inf)');
    expect(limit.clean, isTrue);
    expect(parseRelation(limit.text), isNotNull);
    // A log has no arrow under it: this is a limit, and the "=" a line of working ends in is
    // not part of it.
    final misread = latexToMath(
      r'\log _ { x \rightarrow \infty } \left( 3 x - \sqrt { 9 x ^ { 2 } + 5 x } \right) =',
    )!;
    expect(misread.text, 'lim((3x-sqrt(9x^(2)+5x)),x->inf)');
    expect(parseRelation(misread.text), isNotNull);
    // A real logarithm with a base stays one.
    expect(latexToMath(r'\log _ { 2 } ( x )')!.text, 'log_2(x)');
  });

  test('sums, integrals, roots, signs and letters', () {
    expect(latexToMath(r'\sum _ { k = 1 } ^ { n } k ^ { 2 }')!.text, 'sum(k,1,n,k^(2))');
    expect(latexToMath(r'\int _ { 0 } ^ { 3 } x ^ { 2 } d x')!.text, 'int(x^(2),x,0,3)');
    expect(latexToMath(r'\sqrt [ 3 ] { x }')!.text, 'root(3,x)');
    expect(latexToMath(r'2 \cdot x \leq \pi \alpha')!.text, '2*x<=piα');
    expect(latexToMath(r'\sin \left( \theta \right) ^ { 2 }')!.text, 'sin(θ)^(2)');
    // A handwritten x is often given as a chi.
    expect(latexToMath(r'9 \chi ^ { 2 }')!.text, '9x^(2)');
  });

  test('what has no meaning here makes the reading unclean, and nothing throws', () {
    final odd = latexToMath(r'y = \mathcal { Z } _ { \chi }')!;
    expect(odd.clean, isFalse);
    expect(latexToMath(r'\begin{matrix} y = 3 x \\ y = 2 x \end{matrix}')!.clean, isFalse);
    expect(latexToMath(r'f ( x ) = \frac { 2 x } { }')!.clean, isFalse);
    expect(latexToMath(''), isNull);
    for (final text in [r'\', r'\frac', r'\frac {', '{{{', '}}}', r'\sqrt [', r'^', r'_ {', r'\lim _', r'\int _ { 0 }']) {
      latexToMath(text);
    }
  });
}
