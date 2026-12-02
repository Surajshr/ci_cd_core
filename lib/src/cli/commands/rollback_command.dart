import '../../core/errors/exit_codes.dart';
import '../../workflows/rollback_workflow.dart';
import 'base_command.dart';

/// Retries or cancels a GitLab deployment pipeline.
class RollbackCommand extends MobileDeployCommand {
  RollbackCommand(super.context) {
    argParser
      ..addOption(
        'directory',
        abbr: 'C',
        help: 'Project directory (defaults to current directory).',
      )
      ..addFlag(
        'dry-run',
        help: 'Show the target pipeline without modifying it.',
        negatable: false,
      )
      ..addOption(
        'pipeline-id',
        help: 'GitLab pipeline id to retry or cancel.',
      )
      ..addOption(
        'ref',
        help: 'Git ref used when selecting the latest pipeline.',
      )
      ..addFlag(
        'cancel',
        negatable: false,
        help: 'Cancel a running pipeline instead of retrying a failed one.',
      );
  }

  @override
  final String name = 'rollback';

  @override
  final String description =
      'Retry or cancel a GitLab deploy pipeline (not store-level rollback).';

  @override
  Future<int> run() async {
    final pipelineIdRaw = argResults?['pipeline-id'] as String?;
    final pipelineId =
        pipelineIdRaw == null ? null : int.tryParse(pipelineIdRaw);
    if (pipelineIdRaw != null && pipelineId == null) {
      terminal.error('--pipeline-id must be an integer.');
      return ExitCodes.usage;
    }

    final result = await context.rollbackWorkflow.run(
      RollbackOptions(
        directory: argResults?['directory'] as String?,
        dryRun: argResults?['dry-run'] as bool? ?? false,
        pipelineId: pipelineId,
        cancel: argResults?['cancel'] as bool? ?? false,
        ref: argResults?['ref'] as String?,
      ),
    );

    terminal.writeln();
    terminal.heading('Rollback summary');
    for (final step in result.steps) {
      terminal.writeln('- $step');
    }
    if (result.pipeline?.webUrl != null) {
      terminal.writeln('Pipeline: ${result.pipeline!.webUrl}');
    }
    return ExitCodes.success;
  }
}
