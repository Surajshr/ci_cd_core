import 'dart:convert';

import 'gitlab_client.dart';
import 'gitlab_exceptions.dart';
import 'gitlab_models/gitlab_repository_file.dart';

/// Reads and writes files in a GitLab project repository.
class GitlabRepositoryService {
  GitlabRepositoryService(this._client);

  final GitlabClient _client;

  Future<GitlabRepositoryFile?> getFile({
    required int projectId,
    required String filePath,
    required String ref,
  }) async {
    try {
      final encodedPath = Uri.encodeComponent(filePath);
      final json = await _client.getJson(
        '/projects/$projectId/repository/files/$encodedPath',
        query: {'ref': ref},
      );
      final file = GitlabRepositoryFile.fromJson(json);
      if (file.encoding == 'base64') {
        final decoded = utf8.decode(base64.decode(file.content.replaceAll('\n', '')));
        return GitlabRepositoryFile(
          filePath: file.filePath,
          content: decoded,
          branch: file.branch,
          commitId: file.commitId,
          contentSha256: file.contentSha256,
          encoding: 'text',
        );
      }
      return file;
    } on GitlabNotFoundException {
      return null;
    }
  }

  Future<void> createFile({
    required int projectId,
    required String filePath,
    required String branch,
    required String content,
    required String commitMessage,
  }) async {
    final encodedPath = Uri.encodeComponent(filePath);
    await _client.postJson(
      '/projects/$projectId/repository/files/$encodedPath',
      body: {
        'branch': branch,
        'content': content,
        'commit_message': commitMessage,
      },
    );
  }

  Future<void> updateFile({
    required int projectId,
    required String filePath,
    required String branch,
    required String content,
    required String commitMessage,
  }) async {
    final encodedPath = Uri.encodeComponent(filePath);
    await _client.putJson(
      '/projects/$projectId/repository/files/$encodedPath',
      body: {
        'branch': branch,
        'content': content,
        'commit_message': commitMessage,
      },
    );
  }

  /// Creates the file when missing, otherwise updates it.
  Future<void> upsertFile({
    required int projectId,
    required String filePath,
    required String branch,
    required String content,
    required String commitMessage,
  }) async {
    final existing = await getFile(
      projectId: projectId,
      filePath: filePath,
      ref: branch,
    );
    if (existing == null) {
      await createFile(
        projectId: projectId,
        filePath: filePath,
        branch: branch,
        content: content,
        commitMessage: commitMessage,
      );
      return;
    }
    await updateFile(
      projectId: projectId,
      filePath: filePath,
      branch: branch,
      content: content,
      commitMessage: commitMessage,
    );
  }
}
