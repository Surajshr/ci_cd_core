import '../../core/errors/exit_codes.dart';
import '../../workflows/setup_workflow.dart';
import 'base_command.dart';

/// End-to-end setup workflow for Flutter + GitLab + Fastlane.
class SetupCommand extends MobileDeployCommand {
  SetupCommand(super.context) {
    argParser
      ..addOption(
        'directory',
        abbr: 'C',
        help: 'Project directory (defaults to current directory).',
      )
      ..addFlag(
        'dry-run',
        help: 'Preview setup actions without writing files or provisioning.',
        negatable: false,
      )
      ..addFlag(
        'force',
        abbr: 'f',
        negatable: false,
        help: 'Overwrite existing generated files (creates backups).',
      )
      ..addFlag(
        'interactive',
        defaultsTo: true,
        help: 'Prompt for missing values (disable with --no-interactive).',
      )
      ..addOption(
        'project-id',
        help: 'GitLab project id (required for non-interactive setup).',
      )
      ..addOption(
        'branch',
        help: 'Deployment branch to configure.',
      )
      ..addFlag(
        'skip-variables',
        negatable: false,
        help: 'Skip GitLab CI variable provisioning.',
      )
      ..addFlag(
        'commit',
        negatable: false,
        help: 'Create a local git commit for generated files.',
      )
      ..addOption(
        'android-flavor',
        help: 'Android product flavor to deploy.',
      )
      ..addOption(
        'android-distribution',
        allowed: ['internal', 'alpha', 'beta', 'production'],
        help: 'Google Play track (internal, alpha, beta, production).',
      )
      ..addOption(
        'ios-scheme',
        help: 'iOS Xcode scheme to build.',
      )
      ..addOption(
        'testflight-groups',
        help: 'Comma-separated TestFlight group names for iOS upload.',
      )
      ..addOption(
        'android-key-file',
        help: 'Path to Google Play JSON key file for GOOGLE_PLAY_JSON_KEY.',
      )
      ..addOption(
        'android-keystore-file',
        help: 'Path to Android upload keystore for ANDROID_KEYSTORE.',
      )
      ..addOption(
        'android-keystore-password',
        help: 'Android keystore password (prefer interactive prompt).',
        hide: true,
      )
      ..addOption(
        'android-key-alias',
        help: 'Android signing key alias.',
      )
      ..addOption(
        'android-key-password',
        help: 'Android key password (prefer interactive prompt).',
        hide: true,
      )
      ..addOption(
        'ios-key-id',
        help: 'App Store Connect API Key ID.',
      )
      ..addOption(
        'ios-issuer-id',
        help: 'App Store Connect Issuer ID.',
      )
      ..addOption(
        'ios-key-file',
        help: 'Path to App Store Connect .p8 key file.',
      )
      ..addOption(
        'match-git-url',
        help: 'Fastlane Match certificates git repository URL.',
      )
      ..addOption(
        'match-password',
        help: 'Fastlane Match encryption password (prefer interactive prompt).',
        hide: true,
      );
  }

  @override
  final String name = 'setup';

  @override
  final String description =
      'Configure GitLab CI/CD, Fastlane, and deployment settings.';

  @override
  Future<int> run() async {
    final projectIdRaw = argResults?['project-id'] as String?;
    final projectId = projectIdRaw == null ? null : int.tryParse(projectIdRaw);
    if (projectIdRaw != null && projectId == null) {
      terminal.error('--project-id must be an integer.');
      return ExitCodes.usage;
    }

    final testflightGroups = (argResults?['testflight-groups'] as String?)
        ?.split(',')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList(growable: false);

    final options = SetupOptions(
      directory: argResults?['directory'] as String?,
      dryRun: argResults?['dry-run'] as bool? ?? false,
      force: argResults?['force'] as bool? ?? false,
      interactive: argResults?['interactive'] as bool? ?? true,
      projectId: projectId,
      branch: argResults?['branch'] as String?,
      skipVariables: argResults?['skip-variables'] as bool? ?? false,
      commit: argResults?['commit'] as bool? ?? false,
      androidFlavor: argResults?['android-flavor'] as String?,
      androidDistribution: argResults?['android-distribution'] as String?,
      iosScheme: argResults?['ios-scheme'] as String?,
      testflightGroups: testflightGroups,
      androidKeyPath: argResults?['android-key-file'] as String?,
      androidKeystorePath: argResults?['android-keystore-file'] as String?,
      androidKeystorePassword:
          argResults?['android-keystore-password'] as String?,
      androidKeyAlias: argResults?['android-key-alias'] as String?,
      androidKeyPassword: argResults?['android-key-password'] as String?,
      iosKeyId: argResults?['ios-key-id'] as String?,
      iosIssuerId: argResults?['ios-issuer-id'] as String?,
      iosKeyPath: argResults?['ios-key-file'] as String?,
      matchGitUrl: argResults?['match-git-url'] as String?,
      matchPassword: argResults?['match-password'] as String?,
    );

    final result = await context.setupWorkflow.run(options);

    terminal.writeln();
    terminal.heading('Setup summary');
    for (final step in result.steps) {
      terminal.writeln('- $step');
    }
    if (result.projectPath != null) {
      terminal.writeln('GitLab project: ${result.projectPath}');
    }
    return ExitCodes.success;
  }
}
