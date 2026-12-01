// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/derivation_check.dart';

List<StepVerdict> verdicts(List<String> lines) => [for (final c in checkDerivation(lines)) c.verdict];

void main() {
  test('an equation solved step by step', () {
    expect(verdicts(['2x + 3 = 11', '2x = 8', 'x = 4']), [
      StepVerdict.start,
      StepVerdict.follows,
      StepVerdict.follows,
    ]);
    // A slip in the arithmetic is found on the line where it happens, and only there.
    final slip = checkDerivation(['2x + 3 = 11', '2x = 9', 'x = 4.5']);
    expect(slip.map((c) => c.verdict), [StepVerdict.start, StepVerdict.loses, StepVerdict.follows]);
    expect(slip[1].detail, 'x = 4');
  });

  test('a step that loses or adds a solution says which', () {
    // Dividing by x.
    final lost = checkDerivation(['x^2 = 3x', 'x = 3']);
    expect(lost[1].verdict, StepVerdict.loses);
    expect(lost[1].detail, 'x = 0');
    // Squaring both sides.
    final gained = checkDerivation(['sqrt(x + 2) = x', 'x + 2 = x^2']);
    expect(gained[1].verdict, StepVerdict.gains);
    expect(gained[1].detail, 'x = −1');
    // Quadratics, a double solution, and the same equation scaled.
    expect(verdicts(['x^2 - 5x + 6 = 0', '(x - 2)(x - 3) = 0']).last, StepVerdict.follows);
    expect(verdicts(['x^2 - 2x + 1 = 0', '(x - 1)^2 = 0', 'x = 1']), [
      StepVerdict.start,
      StepVerdict.follows,
      StepVerdict.follows,
    ]);
    expect(verdicts(['x/2 + 1 = 3', 'x + 2 = 6']).last, StepVerdict.follows);
  });

  test('equations in several letters', () {
    expect(verdicts(['y - 1 = 2x', 'y = 2x + 1']).last, StepVerdict.follows);
    expect(verdicts(['y - 1 = 2x', 'y = 2x - 1']).last, isNot(StepVerdict.follows));
    expect(verdicts(['a x + b = 0', 'a x = -b']).last, StepVerdict.follows);
  });

  test('an expression rewritten line by line', () {
    expect(verdicts(['(x + 1)^2', '= x^2 + 2x + 1']), [StepVerdict.start, StepVerdict.follows]);
    final wrong = checkDerivation(['(x + 1)^2', '= x^2 + 1']);
    expect(wrong[1].verdict, StepVerdict.differs);
    expect(wrong[1].detail, 'x = 2: 9 ≠ 5');
    // A name in front, a chain on one line, and lines that go on from an equation's right side.
    expect(verdicts(['f(x) = (x^2 - 1)/(x - 1)', '= x + 1']).last, StepVerdict.follows);
    expect(verdicts(['2(x + 3) = 2x + 6 = 6 + 2x']).single, StepVerdict.start);
    expect(verdicts(['2(x + 3) = 2x + 5 = 6 + 2x']).single, StepVerdict.differs);
    expect(verdicts(['sin(x)^2 + cos(x)^2', '= 1']).last, StepVerdict.follows);
    expect(verdicts(['3 * 4 + 2', '= 14']).last, StepVerdict.follows);
    expect(verdicts(['3 * 4 + 2', '= 15']).last, StepVerdict.differs);
  });

  test('what cannot be read or decided is said so, and the check goes on after it', () {
    expect(verdicts(['2x = 8', '((', 'x = 4']), [StepVerdict.start, StepVerdict.unread, StepVerdict.follows]);
    expect(verdicts(['x < 3', '2x < 6']), [StepVerdict.unknown, StepVerdict.unknown]);
    expect(verdicts(['']), [StepVerdict.unread]);
    // No solutions anywhere to compare: undecided, not passed.
    expect(verdicts(['x^2 + 1 = 0', 'x^2 + 4 = 0']).last, StepVerdict.unknown);
    // Nothing typed stalls or throws.
    checkDerivation(['sum(a,1,2000,sum(b,1,2000,x)) = 0', 'x = 0', 'x' * 500, '=', '= =', 'f(x) =']);
  });
}
