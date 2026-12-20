import 'form_answers.dart';
import 'form_issue.dart';
import 'form_spec.dart';
import 'numeric_expression.dart';

/// Validate all references even if the corresponding answer is still empty.
/// The insertion order of [ordered] is the evaluation order.
class ComputedPlan {
  ComputedPlan(FormSpec spec) {
    final fields = {for (final field in spec.fields) field.id: field};
    final active = <String>{};
    void visit(FormFieldSpec field) {
      if (ordered.containsKey(field.id)) return;
      if (!active.add(field.id)) throw const FormatException('cycle');
      if (active.length > 64) throw const FormatException('expression-limit');
      final expr = NumericExpression.parse(field.text('expr') ?? '');
      for (final ref in expr.references) {
        final source = fields[ref.name];
        if (source == null) {
          throw FormatException('unknown-reference', ref.name);
        }
        if (ref.column != null) {
          final columns = source.list('columns') ?? const [];
          final indexes = [
            for (var i = 0; i < columns.length; i++)
              if (columns[i].toLowerCase() == ref.column!.toLowerCase()) i,
          ];
          if (source.type != 'table' || indexes.length != 1) {
            throw FormatException('unknown-column', ref.column);
          }
          _columns[ref] = indexes.single;
        } else if (source.type == 'computed') {
          visit(source);
        } else if (source.type != 'number') {
          throw FormatException('not-numeric', ref.name);
        }
      }
      active.remove(field.id);
      ordered[field.id] = expr;
    }

    for (final field in spec.fields.where((f) => f.type == 'computed')) {
      try {
        if (spec.rules < 2) throw const FormatException('requires-rules-2');
        visit(field);
      } on FormatException catch (error) {
        final bad = fields[active.lastOrNull ?? field.id]!;
        problems.add(
          FormProblem(
            FormIssueCode.ruleMalformed,
            fieldId: bad.id,
            line: bad.open.line,
            facts: {
              'rule': 'expr',
              'reason': error.message,
              'reference': ?error.source,
            },
          ),
        );
        break;
      }
    }
  }

  final problems = <FormProblem>[];
  final ordered = <String, NumericExpression>{};
  final _columns = <NumericReference, int>{};

  /// Never trust a stored derived answer, including in chained expressions.
  Map<String, String> calculate(Map<String, FormAnswer> answers) {
    final results = <String, String>{};
    final values = <String, ExactNumber>{};
    final cache = <NumericReference, ExactNumber>{};
    ExactNumber read(NumericReference ref) {
      final answer = answers[ref.name];
      if (answer == null || answer.shape.isNotEmpty) {
        throw const CalculationError('bad-source');
      }
      final column = _columns[ref];
      if (column == null) {
        if (ordered.containsKey(ref.name)) {
          return values[ref.name] ??
              (throw const CalculationError('dependency'));
        }
        if (answer.isEmpty) throw const CalculationError('empty');
        return ExactNumber.parse(answer.text!);
      }
      final cells = answer.rows
          .map((row) => row[column].trim())
          .where((v) => v.isNotEmpty);
      if (ref.aggregate == 'count') {
        return ExactNumber.parse(cells.length.toString());
      }
      return cells.fold(
        ExactNumber.parse('0'),
        (total, text) => total + ExactNumber.parse(text),
      );
    }

    for (final entry in ordered.entries) {
      try {
        final value = entry.value.evaluate(
          (ref) => cache.putIfAbsent(ref, () => read(ref)),
        );
        results[entry.key] = value.decimal();
        values[entry.key] = value;
      } on CalculationError catch (error) {
        results[entry.key] = '';
        if (error.reason != 'empty' && error.reason != 'dependency') {
          problems.add(
            FormProblem(
              FormIssueCode.computedError,
              fieldId: entry.key,
              facts: {'reason': error.reason},
            ),
          );
        }
      }
    }
    return results;
  }
}

List<FormProblem> checkComputed(
  FormSpec spec,
  Map<String, FormAnswer> answers,
) {
  final plan = ComputedPlan(spec);
  final results = plan.calculate(answers);
  return [
    ...plan.problems,
    for (final entry in results.entries)
      if (answers[entry.key] case final answer?)
        if (answer.text != entry.value)
          FormProblem(
            FormIssueCode.computedMismatch,
            fieldId: entry.key,
            line: answer.firstLine,
          ),
  ];
}
