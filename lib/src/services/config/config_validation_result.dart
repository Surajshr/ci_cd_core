/// Severity for configuration validation findings.
enum ConfigIssueSeverity {
  info,
  warning,
  error,
}

/// A single configuration validation finding.
class ConfigIssue {
  const ConfigIssue({
    required this.severity,
    required this.message,
    required this.path,
    this.recommendation,
  });

  final ConfigIssueSeverity severity;
  final String message;
  final String path;
  final String? recommendation;

  bool get isError => severity == ConfigIssueSeverity.error;
  bool get isWarning => severity == ConfigIssueSeverity.warning;
}

/// Aggregated configuration validation outcome.
class ConfigValidationResult {
  const ConfigValidationResult(this.issues);

  final List<ConfigIssue> issues;

  bool get isValid => !issues.any((issue) => issue.isError);

  List<ConfigIssue> get errors =>
      issues.where((issue) => issue.isError).toList(growable: false);

  List<ConfigIssue> get warnings =>
      issues.where((issue) => issue.isWarning).toList(growable: false);
}
