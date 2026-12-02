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
