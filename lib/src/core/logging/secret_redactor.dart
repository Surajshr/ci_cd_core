/// Redacts likely secrets from log and error output.
///
/// Patterns intentionally err on the side of caution. Prefer never putting
/// secrets into messages; this is a last line of defense.
class SecretRedactor {
  SecretRedactor({List<RegExp>? extraPatterns})
      : _patterns = List.unmodifiable([
          ..._defaultPatterns,
          ...?extraPatterns,
        ]);

  static final List<RegExp> _defaultPatterns = [
    // Common bearer / token prefixes.
    RegExp(
      r'(authorization\s*[:=]\s*bearer\s+)\S+',
      caseSensitive: false,
    ),
    RegExp(
      r'((?:api[_-]?token|access[_-]?token|private[_-]?token|password|'
      r'secret|client[_-]?secret|refresh[_-]?token)\s*[:=]\s*)\S+',
      caseSensitive: false,
    ),
    // GitLab personal access tokens (glpat-...).
    RegExp(r'glpat-[A-Za-z0-9_\-]+'),
    // Long base64-ish blobs that often appear as keys/certs.
    RegExp(r'[A-Za-z0-9+/]{48,}={0,2}'),
  ];

  final List<RegExp> _patterns;

  static const String replacement = '***REDACTED***';

  /// Returns [input] with known secret patterns replaced.
  String redact(String input) {
    var result = input;
    for (final pattern in _patterns) {
      result = result.replaceAllMapped(pattern, (match) {
        if (match.groupCount >= 1 && match.group(1) != null) {
          return '${match.group(1)}$replacement';
        }
        return replacement;
      });
    }
    return result;
  }
}
