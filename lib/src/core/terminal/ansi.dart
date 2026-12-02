/// Minimal ANSI helpers. Disabled when [enabled] is false.
abstract final class Ansi {
  static const String reset = '\x1B[0m';
  static const String bold = '\x1B[1m';
  static const String dim = '\x1B[2m';
  static const String red = '\x1B[31m';
  static const String green = '\x1B[32m';
  static const String yellow = '\x1B[33m';
  static const String cyan = '\x1B[36m';
  static const String gray = '\x1B[90m';

  /// Wraps [text] with [code] when [enabled] is true.
  static String wrap(String text, String code, {required bool enabled}) {
    if (!enabled || text.isEmpty) {
      return text;
    }
    return '$code$text$reset';
  }
}
