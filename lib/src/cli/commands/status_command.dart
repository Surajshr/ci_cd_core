import '../../core/errors/exit_codes.dart';
import '../../core/security/credential_store.dart';
import 'base_command.dart';

/// Shows current project and integration status.
class StatusCommand extends MobileDeployCommand {
  StatusCommand(super.context) {
    argParser.addOption(
      'directory',
      abbr: 'C',
      help: 'Project directory to inspect (defaults to current directory).',
    );
  }

  @override
  final String name = 'status';

  @override
  final String description =
      'Show detected project status and Mobile Deploy configuration.';

  @override
  Future<int> run() async {
    final directory = argResults?['directory'] as String?;
    log.fine('Inspecting project${directory == null ? '' : ' at $directory'}');

    final info = await context.detectionService.detectFlutterProject(
      directory: directory,
    );
    final config = context.configurationService.tryLoad(
      directory: directory ?? info.rootPath,
    );

    final loggedIn = await context.gitlabAuthService.isLoggedIn();
    final username = await context.credentialStore.read(
      CredentialKeys.gitlabUsername,
    );
    final baseUrl = await context.credentialStore.read(
      CredentialKeys.gitlabBaseUrl,
    );

    final summary = context.inspectionService.summarize(
      info,
      config: config,
      gitlabLoggedIn: loggedIn,
      gitlabUsername: username,
      gitlabBaseUrl: baseUrl,
    );
    terminal.writeln(summary);
    return ExitCodes.success;
  }
}
