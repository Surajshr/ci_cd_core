import '../../../core/errors/exit_codes.dart';
import '../../../core/security/credential_store.dart';
import '../../../core/security/os_secure_credential_store.dart';
import '../base_command.dart';

/// Authenticates with GitLab using a personal access token (MVP).
class LoginCommand extends MobileDeployCommand {
  LoginCommand(super.context) {
    argParser
      ..addOption(
        'host',
        help: 'GitLab instance base URL.',
        defaultsTo: 'https://gitlab.com',
      )
      ..addOption(
        'token',
        help: 'Personal access token (prefer interactive prompt).',
        hide: true,
      )
      ..addFlag(
        'allow-insecure-storage',
        negatable: false,
        help:
            'Store the token in a local plaintext file instead of OS secure '
            'storage (not recommended; for CI/locked-down environments).',
      )
      ..addFlag(
        'no-store',
        negatable: false,
        help: 'Validate the token without persisting credentials.',
      );
  }

  @override
  final String name = 'login';

  @override
  final String description = 'Authenticate with GitLab.';

  @override
  Future<int> run() async {
    final host = argResults?['host'] as String? ?? 'https://gitlab.com';
    final allowInsecure =
        argResults?['allow-insecure-storage'] as bool? ?? false;
    final noStore = argResults?['no-store'] as bool? ?? false;
    var token = argResults?['token'] as String?;

    if (token == null || token.trim().isEmpty) {
      if (!terminal.isInteractive) {
        terminal.error(
          'A GitLab token is required in non-interactive mode.',
        );
        terminal.writeln(
          'Pass --token <pat>, or run interactively and paste the token.',
        );
        return ExitCodes.usage;
      }
      terminal.writeln(
        'Create a GitLab personal access token with API access, then paste it.',
      );
      token = terminal.promptSecret('GitLab personal access token');
    }

    if (token == null || token.trim().isEmpty) {
      terminal.error('A GitLab token is required.');
      return ExitCodes.usage;
    }

    var useInsecure = allowInsecure;
    if (!noStore && useInsecure) {
      terminal.warn(
        'Storing the token in plaintext under ~/.mobile-deploy '
        '(insecure fallback).',
      );
    }

    if (!noStore && !useInsecure && !context.credentialStore.isSecure) {
      terminal.warn(
        'Secure OS credential storage is not available for this session.',
      );
      terminal.warn(
        'Token persistence requires an explicit insecure fallback.',
      );
      final confirmed = terminal.confirm(
        'Store token in plaintext under ~/.mobile-deploy?',
      );
      if (!confirmed) {
        terminal.writeln(
          'Aborted. Re-run with --allow-insecure-storage to confirm, '
          'or use --no-store to validate only.',
        );
        return ExitCodes.auth;
      }
      useInsecure = true;
    }

    if (!noStore && useInsecure) {
      final store = context.credentialStore;
      if (store is PreferOsSecureCredentialStore) {
        store.enableInsecureWrites();
      }
    }

    final session = await context.gitlabAuthService.login(
      token: token,
      baseUrl: host,
      persist: !noStore,
      allowInsecureStorage: useInsecure,
    );

    // Never print the token.
    terminal.success(
      'Authenticated as ${session.user.username} (${session.user.name})',
    );
    terminal.writeln('GitLab host: ${session.baseUrl}');
    if (noStore) {
      terminal.writeln('Credentials were not stored (--no-store).');
    } else if (!session.storedSecurely) {
      terminal.warn(
        'Credentials stored using insecure local file storage '
        '(${InsecureFileCredentialStore.defaultPath()}).',
      );
    } else {
      terminal.writeln('Credentials stored securely (OS keychain/credential store).');
    }
    return ExitCodes.success;
  }
}
