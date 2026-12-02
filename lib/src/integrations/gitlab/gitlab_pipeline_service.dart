import 'gitlab_client.dart';
import 'gitlab_models/gitlab_pipeline.dart';

/// Retrieves and triggers GitLab pipelines.
class GitlabPipelineService {
  GitlabPipelineService(
    this._client, {
    Future<void> Function(Duration delay)? sleeper,
  }) : _sleeper = sleeper ?? Future<void>.delayed;

  final GitlabClient _client;
  final Future<void> Function(Duration delay) _sleeper;

  static const terminalStatuses = {
    'success',
    'failed',
    'canceled',
    'cancelled',
    'skipped',
    'manual',
  };

  Future<List<GitlabPipeline>> listPipelines(
    int projectId, {
    String? ref,
    int perPage = 20,
  }) async {
    final rows = await _client.getPaginated(
      '/projects/$projectId/pipelines',
      query: {
        if (ref != null && ref.isNotEmpty) 'ref': ref,
      },
      perPage: perPage,
    );
    return rows.map(GitlabPipeline.fromJson).toList(growable: false);
  }

  Future<GitlabPipeline> getPipeline(int projectId, int pipelineId) async {
    final json =
        await _client.getJson('/projects/$projectId/pipelines/$pipelineId');
    return GitlabPipeline.fromJson(json);
  }

  Future<GitlabPipeline> triggerPipeline({
    required int projectId,
    required String ref,
    Map<String, String>? variables,
  }) async {
    final body = <String, dynamic>{
      'ref': ref,
      if (variables != null && variables.isNotEmpty)
        'variables': [
          for (final entry in variables.entries)
            {'key': entry.key, 'value': entry.value},
        ],
    };
    final json = await _client.postJson(
      '/projects/$projectId/pipeline',
      body: body,
    );
    return GitlabPipeline.fromJson(json);
  }

  /// Retries a failed/canceled pipeline (GitLab creates a new pipeline run).
  Future<GitlabPipeline> retryPipeline({
    required int projectId,
    required int pipelineId,
  }) async {
    final json = await _client.postJson(
      '/projects/$projectId/pipelines/$pipelineId/retry',
    );
    return GitlabPipeline.fromJson(json);
  }

  /// Cancels a running pipeline.
  Future<GitlabPipeline> cancelPipeline({
    required int projectId,
    required int pipelineId,
  }) async {
    final json = await _client.postJson(
      '/projects/$projectId/pipelines/$pipelineId/cancel',
    );
    return GitlabPipeline.fromJson(json);
  }

  /// Polls until the pipeline reaches a terminal status or [timeout] elapses.
  Future<PipelineWaitResult> waitForPipeline({
    required int projectId,
    required int pipelineId,
    Duration timeout = const Duration(minutes: 45),
    Duration pollInterval = const Duration(seconds: 10),
    void Function(GitlabPipeline pipeline)? onPoll,
  }) async {
    final deadline = DateTime.now().add(timeout);
    var current = await getPipeline(projectId, pipelineId);
    onPoll?.call(current);

    while (!_isTerminal(current.status)) {
      if (DateTime.now().isAfter(deadline)) {
        return PipelineWaitResult(
          pipeline: current,
          timedOut: true,
        );
      }
      await _sleeper(pollInterval);
      current = await getPipeline(projectId, pipelineId);
      onPoll?.call(current);
    }

    return PipelineWaitResult(
      pipeline: current,
      timedOut: false,
    );
  }

  bool _isTerminal(String status) =>
      terminalStatuses.contains(status.trim().toLowerCase());
}

/// Outcome of waiting on a pipeline.
class PipelineWaitResult {
  const PipelineWaitResult({
    required this.pipeline,
    required this.timedOut,
  });

  final GitlabPipeline pipeline;
  final bool timedOut;

  bool get succeeded =>
      !timedOut && pipeline.status.trim().toLowerCase() == 'success';
}
