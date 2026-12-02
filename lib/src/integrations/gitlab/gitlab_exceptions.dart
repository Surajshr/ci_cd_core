import '../../core/errors/app_exception.dart';
import '../../core/errors/exit_codes.dart';

/// Base exception for GitLab integration failures.
class GitlabException extends AppException {
  const GitlabException(
    super.message, {
    super.details,
    super.cause,
    super.exitCode = ExitCodes.network,
    this.statusCode,
  });

  final int? statusCode;
}

class GitlabUnauthorizedException extends GitlabException {
  const GitlabUnauthorizedException([
    super.message = 'GitLab authentication failed.',
  ]) : super(
          exitCode: ExitCodes.auth,
          statusCode: 401,
          details:
              'Check that your personal access token is valid and not expired.',
        );
}

class GitlabForbiddenException extends GitlabException {
  const GitlabForbiddenException([
    super.message = 'GitLab access forbidden.',
  ]) : super(
          exitCode: ExitCodes.auth,
          statusCode: 403,
          details:
              'Your token may lack the required scopes or project permissions.',
        );
}

class GitlabNotFoundException extends GitlabException {
  const GitlabNotFoundException([
    super.message = 'GitLab resource not found.',
  ]) : super(
          statusCode: 404,
        );
}

class GitlabRateLimitException extends GitlabException {
  GitlabRateLimitException({
    this.retryAfter,
  }) : super(
          'GitLab API rate limit exceeded.',
          statusCode: 429,
          details: retryAfter == null
              ? 'Retry later.'
              : 'Retry after ${retryAfter.inSeconds}s.',
        );

  final Duration? retryAfter;
}

class GitlabTimeoutException extends GitlabException {
  const GitlabTimeoutException()
      : super(
          'GitLab API request timed out.',
          details:
              'Check network connectivity and GitLab instance availability.',
        );
}
