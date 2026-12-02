/// Outcome of a single validation check.
enum ValidationStatus {
  passed,
  warning,
  failed,
  skipped,
}

/// Severity used for reporting and exit-code decisions.
enum ValidationSeverity {
  info,
  warning,
  error,
}

/// One validator check result.
class ValidationCheck {
  const ValidationCheck({
    required this.validatorName,
    required this.status,
    required this.severity,
    required this.description,
    this.recommendation,
  });

  final String validatorName;
  final ValidationStatus status;
  final ValidationSeverity severity;
  final String description;
  final String? recommendation;

  bool get isFailed => status == ValidationStatus.failed;
  bool get isWarning => status == ValidationStatus.warning;

  factory ValidationCheck.passed({
    required String validatorName,
    required String description,
  }) {
    return ValidationCheck(
      validatorName: validatorName,
      status: ValidationStatus.passed,
      severity: ValidationSeverity.info,
      description: description,
    );
  }

  factory ValidationCheck.warning({
    required String validatorName,
    required String description,
    String? recommendation,
  }) {
    return ValidationCheck(
      validatorName: validatorName,
      status: ValidationStatus.warning,
      severity: ValidationSeverity.warning,
      description: description,
      recommendation: recommendation,
    );
  }

  factory ValidationCheck.failed({
    required String validatorName,
    required String description,
    String? recommendation,
  }) {
    return ValidationCheck(
      validatorName: validatorName,
      status: ValidationStatus.failed,
      severity: ValidationSeverity.error,
      description: description,
      recommendation: recommendation,
    );
  }

  factory ValidationCheck.skipped({
    required String validatorName,
    required String description,
  }) {
    return ValidationCheck(
      validatorName: validatorName,
      status: ValidationStatus.skipped,
      severity: ValidationSeverity.info,
      description: description,
    );
  }
}

/// Aggregated validation report.
class ValidationReport {
  const ValidationReport(this.checks);

  final List<ValidationCheck> checks;

  bool get hasFailures => checks.any((check) => check.isFailed);

  bool get hasWarnings => checks.any((check) => check.isWarning);

  List<ValidationCheck> get failures =>
      checks.where((check) => check.isFailed).toList(growable: false);

  List<ValidationCheck> get warnings =>
      checks.where((check) => check.isWarning).toList(growable: false);
}
