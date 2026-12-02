/// Minimal `{{variable}}` template renderer.
///
/// Templates stay separate from generator business logic. Nested sections and
/// conditionals can be added later without changing call sites.
class TemplateEngine {
  const TemplateEngine();

  static final RegExp _tokenPattern = RegExp(r'\{\{\s*([a-zA-Z0-9_.-]+)\s*\}\}');

  /// Renders [template] by replacing `{{key}}` with [variables].
  ///
  /// Unknown keys become empty strings. Null values are treated as empty.
  String render(String template, Map<String, Object?> variables) {
    return template.replaceAllMapped(_tokenPattern, (match) {
      final key = match.group(1)!;
      final value = variables[key];
      if (value == null) {
        return '';
      }
      return value.toString();
    });
  }

  /// Returns placeholder keys referenced by [template].
  Set<String> placeholders(String template) {
    return _tokenPattern
        .allMatches(template)
        .map((match) => match.group(1)!)
        .toSet();
  }
}
