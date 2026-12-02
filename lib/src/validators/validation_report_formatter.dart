import 'validation_result.dart';

/// Formats validation/diagnostic reports for terminal output.
class ValidationReportFormatter {
  const ValidationReportFormatter();

  String format(ValidationReport report, {String title = 'Validation Results'}) {
    final buffer = StringBuffer()
      ..writeln(title)
      ..writeln();

    for (final check in report.checks) {
      buffer.writeln('${_symbol(check.status)} ${check.description}');
      if (check.recommendation != null &&
          check.status != ValidationStatus.passed) {
        buffer
          ..writeln()
          ..writeln('  Recommendation:')
          ..writeln('  ${check.recommendation}')
          ..writeln();
      }
    }

    final passed =
        report.checks.where((c) => c.status == ValidationStatus.passed).length;
    final warnings = report.warnings.length;
    final failed = report.failures.length;
    final skipped =
        report.checks.where((c) => c.status == ValidationStatus.skipped).length;

    buffer
      ..writeln()
      ..writeln(
        'Summary: $passed passed, $warnings warning(s), '
        '$failed failed, $skipped skipped',
      );

    if (report.hasFailures) {
      buffer.writeln('Next: fix failures, then re-run validate/doctor.');
    } else if (report.hasWarnings) {
      buffer.writeln(
        'Next: review warnings, then try mobile-deploy deploy --dry-run.',
      );
    } else {
      buffer.writeln('Next: mobile-deploy deploy --dry-run');
    }

    return buffer.toString().trimRight();
  }

  String _symbol(ValidationStatus status) {
    switch (status) {
      case ValidationStatus.passed:
        return '✓';
      case ValidationStatus.warning:
        return '⚠';
      case ValidationStatus.failed:
        return '✗';
      case ValidationStatus.skipped:
        return '•';
    }
  }
}
