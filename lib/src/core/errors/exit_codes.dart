/// Process exit codes used by the CLI.
///
/// Prefer distinct codes so scripts can branch on failure type.
abstract final class ExitCodes {
  /// Successful execution.
  static const int success = 0;

  /// Unexpected or unhandled failure.
  static const int general = 1;

  /// Generic usage / argument error.
  static const int usage = 64;

  /// Configuration or validation failure.
  static const int config = 65;

  /// Requested feature is not implemented yet.
  static const int notImplemented = 70;

  /// Local IO / filesystem failure.
  static const int io = 74;

  /// Network or remote API failure.
  static const int network = 75;

  /// Authentication / authorization failure.
  static const int auth = 77;
}
