import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_client.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_runner_service.dart';
import 'package:test/test.dart';

import '../../helpers/scripted_http_client.dart';

void main() {
  test('createProjectRunner posts to /user/runners', () async {
    final httpClient = ScriptedHttpClient((request) {
      expect(request.method, 'POST');
      expect(request.url.path, endsWith('/user/runners'));
      expect(request, isA<http.Request>());
      final body = jsonDecode((request as http.Request).body)
          as Map<String, dynamic>;
      expect(body['runner_type'], 'project_type');
      expect(body['project_id'], 3992);
      expect(body['tag_list'], ['macos', 'ios']);
      expect(body['run_untagged'], isFalse);
      return jsonResponse({
        'id': 38,
        'token': 'glrt-test-token',
        'token_expires_at': null,
      });
    });

    final client = GitlabClient(
      baseUrl: 'https://repo.ekbana.info',
      token: 'glpat-x',
      httpClient: httpClient,
    );
    final service = GitlabRunnerService(client);
    final created = await service.createProjectRunner(
      projectId: 3992,
      description: 'mobile-deploy-macos-ios',
      tags: const ['macos', 'ios'],
    );

    expect(created.id, 38);
    expect(created.token, 'glrt-test-token');
    client.close();
  });
}
