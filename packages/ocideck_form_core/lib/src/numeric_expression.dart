/// Closed numeric language. Callers supply scalar and column values, so
/// parsing and arithmetic are independent of any form or Markdown format.
library;

typedef NumericReference = ({String name, String? column, String? aggregate});
typedef _Lookup = ExactNumber Function(NumericReference);
typedef _Term = ExactNumber Function(_Lookup);

class CalculationError implements Exception {
  const CalculationError(this.reason);
  final String reason;
}

/// Reduced rationals keep division exact through a surrounding round or
/// multiplication. Cap both operands to bound growth across dependencies.
class ExactNumber {
  ExactNumber._(this._n, this._d);
  final BigInt _n;
  final BigInt _d;

  factory ExactNumber._reduce(BigInt n, BigInt d) {
    if (d == BigInt.zero) throw const CalculationError('division-by-zero');
    final factor = n.gcd(d) * BigInt.from(d.sign);
    n ~/= factor;
    d ~/= factor;
    if (n.bitLength > 512 || d.bitLength > 512) {
      throw const CalculationError('overflow');
    }
    return ExactNumber._(n, d);
  }

  static final _decimal = RegExp(r'^-?[0-9]+(?:[.,][0-9]+)?$');
  factory ExactNumber.parse(String text) {
    if (text.length > 17 || !_decimal.hasMatch(text)) {
      throw const CalculationError('invalid-number');
    }
    final parts = text.split(RegExp('[.,]'));
    final digits = parts.join();
    if (digits.replaceFirst('-', '').length > 15) {
      throw const CalculationError('invalid-number');
    }
    return ExactNumber._(
      BigInt.parse(digits),
      BigInt.from(10).pow(parts.length == 1 ? 0 : parts.last.length),
    );
  }

  ExactNumber operator +(ExactNumber b) =>
      ExactNumber._reduce(_n * b._d + b._n * _d, _d * b._d);
  ExactNumber operator -() => ExactNumber._(-_n, _d);
  ExactNumber operator *(ExactNumber b) =>
      ExactNumber._reduce(_n * b._n, _d * b._d);
  ExactNumber operator /(ExactNumber b) =>
      ExactNumber._reduce(_n * b._d, _d * b._n);

  ExactNumber round(int places) {
    final scale = BigInt.from(10).pow(places);
    final magnitude = (_n.abs() * scale * BigInt.two + _d) ~/ (_d * BigInt.two);
    return ExactNumber._reduce(magnitude * BigInt.from(_n.sign), scale);
  }

  String decimal() {
    var d = _d;
    var scaled = _n.abs();
    var places = 0;
    for (final prime in [BigInt.two, BigInt.from(5)]) {
      while (d % prime == BigInt.zero) {
        d ~/= prime;
        scaled *= BigInt.from(10) ~/ prime;
        places++;
      }
    }
    if (d != BigInt.one) throw const CalculationError('round-required');
    final digits = scaled.toString().padLeft(places + 1, '0');
    final point = digits.length - places;
    final value = places == 0
        ? digits
        : '${digits.substring(0, point)}.${digits.substring(point)}'
              .replaceFirst(RegExp(r'\.?0+$'), '');
    return _n.isNegative ? '-$value' : value;
  }
}

class NumericExpression {
  NumericExpression._(this._term, this.references);
  final _Term _term;
  final List<NumericReference> references;

  factory NumericExpression.parse(String source) {
    if (source.length > 512) throw const FormatException('expression-limit');
    final parser = _Parser(source);
    final result = parser.expression();
    if (!parser.done) throw const FormatException('bad-expression');
    return NumericExpression._(result, List.unmodifiable(parser.references));
  }

  ExactNumber evaluate(ExactNumber Function(NumericReference) lookup) =>
      _term(lookup);
}

class _Parser {
  _Parser(this.source);
  final String source;
  final references = <NumericReference>[];
  static final _identifier = RegExp('[a-z][a-z0-9]*(?:-[a-z0-9]+)*');
  static final _column = RegExp('[a-zA-Z][a-zA-Z0-9-]*');
  static final _constant = RegExp(r'[0-9]+(?:\.[0-9]+)?');
  int pos = 0;
  int depth = 0;
  int terms = 0;

  void spaces() {
    while (source.startsWith(' ', pos) || source.startsWith('\t', pos)) {
      pos++;
    }
  }

  bool get done {
    spaces();
    return pos == source.length;
  }

  bool take(String token) {
    spaces();
    if (!source.startsWith(token, pos)) return false;
    pos += token.length;
    return true;
  }

  void require(String token) {
    if (!take(token)) throw const FormatException('bad-expression');
  }

  String read(RegExp pattern) {
    spaces();
    final match = pattern.matchAsPrefix(source, pos);
    if (match == null) throw const FormatException('bad-expression');
    pos = match.end;
    return match[0]!;
  }

  _Term expression() {
    var left = product();
    while (true) {
      final minus = take('-');
      if (!minus && !take('+')) return left;
      final a = left;
      final b = product();
      left = (get) => a(get) + (minus ? -b(get) : b(get));
    }
  }

  _Term product() {
    var left = atom();
    while (true) {
      final divide = take('/');
      if (!divide && !take('*')) return left;
      final a = left;
      final b = atom();
      left = (get) => divide ? a(get) / b(get) : a(get) * b(get);
    }
  }

  _Term atom() {
    if (++depth > 32 || ++terms > 128) {
      throw const FormatException('expression-limit');
    }
    try {
      if (take('-')) {
        final child = atom();
        return (get) => -child(get);
      }
      if (take('(')) {
        final child = expression();
        require(')');
        return child;
      }
      if (_constant.matchAsPrefix(source, pos) != null) {
        try {
          final literal = ExactNumber.parse(read(_constant));
          return (_) => literal;
        } on CalculationError {
          throw const FormatException('bad-expression');
        }
      }
      final name = read(_identifier);
      if (!take('(')) return reference(name, null, null);
      if (name == 'round') {
        final value = expression();
        require(',');
        final places = int.tryParse(read(RegExp('[0-9]+')));
        if (places == null || places > 15) {
          throw const FormatException('bad-expression');
        }
        require(')');
        return (get) => value(get).round(places);
      }
      if (name != 'sum' && name != 'count') {
        throw const FormatException('bad-expression');
      }
      final id = read(_identifier);
      require('.');
      final column = read(_column);
      require(')');
      return reference(id, column, name);
    } finally {
      depth--;
    }
  }

  _Term reference(String name, String? column, String? aggregate) {
    final ref = (name: name, column: column, aggregate: aggregate);
    references.add(ref);
    return (lookup) => lookup(ref);
  }
}
