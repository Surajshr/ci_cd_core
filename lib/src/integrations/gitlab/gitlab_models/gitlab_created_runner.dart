/// Result of creating a runner via `POST /user/runners`.
///
/// [token] is shown only once by GitLab; store it securely and register
/// the runner on the Mac before leaving the terminal session.
class GitlabCreatedRunner {
  const GitlabCreatedRunner({
    required this.id,
    required this.token,
    this.tokenExpiresAt,
  });

  final int id;

  /// Runner authentication token (`glrt-...`). One-time from the API.
  final String token;
  final String? tokenExpiresAt;

  factory GitlabCreatedRunner.fromJson(Map<String, dynamic> json) {
    final token = json['token']?.toString();
    if (token == null || token.isEmpty) {
      throw const FormatException(
        'GitLab create-runner response missing token.',
      );
    }
    return GitlabCreatedRunner(
      id: _asInt(json['id']),
      token: token,
      tokenExpiresAt: json['token_expires_at']?.toString(),
    );
  }

  static int _asInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    throw FormatException('Expected int, got $value');
  }
}
