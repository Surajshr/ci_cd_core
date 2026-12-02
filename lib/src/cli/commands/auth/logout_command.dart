import '../../../core/errors/exit_codes.dart';
import '../base_command.dart';

/// Clears stored GitLab credentials.
class LogoutCommand extends MobileDeployCommand {
  LogoutCommand(super.context);

  @override
  final String name = 'logout';

  @override
  final String description = 'Remove stored GitLab credentials.';

  @override
  Future<int> run() async {
    final loggedIn = await context.gitlabAuthService.isLoggedIn();
    await context.gitlabAuthService.logout();
    if (loggedIn) {
      terminal.success('GitLab credentials removed.');
    } else {
      terminal.writeln('No stored GitLab credentials found.');
    }
    return ExitCodes.success;
  }
}
