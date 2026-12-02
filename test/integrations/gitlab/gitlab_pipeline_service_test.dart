import 'package:mobile_deploy/src/integrations/gitlab/gitlab_client.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_pipeline_service.dart';
import 'package:test/test.dart';

import '../../helpers/scripted_http_client.dart';

void main() {
  test('waitForPipeline returns when status is terminal', () async {
    var polls = 0;
    final httpClient = ScriptedHttpClient((request) {
      polls++;
      final status = polls < 3 ? 'running' : 'success';
      return jsonResponse({
        'id': 99,
        'iid': 7,
        'status': status,
        'ref': 'main',
        'web_url': 'https://gitlab.com/acme/foodapp/-/pipelines/99',
      });
    });

    final client = GitlabClient(
      baseUrl: 'https://gitlab.com',
      token: 'token',
      httpClient: httpClient,
    );
    final service = GitlabPipelineService(
      client,
      sleeper: (_) async {},
    );

    final result = await service.waitForPipeline(
      projectId: 42,
      pipelineId: 99,
      timeout: const Duration(seconds: 30),
      pollInterval: const Duration(milliseconds: 1),
    );

    expect(result.timedOut, isFalse);
    expect(result.succeeded, isTrue);
    expect(result.pipeline.status, 'success');
    expect(polls, greaterThanOrEqualTo(3));
    client.close();
  });

  test('waitForPipeline times out', () async {
    final httpClient = ScriptedHttpClient(
      (request) => jsonResponse({
        'id': 99,
        'iid': 7,
        'status': 'running',
        'ref': 'main',
      }),
    );
    final client = GitlabClient(
      baseUrl: 'https://gitlab.com',
      token: 'token',
      httpClient: httpClient,
    );
    final service = GitlabPipelineService(
      client,
      sleeper: (_) async {},
    );

    final result = await service.waitForPipeline(
      projectId: 42,
      pipelineId: 99,
      timeout: Duration.zero,
      pollInterval: const Duration(milliseconds: 1),
    );

    expect(result.timedOut, isTrue);
    expect(result.succeeded, isFalse);
    client.close();
  });
}
