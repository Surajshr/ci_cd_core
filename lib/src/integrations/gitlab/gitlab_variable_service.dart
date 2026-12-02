import 'gitlab_client.dart';
import 'gitlab_exceptions.dart';
import 'gitlab_models/gitlab_variable.dart';

/// Manages GitLab CI/CD variables with idempotent provisioning.
///
/// Never logs or prints secret values.
class GitlabVariableService {
  GitlabVariableService(this._client);

  final GitlabClient _client;

  Future<List<GitlabVariable>> listVariables(int projectId) async {
    final rows = await _client.getPaginated('/projects/$projectId/variables');
    return rows.map(GitlabVariable.fromJson).toList(growable: false);
  }

  Future<GitlabVariable?> findVariable(
    int projectId,
    String key, {
    String environmentScope = '*',
  }) async {
    try {
      final encodedKey = Uri.encodeComponent(key);
      final json = await _client.getJson(
        '/projects/$projectId/variables/$encodedKey',
        query: {'filter[environment_scope]': environmentScope},
      );
      return GitlabVariable.fromJson(json);
    } on GitlabNotFoundException {
      return null;
    }
  }

  Future<GitlabVariable> createVariable(
    int projectId,
    GitlabVariable variable,
  ) async {
    final json = await _client.postJson(
      '/projects/$projectId/variables',
      body: variable.toRequestBody(),
    );
    return GitlabVariable.fromJson(json);
  }

  Future<GitlabVariable> updateVariable(
    int projectId,
    GitlabVariable variable,
  ) async {
    final encodedKey = Uri.encodeComponent(variable.key);
    final json = await _client.putJson(
      '/projects/$projectId/variables/$encodedKey',
      body: variable.toRequestBody(),
      query: {'filter[environment_scope]': variable.environmentScope},
    );
    return GitlabVariable.fromJson(json);
  }

  Future<void> deleteVariable(
    int projectId,
    String key, {
    String environmentScope = '*',
  }) async {
    final encodedKey = Uri.encodeComponent(key);
    await _client.delete(
      '/projects/$projectId/variables/$encodedKey',
      query: {'filter[environment_scope]': environmentScope},
    );
  }

  /// Creates or updates a variable without duplicating it.
  ///
  /// Compares non-secret metadata. Because GitLab may not return existing
  /// secret values, an existing variable with matching metadata is treated as
  /// unchanged unless [forceValueUpdate] is true.
  Future<VariableProvisionResult> ensureVariable(
    int projectId,
    GitlabVariable desired, {
    bool forceValueUpdate = false,
  }) async {
    final existing = await findVariable(
      projectId,
      desired.key,
      environmentScope: desired.environmentScope,
    );

    if (existing == null) {
      await createVariable(projectId, desired);
      return VariableProvisionResult(
        key: desired.key,
        action: VariableProvisionAction.created,
      );
    }

    final metadataMatches = existing.variableType == desired.variableType &&
        existing.protected == desired.protected &&
        existing.masked == desired.masked &&
        existing.raw == desired.raw &&
        existing.environmentScope == desired.environmentScope &&
        (existing.description ?? '') == (desired.description ?? '');

    if (metadataMatches && !forceValueUpdate) {
      return VariableProvisionResult(
        key: desired.key,
        action: VariableProvisionAction.unchanged,
      );
    }

    await updateVariable(projectId, desired);
    return VariableProvisionResult(
      key: desired.key,
      action: VariableProvisionAction.updated,
    );
  }
}
