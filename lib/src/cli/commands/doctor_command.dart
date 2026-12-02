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
      )
      ..addFlag(
        'strict',
        negatable: false,
        help: 'Exit non-zero when doctor reports any failures.',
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
    final strict = argResults?['strict'] as bool? ?? false;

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
    if (!strict) {
      terminal.muted('Use --strict to fail CI when doctor reports failures.');
    }

    if (strict && report.hasFailures) {
      return ExitCodes.config;
    }
    return ExitCodes.success;
  }
}
