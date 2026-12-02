import '../integrations/gitlab/gitlab_models/gitlab_pipeline.dart';

/// Platform targeted by `mobile-deploy deploy`.
enum DeployPlatform {
  android,
  ios,
  all;

  static DeployPlatform parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'android':
      case null:
      case '':
        return DeployPlatform.android;
      case 'ios':
        return DeployPlatform.ios;
      case 'all':
        return DeployPlatform.all;
      default:
        throw FormatException(
          'Unsupported deploy platform "$raw". Use android, ios, or all.',
        );
    }
  }

  String toCli() => name;
}

/// Outcome of a deploy workflow run.
class DeployResult {
  const DeployResult({
    required this.platform,
    required this.ref,
    required this.steps,
    required this.dryRun,
    this.pipeline,
    this.waited = false,
    this.timedOut = false,
  });

  final DeployPlatform platform;
  final String ref;
  final List<String> steps;
  final bool dryRun;
  final GitlabPipeline? pipeline;
  final bool waited;
  final bool timedOut;

  bool get pipelineSucceeded =>
      waited &&
      !timedOut &&
      pipeline != null &&
      pipeline!.status.trim().toLowerCase() == 'success';
}
