import '../generators/generation_result.dart';
import '../integrations/gitlab/gitlab_models/gitlab_variable.dart';
import 'project_config.dart';

/// High-level setup workflow outcome.
class SetupResult {
  const SetupResult({
    required this.config,
    required this.generation,
    required this.variableResults,
    required this.steps,
    required this.dryRun,
    this.committed = false,
    this.projectPath,
  });

  final MobileDeployConfig config;
  final GenerationResult generation;
  final List<VariableProvisionResult> variableResults;
  final List<String> steps;
  final bool dryRun;
  final bool committed;
  final String? projectPath;
}
