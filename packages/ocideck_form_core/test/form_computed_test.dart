import 'package:ocideck_form_core/ocideck_form_core.dart';
import 'package:test/test.dart';

String field(String id, String rules, [String text = '']) =>
    '<!-- field id=$id type=$rules -->\n$id\n<!-- answer -->\n$text\n<!-- /field id=$id -->\n';
String computed(String expr, [String text = '']) =>
    field('total', 'computed expr="$expr"', text);
const header = '<!-- form id=invoice rules=2 -->\n';
FormFill fill(String text) => (FormFill.open(text) as FormFillReady).fill;

void main() {
  for (final (expression, expected) in [
    ('0.1 + 0.2', '0.3'),
    ('2 + 3 * 4', '14'),
    ('(2+3)*4', '20'),
    ('round(-1.005, 2)', '-1.01'),
    ('round(2 / 3, 5)', '0.66667'),
    ('(2 / 3) * 3', '2'),
    ('102 / 4', '25.5'),
    ('-0.00', '0'),
    ('9.9 - 0.9', '9'),
    ('999999999999999*999999999999999', '999999999999998000000000000001'),
  ]) {
    test('vector $expression', () {
      final result = fill(header + computed(expression));
      expect(result.answerOf('total').text, expected);
      expect(result.allProblems, isEmpty);
    });
  }
  test('forward references, tables, chained recalculation and mismatch', () {
    final text =
        header +
        computed('round(subtotal * (1 + tax), 2)', '99') +
        field('subtotal', 'computed expr="sum(lines.amount)"', '999') +
        field('items', 'computed expr="count(lines.Label)"') +
        field(
          'lines',
          'table columns="Label|Amount"',
          '| Label | Amount |\n| --- | --- |\n| A | 1,2 |\n| B | 8.8 |',
        ) +
        field('tax', 'number', '0,21');
    final opened = fill(text);
    expect(opened.answerOf('total').text, '12.1');
    expect(opened.answerOf('items').text, '2');
    expect(
      opened.setAnswer('total', const FormAnswerValue(text: '0')),
      isA<FormFillRefused>(),
    );
    final changed =
        (opened.setAnswer('tax', const FormAnswerValue(text: '0.3'))
                as FormFillChanged)
            .fill;
    expect(changed.text, contains('<!-- answer -->\n13\n'));
    expect(
      validateForm(opened.spec, extractAnswers(opened.spec, text))
          .where((p) => p.code == FormIssueCode.computedMismatch)
          .map((p) => p.fieldId),
      unorderedEquals(['total', 'subtotal', 'items']),
    );
    expect(
      validateForm(changed.spec, extractAnswers(changed.spec, changed.text)),
      isEmpty,
    );
    expect(templateTextIssues(text, changed.text), isEmpty);
    expect(
      fill(text.replaceAll('\n', '\r\n')).text,
      opened.text.replaceAll('\n', '\r\n'),
    );
  });
  for (final bad in [
    'missing',
    'total',
    'a.foo',
    'sum(a)',
    'count(a.b)',
    'eval(1)',
    'round(1,16)',
    '5e2',
    '1 2',
    '0 /',
    '1,2',
    '1+2;3',
    '${'(' * 70}0${')' * 70}',
  ]) {
    test('refuse $bad', () {
      final result =
          parseForm(header + field('a', 'number') + computed(bad))
              as BrokenForm;
      expect(result.problems.first.code, FormIssueCode.ruleMalformed);
    });
  }
  test('author errors block circular dependencies and old rule versions', () {
    final cycle =
        parseForm(header + computed('a') + field('a', 'computed expr="total"'))
            as BrokenForm;
    expect(cycle.problems.first.facts['reason'], 'cycle');
    expect(
      parseForm(header.replaceFirst('2', '1') + computed('1')),
      isA<BrokenForm>(),
    );
    expect(parseForm(header + field('a', 'computed')), isA<BrokenForm>());
  });
  test('blank, zero divisor, recovery and nonterminating decimal', () {
    final opened = fill(header + computed('1 / x') + field('x', 'number'));
    expect(opened.allProblems, isEmpty);
    for (final value in ['0', '3', 'bad', '2']) {
      final next =
          (opened.setAnswer('x', FormAnswerValue(text: value))
                  as FormFillChanged)
              .fill;
      expect(next.answerOf('total').text, value == '2' ? '0.5' : '');
      if (value != '2') {
        expect(
          next.problemsOf('total').single.code,
          FormIssueCode.computedError,
        );
      }
    }
  });
}
