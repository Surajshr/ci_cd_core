import '../../core/errors/exit_codes.dart';
import '../../models/project_config.dart';
import 'base_command.dart';

/// Initializes Mobile Deploy configuration for a Flutter project.
class InitCommand extends MobileDeployCommand {
  InitCommand(super.context) {
    argParser
      ..addOption(
        'directory',
        abbr: 'C',
        help: 'Project directory (defaults to current directory).',
      )
      ..addFlag(
        'force',
        abbr: 'f',
        negatable: false,
        help: 'Overwrite an existing mobile_deploy.yaml.',
      )
      ..addFlag(
        'dry-run',
        negatable: false,
        help: 'Print the configuration that would be written without saving.',
      );
  }

  @override
  final String name = 'init';

  @override
  final String description =
      'Initialize Mobile Deploy configuration for the current project.';

  @override
  Future<int> run() async {
    final directory = argResults?['directory'] as String?;
    final force = argResults?['force'] as bool? ?? false;
    final dryRun = argResults?['dry-run'] as bool? ?? false;

    final info = await context.detectionService.detectFlutterProject(
      directory: directory,
    );
    final config = MobileDeployConfig.fromProjectInfo(info);

    if (dryRun) {
      terminal.heading('Dry run: mobile_deploy.yaml');
      terminal.writeln(context.configurationService.encode(config));
      return ExitCodes.success;
    }

    final result = context.configurationService.initializeFromProject(
      info,
      directory: directory ?? info.rootPath,
      force: force,
    );

    terminal.success('Created ${result.path}');
    for (final warning in result.validation.warnings) {
      terminal.warn('Warning: ${warning.message}');
      if (warning.recommendation != null) {
        terminal.muted('  ${warning.recommendation}');
      }
    }
    terminal.writeln();
    terminal.writeln(context.inspectionService.summarizeConfig(result.config));
    return ExitCodes.success;
  }
}
