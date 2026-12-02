import 'package:args/command_runner.dart';

import '../base_command.dart';
import 'login_command.dart';
import 'logout_command.dart';

/// Parent command for authentication subcommands.
class AuthCommand extends Command<int> {
  AuthCommand(this.context) {
    addSubcommand(LoginCommand(context));
    addSubcommand(LogoutCommand(context));
  }

  final CliContext context;

  @override
  final String name = 'auth';

  @override
  final String description = 'Manage GitLab authentication.';

  @override
  void printUsage() => context.terminal.writeln(usage);
}
