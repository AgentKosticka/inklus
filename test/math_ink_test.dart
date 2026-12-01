// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inklus/logic/function_parser.dart';
import 'package:inklus/logic/ink_memory.dart';
import 'package:inklus/logic/math_ink.dart';
import 'package:inklus/models/stroke.dart';
import 'package:inklus/ui/editor/function_graph_dialogs.dart';

/// Strokes that stand for written symbols. What each one "says" is kept by its id, and the line
/// reader used here answers with the symbols of the strokes it is given, left to right: the
/// layout is what is under test, not the handwriting model.
final _said = <String, String>{};
var _next = 0;

Stroke _stroke(String says, List<Offset> points) {
  final id = 's${_next++}';
  _said[id] = says;
  return Stroke(
    id: id,
    points: [for (final p in points) StrokePoint(p.dx, p.dy, 0.5)],
    tool: ToolType.pen,
    colorValue: 0xFF000000,
    size: 2,
  );
}

/// A symbol filling the box: a zigzag, so it is neither flat nor a dot.
Stroke sym(String says, double left, double top, {double w = 12, double h = 20}) => _stroke(says, [
  Offset(left, top + h),
  Offset(left + w / 2, top),
  Offset(left + w, top + h),
  Offset(left, top + h / 2),
  Offset(left + w, top),
]);

/// A flat stroke: a minus, a fraction bar, half of an equals sign.
Stroke bar(double left, double right, double y, {String says = '-'}) =>
    _stroke(says, [Offset(left, y), Offset((left + right) / 2, y + 0.5), Offset(right, y)]);

/// A root sign from [left] to [right] with its roof at [top].
Stroke root(double left, double right, double top, double bottom) => _stroke('', [
  Offset(left, top + (bottom - top) * 0.6),
  Offset(left + 4, bottom),
  Offset(left + 9, top),
  Offset((left + right) / 2, top),
  Offset(right, top),
]);

Future<List<String>> _line(List<Stroke> strokes) async {
  final ordered = [...strokes]..sort((a, b) => a.points.first.x.compareTo(b.points.first.x));
  // Two flat strokes over each other are read as what they are.
  final text = StringBuffer();
  for (var k = 0; k < ordered.length; k++) {
    final says = _said[ordered[k].id]!;
    if (says == '=' && k + 1 < ordered.length && _said[ordered[k + 1].id] == '=') continue;
    text.write(says);
  }
  return [text.toString()];
}

Future<String> read(List<Stroke> strokes) async => (await readMathInk(strokes, _line)).first;

void main() {
  test('a plain line is read as one', () async {
    expect(await read([sym('2', 0, 0), sym('x', 16, 0), bar(34, 46, 10, says: '+'), sym('1', 52, 0)]), '2x+1');
    // An equals sign is two strokes and one symbol, not a fraction.
    expect(
      await read([sym('y', 0, 0), bar(18, 32, 7, says: '='), bar(18, 32, 13, says: '='), sym('x', 38, 0)]),
      'y=x',
    );
    // A decimal point stays on the line.
    expect(
      await read([sym('0', 0, 0), _stroke('.', const [Offset(15, 19), Offset(16, 20)]), sym('5', 20, 0)]),
      '0.5',
    );
    expect(await readMathInk(const [], _line), isEmpty);
  });

  test('a fraction is what stands over its bar divided by what stands under it', () async {
    final half = [sym('1', 4, 0), bar(0, 20, 26), sym('2', 4, 32)];
    expect(await read(half), '((1)/(2))');
    expect(compileFunction('${await read(half)}x')!(4), 2);
    // With something before and after it, and more than one symbol on each side of the bar.
    final text = await read([
      sym('y', 0, 16),
      bar(18, 30, 23, says: '='),
      bar(18, 30, 29, says: '='),
      sym('x', 40, 0),
      bar(54, 64, 10, says: '+'),
      sym('1', 68, 0),
      bar(36, 84, 26),
      sym('x', 44, 32),
      bar(58, 68, 42),
      sym('2', 72, 32),
      sym('x', 92, 16),
    ]);
    expect(text, 'y=((x+1)/(x-2))x');
    expect(parseRelation(text), isNotNull);
  });

  test('a fraction inside a fraction', () async {
    final text = await read([
      sym('1', 30, 0),
      bar(0, 70, 26),
      // 1 over (x over 2)
      sym('x', 30, 32),
      bar(24, 48, 58),
      sym('2', 30, 64),
    ]);
    expect(text, '((1)/(((x)/(2))))');
    expect(compileFunction(text)!(4), 0.5);
  });

  test('what is raised is a power, what is lowered an index', () async {
    expect(await read([sym('x', 0, 10), sym('2', 14, 0, w: 7, h: 11)]), 'x^(2)');
    // Everything raised goes into the power together, and the line goes on after it.
    final text = await read([
      sym('2', 0, 10),
      bar(14, 20, 5),
      sym('x', 22, 0, w: 7, h: 11),
      bar(36, 48, 20, says: '+'),
      sym('1', 54, 10),
    ]);
    expect(text, '2^(-x)+1');
    expect(compileFunction(text)!(1), 1.5);
    expect(await read([sym('a', 0, 0), sym('1', 14, 16, w: 6, h: 10)]), 'a_1');
    // A power on a power.
    expect(
      await read([sym('x', 0, 20), sym('2', 14, 10, w: 7, h: 11), sym('3', 23, 3, w: 5, h: 7)]),
      'x^(2^(3))',
    );
    // Taller and shorter letters side by side are not powers of each other.
    expect(await read([sym('b', 0, 0, h: 26), sym('x', 16, 8, h: 18), sym('d', 32, 0, h: 26)]), 'bxd');
  });

  test('a root takes what stands under its roof', () async {
    final text = await read([
      sym('2', 0, 4),
      root(16, 70, 0, 26),
      sym('x', 30, 4),
      bar(44, 52, 14, says: '+'),
      sym('1', 56, 4),
      bar(76, 86, 14),
      sym('3', 92, 4),
    ]);
    expect(text, '2sqrt(x+1)-3');
    expect(compileFunction(text)!(3), 1);
  });

  test('a real, hastily written formula is read as it was meant', () async {
    // Thirty-nine strokes as they were written on a tablet: a sloping fraction bar, powers as
    // large as their bases, a line that sinks to the right, a root sign that starts with a
    // long flat lead-in and ends with a stroke down, and a fraction under it.
    final raw = jsonDecode(File('test/fixtures/handwritten_fraction.json').readAsStringSync()) as List;
    final strokes = [for (final s in raw) Stroke.fromJson(s as Map<String, dynamic>)];
    // What the handwriting recogniser really answered for each run of these strokes.
    const heard = {
      '0,1,2': ['ax', 'Ax', '9x', 'ay', 'a x', 'at', 'ex', 'qx'],
      '3': ['z', 'Z', '2', 'r', 'zr', 'zz'],
      '4,5,6,7': ['-9x', '- 9x', '-9X', '_9x', '9x', '-91'],
      '8': ['2', 'z', 'Z', 'a', 'r', 's'],
      '9,10,11,12,13': ['-5x', '~5x', '15x', '-50', '25x'],
      '24,25': ['5', 'S', 's', '55', '5-'],
      '27,28': ['x', 'X', 't', 'xx', 'xi'],
      '21,22,23': ['9+', '9 +', '9t', '9 t', 'q+'],
      '14,15,16,17,18,19,20': ['3x + x', '3 x + x', '3x+x', '3x +x'],
      '31,32,33,34,35,36,37,38': ['f(x)=', 'F(x)=', 'f(x) =', '+(x)=', '5(x)='],
    };
    final asked = <String>[];
    final readings = await readMathInk(strokes, (run) async {
      final ids = [for (final s in run) int.parse(s.id.substring(1))]..sort();
      asked.add(ids.join(','));
      return heard[ids.join(',')] ?? const [];
    });
    expect(asked.toSet(), heard.keys.toSet(), reason: 'taken apart where the layout says');
    expect(readings.first, 'f(x)=((9x^(2)-9x^(2)-5x)/(3x+xsqrt(9+((5)/(x)))))');
    final f = compileFunction(readings.first)!;
    // (9 - 9 - 5) / (3 + 1 * sqrt(9 + 5)) at x = 1.
    expect(f(1), closeTo(-5 / (3 + 3.7416573867739413), 1e-9));
    final reading = FunctionReading.from(readings);
    expect(reading.text, readings.first);
    expect(reading.others.where((o) => !o.startsWith('f(x)=')), isEmpty,
        reason: 'a misread name in front is not another function');
    expect(reading.others.any((o) => o.contains('a')), isFalse, reason: 'nor is a stray letter');
  });

  test('what a recogniser of words hears is turned back into mathematics', () {
    expect(mathReadings(['ax', 'Ax', '9x']).first, '9x');
    expect(mathReadings(['z', 'Z', '2']).first, '2');
    expect(mathReadings(['~5x']).first, '-5x');
    expect(mathReadings(['3X + x']).first, '3x+x');
    expect(mathReadings(['gt', '9+']).first, '9+');
    // Words of mathematics keep their letters, and so does the name in front of a bracket.
    expect(mathReadings(['sin(x)']).first, 'sin(x)');
    expect(mathReadings(['log x']).first, 'logx');
    expect(mathReadings(['g(x)=']).first, 'g(x)=');
    // A letter is not turned into the digit it resembles: that is only a last offer.
    expect(mathReadings(['zx']), ['zx', '2x']);
    expect(mathReadings(['a', 'A', 'o']).first, 'a');
    expect(mathReadings(['l', '1']).first, '1');
    expect(mathReadings(['s', 'S', 'c', '5']).first, 's');
    expect(mathReadings(const []), isEmpty);
  });

  group('learning a hand', () {
    List<Stroke> written() {
      final raw = jsonDecode(File('test/fixtures/handwritten_fraction.json').readAsStringSync()) as List;
      return [for (final s in raw) Stroke.fromJson(s as Map<String, dynamic>)];
    }

    test('a corrected symbol is read right the next time it is written like that', () async {
      final all = written();
      // "9x" from the top of the fraction, and the same two symbols again from further along:
      // written by the same hand, but not the same strokes.
      final first = [all[0], all[1], all[2]], again = [all[5], all[6], all[7]];
      Future<List<String>> misread(List<Stroke> run) async => ['4x', 'ax'];
      final memory = InkMemory();
      final reading = await readMath(first, misread, memory: memory);
      expect(reading.readings.first, '4x', reason: 'nothing is known about this hand yet');
      // The user corrects it and plots.
      expect(reading.teach(memory, '9x'), 2);
      expect((await readMath(again, misread, memory: memory)).readings.first, '9x');
      // Had they said it is a y, it would be a y from then on.
      final other = InkMemory();
      reading.teach(other, 'y x');
      expect((await readMath(again, misread, memory: other)).readings.first, 'yx');
      // A later correction outweighs an earlier one only for shapes nearer to it: the old
      // sample is still there.
      expect(other.samples.map((s) => s.label), ['y', 'x']);
    });

    test('a whole confirmed formula teaches every symbol it could be matched to', () async {
      const heard = {
        '0,1,2': ['ax', '9x'], '3': ['z', '2'], '4,5,6,7': ['-9x'], '8': ['2'], '9,10,11,12,13': ['-5x'],
        '24,25': ['5'], '27,28': ['x'], '21,22,23': ['9+'], '14,15,16,17,18,19,20': ['3x+x'],
        '31,32,33,34,35,36,37,38': ['f(x)='],
      };
      Future<List<String>> line(List<Stroke> run) async {
        final ids = [for (final s in run) int.parse(s.id.substring(1))]..sort();
        return heard[ids.join(',')] ?? const [];
      }

      final memory = InkMemory();
      final reading = await readMath(written(), line, memory: memory);
      final learned = reading.teach(memory, reading.readings.first);
      expect(learned, greaterThan(12));
      expect(memory.samples.map((s) => s.label).toSet(), containsAll(['9', 'x', '2', '5', '3', '+', '-']));
      // A text that no longer has the layout that was read teaches nothing.
      expect(reading.teach(InkMemory(), 'sin(x)'), 0);
      // It survives being stored, and nothing stored can break it.
      final back = InkMemory.fromJson(memory.toJson());
      expect(back.samples.length, memory.samples.length);
      expect(back.match(written().sublist(0, 1))!.label, '9');
      for (final hostile in ['', 'x', '{}', '[1, "a", {"l": "ab", "s": []}, {"l": "a", "s": [1, 2]}]', '[{"l":"a","s":"no"}]']) {
        expect(InkMemory.fromJson(hostile).isEmpty, isTrue, reason: hostile);
      }
    });

    test('samples of one symbol are limited, the newest stay', () {
      final memory = InkMemory();
      final nine = [written()[0]];
      for (var k = 0; k < InkMemory.perLabel + 5; k++) {
        memory.learn('9', nine);
      }
      expect(memory.samples, hasLength(InkMemory.perLabel));
      memory.learn('ab', nine);
      memory.learn(' ', nine);
      expect(memory.samples, hasLength(InkMemory.perLabel));
    });

    test('a 9 or 4 that hangs below the line is a y, and a lone one before = too', () async {
      // Three symbols on a line, the first with a tail far below it.
      final tail = [sym('?', 0, 0, h: 34), sym('x', 16, 0), sym('x', 32, 0)];
      expect((await readMath(tail, (_) async => ['9xx'])).readings.first, 'yxx');
      expect((await readMath(tail, (_) async => ['4xx'])).readings.first, 'yxx');
      // Standing on the line it stays what it was read as.
      final level = [sym('?', 0, 0), sym('x', 16, 0), sym('x', 32, 0)];
      expect((await readMath(level, (_) async => ['9xx'])).readings.first, '9xx');
      final equation = [sym('?', 0, 0), bar(18, 30, 7, says: '='), bar(18, 30, 13, says: '='), sym('3', 36, 0), sym('x', 52, 0)];
      expect((await readMath(equation, (_) async => ['9=3x'])).readings.first, 'y=3x');
    });
  });

  test('lines one under the other are read one by one, a fraction as one line', () async {
    final first = [sym('2', 0, 0), sym('x', 16, 0), bar(34, 46, 7, says: '='), bar(34, 46, 13, says: '='), sym('8', 52, 0)];
    // Its numerator and denominator are far closer to the bar than lines are to each other.
    final second = [sym('x', 0, 66), bar(18, 30, 73, says: '='), bar(18, 30, 79, says: '='), sym('8', 40, 50), bar(36, 56, 76), sym('2', 40, 82)];
    final third = [sym('x', 0, 150), bar(18, 30, 157, says: '='), bar(18, 30, 163, says: '='), sym('4', 36, 150)];
    final lines = mathLines([...third, ...first, ...second]);
    expect(lines.map((l) => l.length), [5, 6, 4]);
    final read = await readMathLines([...first, ...second, ...third], _line);
    expect(read.map((r) => r.readings.first), ['2x=8', 'x=((8)/(2))', 'x=4']);
    expect(mathLines(const []), isEmpty);
  });

  test('a sum and an integral with their limits', () async {
    // A wide tall sign with k=1 under it and n over it, then what is summed.
    final sum = [
      _stroke('Σ', const [Offset(26, 0), Offset(0, 0), Offset(14, 22), Offset(0, 44), Offset(26, 44)]),
      sym('n', 9, -16, w: 8, h: 11),
      sym('k', 0, 48, w: 6, h: 10),
      bar(8, 15, 51, says: '='),
      bar(8, 15, 55, says: '='),
      sym('1', 18, 48, w: 5, h: 10),
      sym('k', 40, 12),
      sym('2', 54, 4, w: 7, h: 11),
    ];
    final summed = (await readMath(sum, _line)).readings.first;
    expect(summed, 'sum(k,1,n,k^(2))');
    expect(parseRelation(summed), isNotNull);
    // A slim tall sign with its limits at its head and foot, and dx at the end.
    final integral = [
      _stroke('∫', const [Offset(12, 0), Offset(8, 4), Offset(7, 22), Offset(6, 40), Offset(2, 44)]),
      sym('3', 16, -8, w: 6, h: 10),
      sym('0', 9, 42, w: 6, h: 10),
      sym('x', 30, 12),
      sym('d', 48, 12),
      sym('x', 62, 12),
    ];
    final integrated = (await readMath(integral, _line)).readings.first;
    expect(integrated, 'int(x,x,0,3)');
    expect(compileFunction('$integrated + 0x')!(1), closeTo(4.5, 1e-6));
    // A bracket is tall too, but has nothing at its head and foot.
    final bracket = [
      _stroke('(', const [Offset(6, 0), Offset(0, 22), Offset(6, 44)]),
      sym('x', 12, 12),
      _stroke(')', const [Offset(30, 0), Offset(36, 22), Offset(30, 44)]),
    ];
    expect((await readMath(bracket, _line)).readings.first, '(x)');
  });

  test('readings worth offering are statements about x', () {
    expect(readableStatement('((x+1)/(x-2))'), isTrue);
    expect(readableStatement('y=a x^(2)'), isTrue);
    expect(readableStatement('y<=2x'), isTrue);
    expect(readableStatement('3'), isFalse);
    expect(readableStatement('abcx'), isFalse);
    expect(readableStatement('x^('), isFalse);
    final reading = FunctionReading.from(['((x+1)/(x-2))', 'x+1']);
    expect(reading.text, '((x+1)/(x-2))');
  });
}
