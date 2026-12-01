// SPDX-License-Identifier: GPL-3.0-or-later
import 'math_expr.dart';

export 'math_expr.dart' show Relation, RelationKind, parseRelation;

/// A function of one real variable. Gives NaN where it is not defined.
typedef RealFunction = double Function(double x);

final _cache = <String, RealFunction?>{};

/// Reads what a person would write for a function of x: `2x^2 - 3`, `sin(x)/x`, `|x - 1|`,
/// `y = 0,5x`, `f(x) = e^-x`, `√x`. Null when the text is not understood, or is something other
/// than one plain function (it has parameters, is an inequality, is `x = …`): nothing is guessed.
///
/// A graph reads its statements with [parseRelation], which knows all of that; this is for the
/// places that want a single curve and nothing else.
RealFunction? compileFunction(String source) {
  if (_cache.containsKey(source)) return _cache[source];
  RealFunction? result;
  final relation = parseRelation(source);
  if (relation != null &&
      relation.kind == RelationKind.explicit &&
      !relation.isInequality &&
      relation.inputs.length == 1 &&
      relation.parameters().isEmpty) {
    try {
      final program = Program(const {});
      final variable = relation.inputs.single;
      final f = relation.usesComplex
          ? program.compileComplex(relation.expr, variable: variable)
          : program.compile(relation.expr, variable: variable);
      final slot = program.slot(variable);
      result = (x) {
        program.refuel(200000);
        program.env[slot] = x;
        return f(program.env);
      };
    } on FormatException {
      result = null;
    }
  }
  if (_cache.length >= 256) _cache.remove(_cache.keys.first);
  return _cache[source] = result;
}
