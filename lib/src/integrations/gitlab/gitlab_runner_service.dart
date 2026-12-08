import 'gitlab_client.dart';
import 'gitlab_models/gitlab_created_runner.dart';

/// Creates GitLab runner configurations via the REST API.
///
/// This only creates the runner **in GitLab**. You must still run
/// `gitlab-runner register` on the Mac (or Linux) host.
class GitlabRunnerService {
  GitlabRunnerService(this._client);

  final GitlabClient _client;

  /// Creates a project runner and returns a one-time authentication token.
  ///
  /// Requires a PAT (or project token) with the `create_runner` scope and
  /// Maintainer+ on the project.
  Future<GitlabCreatedRunner> createProjectRunner({
    required int projectId,
    required String description,
    required List<String> tags,
    bool runUntagged = false,
    bool locked = true,
    String accessLevel = 'not_protected',
  }) {
    return _createRunner(
      runnerType: 'project_type',
      projectId: projectId,
      description: description,
      tags: tags,
      runUntagged: runUntagged,
      locked: locked,
      accessLevel: accessLevel,
    );
  }

  /// Creates a group runner shared by projects in the group.
  Future<GitlabCreatedRunner> createGroupRunner({
    required int groupId,
    required String description,
    required List<String> tags,
    bool runUntagged = false,
    String accessLevel = 'not_protected',
  }) {
    return _createRunner(
      runnerType: 'group_type',
      groupId: groupId,
      description: description,
      tags: tags,
      runUntagged: runUntagged,
      locked: false,
      accessLevel: accessLevel,
    );
  }

  Future<GitlabCreatedRunner> _createRunner({
    required String runnerType,
    required String description,
    required List<String> tags,
    required bool runUntagged,
    required bool locked,
    required String accessLevel,
    int? projectId,
    int? groupId,
  }) async {
    final normalizedTags = tags
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList(growable: false);

    final body = <String, dynamic>{
      'runner_type': runnerType,
      'description': description,
      'run_untagged': runUntagged,
      'locked': locked,
      'access_level': accessLevel,
      if (normalizedTags.isNotEmpty) 'tag_list': normalizedTags,
      if (projectId != null) 'project_id': projectId,
      if (groupId != null) 'group_id': groupId,
    };

    final json = await _client.postJson('/user/runners', body: body);
    return GitlabCreatedRunner.fromJson(json);
  }
}
