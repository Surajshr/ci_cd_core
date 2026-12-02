import '../../core/errors/app_exception.dart';
import '../../core/errors/exit_codes.dart';
import '../../models/deploy_result.dart';
import '../../workflows/deploy_workflow.dart';
import 'base_command.dart';

/// Triggers a GitLab CI deployment pipeline for a configured platform.
class DeployCommand extends MobileDeployCommand {
  DeployCommand(super.context) {
    argParser
      ..addOption(
        'directory',
        abbr: 'C',
        help: 'Project directory (defaults to current directory).',
      )
      ..addFlag(
        'dry-run',
        help: 'Validate and report without triggering a deployment.',
        negatable: false,
      )
      ..addOption(
        'platform',
        allowed: ['android', 'ios', 'all'],
        defaultsTo: 'android',
        help: 'Deployment platform: android, ios, or all.',
      )
      ..addOption(
        'ref',
        help: 'Git ref/branch to pipeline (defaults to gitlab.branch).',
      )
      ..addOption(
        'track',
        allowed: ['internal', 'alpha', 'beta', 'production'],
        help:
            'One-shot Google Play track override (sets ANDROID_PLAY_TRACK).',
      )
      ..addFlag(
        'wait',
        negatable: false,
        help: 'Poll GitLab until the pipeline reaches a terminal status.',
      )
      ..addOption(
        'wait-timeout',
        help: 'Max minutes to wait when --wait is set (default: 45).',
        defaultsTo: '45',
      )
      ..addOption(
        'poll-interval',
        help: 'Seconds between pipeline status polls (default: 10).',
        defaultsTo: '10',
      );
  }

  @override
  final String name = 'deploy';

  @override
  final String description =
      'Deploy the application through the configured CI/CD pipeline.';

  @override
  Future<int> run() async {
    final platformRaw = argResults?['platform'] as String? ?? 'android';
    final DeployPlatform platform;
    try {
      platform = DeployPlatform.parse(platformRaw);
    } on FormatException catch (error) {
      throw CliUsageException(error.message);
    }

    final waitTimeoutRaw = argResults?['wait-timeout'] as String? ?? '45';
    final waitTimeoutMinutes = int.tryParse(waitTimeoutRaw);
    if (waitTimeoutMinutes == null || waitTimeoutMinutes <= 0) {
      throw const CliUsageException(
        '--wait-timeout must be a positive integer (minutes).',
      );
    }

    final pollRaw = argResults?['poll-interval'] as String? ?? '10';
    final pollSeconds = int.tryParse(pollRaw);
    if (pollSeconds == null || pollSeconds <= 0) {
      throw const CliUsageException(
        '--poll-interval must be a positive integer (seconds).',
      );
    }

    final result = await context.deployWorkflow.run(
      DeployOptions(
        directory: argResults?['directory'] as String?,
        dryRun: argResults?['dry-run'] as bool? ?? false,
        platform: platform,
        ref: argResults?['ref'] as String?,
        androidTrack: argResults?['track'] as String?,
        wait: argResults?['wait'] as bool? ?? false,
        waitTimeout: Duration(minutes: waitTimeoutMinutes),
        pollInterval: Duration(seconds: pollSeconds),
      ),
    );

    terminal.writeln();
    terminal.heading('Deploy summary');
    for (final step in result.steps) {
      terminal.writeln('- $step');
    }
    if (result.pipeline?.webUrl != null) {
      terminal.writeln('Pipeline: ${result.pipeline!.webUrl}');
    }

    if (result.waited && result.timedOut) {
      return ExitCodes.network;
    }
    if (result.waited && !result.pipelineSucceeded) {
      return ExitCodes.general;
    }
    return ExitCodes.success;
  }
}
