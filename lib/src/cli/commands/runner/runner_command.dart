import 'package:args/command_runner.dart';

import '../base_command.dart';
import 'create_runner_command.dart';

/// Parent command for GitLab runner helpers.
class RunnerCommand extends Command<int> {
  RunnerCommand(this.context) {
    addSubcommand(CreateRunnerCommand(context));
  }

  final CliContext context;

  @override
  final String name = 'runner';

  @override
  final String description =
      'Create GitLab runner configs (register on the Mac separately).';

  @override
  void printUsage() => context.terminal.writeln(usage);
}
