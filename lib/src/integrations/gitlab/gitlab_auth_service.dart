import '../../core/errors/app_exception.dart';
import '../../core/security/credential_store.dart';
import 'gitlab_client.dart';
import 'gitlab_exceptions.dart';
import 'gitlab_models/gitlab_user.dart';

/// Result of a successful GitLab login.
class GitlabAuthSession {
  const GitlabAuthSession({
    required this.baseUrl,
    required this.user,
    required this.storedSecurely,
  });

  final String baseUrl;
  final GitlabUser user;
  final bool storedSecurely;
}

/// Handles GitLab PAT authentication and local credential lifecycle.
class GitlabAuthService {
  GitlabAuthService({
    required CredentialStore credentialStore,
    GitlabClient Function(String baseUrl, String token)? clientFactory,
  })  : _store = credentialStore,
        _clientFactory = clientFactory ??
            ((baseUrl, token) => GitlabClient(baseUrl: baseUrl, token: token));

  final CredentialStore _store;
  final GitlabClient Function(String baseUrl, String token) _clientFactory;

  /// Validates [token] against GitLab and optionally persists it.
  Future<GitlabAuthSession> login({
    required String token,
    String baseUrl = 'https://gitlab.com',
    bool persist = true,
    bool allowInsecureStorage = false,
  }) async {
    final normalizedToken = token.trim();
    if (normalizedToken.isEmpty) {
      throw const AuthException('GitLab token must not be empty.');
    }

    final normalizedBase = GitlabClient.normalizeBaseUrl(baseUrl);
    final client = _clientFactory(normalizedBase, normalizedToken);
    try {
      final user = await _fetchCurrentUser(client);

      if (persist) {
        await _persistCredentials(
          baseUrl: normalizedBase,
          token: normalizedToken,
          username: user.username,
          allowInsecureStorage: allowInsecureStorage,
        );
      }

      return GitlabAuthSession(
        baseUrl: normalizedBase,
        user: user,
        storedSecurely: _store.isSecure,
      );
    } finally {
      client.close();
    }
  }

  /// Validates currently stored credentials.
  Future<GitlabAuthSession> validateStoredSession() async {
    final client = await createAuthenticatedClient();
    try {
      final user = await _fetchCurrentUser(client);
      final baseUrl = await _store.read(CredentialKeys.gitlabBaseUrl) ??
          'https://gitlab.com';
      return GitlabAuthSession(
        baseUrl: GitlabClient.normalizeBaseUrl(baseUrl),
        user: user,
        storedSecurely: _store.isSecure,
      );
    } finally {
      client.close();
    }
  }

  /// Whether credentials appear to be stored locally.
  Future<bool> isLoggedIn() async {
    final token = await _store.read(CredentialKeys.gitlabToken);
    return token != null && token.isNotEmpty;
  }

  /// Builds a client from stored credentials.
  Future<GitlabClient> createAuthenticatedClient() async {
    final token = await _store.read(CredentialKeys.gitlabToken);
    if (token == null || token.isEmpty) {
      throw const AuthException(
        'Not authenticated with GitLab.',
        details: 'Run: mobile-deploy auth login',
      );
    }
    final baseUrl = await _store.read(CredentialKeys.gitlabBaseUrl) ??
        'https://gitlab.com';
    return _clientFactory(GitlabClient.normalizeBaseUrl(baseUrl), token);
  }

  /// Removes stored GitLab credentials.
  Future<void> logout() async {
    await _store.delete(CredentialKeys.gitlabToken);
    await _store.delete(CredentialKeys.gitlabBaseUrl);
    await _store.delete(CredentialKeys.gitlabUsername);
  }

  Future<GitlabUser> _fetchCurrentUser(GitlabClient client) async {
    try {
      final json = await client.getJson('/user');
      return GitlabUser.fromJson(json);
    } on GitlabUnauthorizedException {
      throw const AuthException(
        'GitLab rejected the personal access token.',
        details: 'Create a token with api (or read_api + write scopes as needed).',
      );
    }
  }

  Future<void> _persistCredentials({
    required String baseUrl,
    required String token,
    required String username,
    required bool allowInsecureStorage,
  }) async {
    if (!_store.isSecure && !allowInsecureStorage) {
      throw const AuthException(
        'Secure credential storage is not available.',
        details:
            'Re-run with --allow-insecure-storage to store the token in a local '
            'file under ~/.mobile-deploy (not recommended), or configure a '
            'secure credential store.',
      );
    }

    await _store.write(CredentialKeys.gitlabToken, token);
    await _store.write(CredentialKeys.gitlabBaseUrl, baseUrl);
    await _store.write(CredentialKeys.gitlabUsername, username);
  }
}
