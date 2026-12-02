import 'gitlab_client.dart';
import 'gitlab_models/gitlab_project.dart';

/// GitLab project listing and lookup.
class GitlabProjectService {
  GitlabProjectService(this._client);

  final GitlabClient _client;

  /// Lists projects visible to the authenticated user.
  Future<List<GitlabProject>> listProjects({
    bool membership = true,
    String? search,
    int perPage = 100,
  }) async {
    final query = <String, String>{
      'membership': '$membership',
      'simple': 'true',
      'order_by': 'last_activity_at',
      'sort': 'desc',
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    };

    final rows = await _client.getPaginated('/projects', query: query, perPage: perPage);
    return rows.map(GitlabProject.fromJson).toList(growable: false);
  }

  /// Retrieves a single project by numeric id or URL-encoded path.
  Future<GitlabProject> getProject(String idOrPath) async {
    final encoded = Uri.encodeComponent(idOrPath);
    // encodeComponent encodes `/` which GitLab expects for path lookups.
    final json = await _client.getJson('/projects/$encoded');
    return GitlabProject.fromJson(json);
  }

  /// Convenience lookup by numeric project id.
  Future<GitlabProject> getProjectById(int projectId) {
    return getProject('$projectId');
  }
}
