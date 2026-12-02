import '../../core/errors/exit_codes.dart';
import 'base_command.dart';

/// Validates project, GitLab, and deployment configuration.
class ValidateCommand extends MobileDeployCommand {
  ValidateCommand(super.context) {
    argParser
      ..addOption(
        'directory',
        abbr: 'C',
        help: 'Project directory (defaults to current directory).',
      )
      ..addFlag(
        'remote',
        negatable: false,
        help: 'Also validate stored GitLab credentials against the API.',
      );
  }

  @override
  final String name = 'validate';

  @override
  final String description =
      'Validate Flutter project, CI/CD, and deployment configuration.';

  @override
  Future<int> run() async {
    final directory = argResults?['directory'] as String?;
    final remote = argResults?['remote'] as bool? ?? false;

    final info = await context.detectionService.detectFlutterProject(
      directory: directory,
    );
    final root = directory ?? info.rootPath;
    final config = context.configurationService.tryLoad(directory: root);

    final report = await context.validationService.validate(
      projectRoot: root,
      project: info,
      config: config,
      gitlabAuthService: context.gitlabAuthService,
      checkRemoteGitlab: remote,
    );

    terminal.writeln(context.validationService.format(report));

    if (report.hasFailures) {
      return ExitCodes.config;
    }
    return ExitCodes.success;
  }
}
