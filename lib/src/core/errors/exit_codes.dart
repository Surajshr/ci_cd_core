/// Process exit codes used by the CLI.
abstract final class ExitCodes {
  /// Successful execution.
  static const int success = 0;

  /// Generic usage / argument error.
  static const int usage = 64;

  /// Unexpected or unhandled failure.
  static const int general = 1;

  /// Requested feature is not implemented yet.
  static const int notImplemented = 78;

  /// Configuration or validation failure.
  static const int config = 78;

  /// Authentication / authorization failure.
  static const int auth = 77;

  /// Network or remote API failure.
  static const int network = 75;

  /// Local IO / filesystem failure.
  static const int io = 74;
}
