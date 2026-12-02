import '../integrations/gitlab/gitlab_models/gitlab_pipeline.dart';

/// Outcome of a rollback helper run.
class RollbackResult {
  const RollbackResult({
    required this.action,
    required this.steps,
    required this.dryRun,
    this.pipeline,
  });

  /// Human-readable action taken (`retry`, `cancel`, etc.).
  final String action;
  final List<String> steps;
  final bool dryRun;
  final GitlabPipeline? pipeline;
}
