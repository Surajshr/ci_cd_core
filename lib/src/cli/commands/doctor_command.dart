import '../../core/errors/app_exception.dart';
import '../../core/errors/exit_codes.dart';
import '../../models/project_info.dart';
import 'base_command.dart';

/// Read-only environment and project diagnostics.
class DoctorCommand extends MobileDeployCommand {
  DoctorCommand(super.context) {
    argParser
      ..addOption(
        'directory',
        abbr: 'C',
        help: 'Project directory (defaults to current directory).',
      )
      ..addFlag(
        'remote',
        negatable: false,
        help: 'Also probe stored GitLab credentials against the API.',
      );
  }

  @override
  final String name = 'doctor';

  @override
  final String description =
      'Diagnose local tooling, project state, and deployment readiness.';

  @override
  Future<int> run() async {
    final directory = argResults?['directory'] as String?;
    final remote = argResults?['remote'] as bool? ?? false;

    ProjectInfo? info;
    try {
      info = await context.detectionService.detect(directory: directory);
    } on ConfigException {
      info = null;
    }

    final root = directory ?? info?.rootPath ?? '.';
    final config = context.configurationService.tryLoad(directory: root);

    final report = await context.diagnosticService.diagnose(
      projectRoot: root,
      project: info,
      config: config,
      gitlabAuthService: context.gitlabAuthService,
      checkRemoteGitlab: remote,
    );

    terminal.writeln(context.diagnosticService.format(report));
    terminal.writeln();
    terminal.muted('Doctor is read-only and does not modify your project.');

    // Doctor always exits 0 unless unexpected errors occur; findings are informational.
    return ExitCodes.success;
  }
}
