import 'exit_codes.dart';

/// Base exception for expected, user-facing CLI failures.
///
/// Unexpected bugs should remain as regular [Error]/[Exception] instances and
/// are converted to a generic failure at the process boundary.
class AppException implements Exception {
  const AppException(
    this.message, {
    this.exitCode = ExitCodes.general,
    this.cause,
    this.details,
  });

  /// Short, user-safe message (must not contain secrets).
  final String message;

  /// Process exit code associated with this failure.
  final int exitCode;

  /// Optional underlying cause (never printed unless debug mode is on).
  final Object? cause;

  /// Optional extra context that is safe to display.
  final String? details;

  @override
  String toString() {
    if (details == null || details!.isEmpty) {
      return message;
    }
    return '$message\n$details';
  }
}

/// Invalid CLI usage or option combination.
///
/// Named distinctly from `package:args` [UsageException].
class CliUsageException extends AppException {
  const CliUsageException(super.message, {super.details, super.cause})
      : super(exitCode: ExitCodes.usage);
}

/// Feature registered in the CLI but not implemented in this phase.
class NotImplementedException extends AppException {
  NotImplementedException(
    this.feature, {
    this.plannedPhase,
  }) : super(
          _buildMessage(feature, plannedPhase),
          exitCode: ExitCodes.notImplemented,
        );

  final String feature;
  final String? plannedPhase;

  static String _buildMessage(String feature, String? plannedPhase) {
    final buffer = StringBuffer('"$feature" is not implemented yet.');
    if (plannedPhase != null && plannedPhase.isNotEmpty) {
      buffer.write(' Planned for $plannedPhase.');
    }
    return buffer.toString();
  }
}

/// Local configuration or schema error.
class ConfigException extends AppException {
  const ConfigException(super.message, {super.details, super.cause})
      : super(exitCode: ExitCodes.config);
}

/// Authentication or authorization failure.
class AuthException extends AppException {
  const AuthException(super.message, {super.details, super.cause})
      : super(exitCode: ExitCodes.auth);
}

/// Remote API / network failure.
class NetworkException extends AppException {
  const NetworkException(super.message, {super.details, super.cause})
      : super(exitCode: ExitCodes.network);
}

/// Filesystem or process IO failure.
class IoException extends AppException {
  const IoException(super.message, {super.details, super.cause})
      : super(exitCode: ExitCodes.io);
}
