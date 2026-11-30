/// The host can use its current locale for the Dutch fallback messages.
final class JitsiLocalization {
  JitsiLocalization._();

  static String Function(String message) translate = _fallback;

  static String d(String source) => translate(source);

  static String _fallback(String message) => message;
}
