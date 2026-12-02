import 'package:mobile_deploy/src/integrations/gitlab/gitlab_client.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_models/gitlab_variable.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_variable_service.dart';
import 'package:test/test.dart';

import '../../helpers/scripted_http_client.dart';

void main() {
  test('ensureVariable creates when missing', () async {
    final httpClient = ScriptedHttpClient((request) {
      if (request.method == 'GET') {
        return jsonResponse({'message': '404'}, statusCode: 404);
      }
      expect(request.method, 'POST');
      return jsonResponse({
        'key': 'PLAY_STORE_JSON',
        'variable_type': 'file',
        'protected': true,
        'masked': false,
        'raw': false,
        'environment_scope': '*',
      });
    });

    final client = GitlabClient(
      baseUrl: 'https://gitlab.com',
      token: 'token',
      httpClient: httpClient,
    );
    final service = GitlabVariableService(client);

    final result = await service.ensureVariable(
      42,
      const GitlabVariable(
        key: 'PLAY_STORE_JSON',
        value: '{"type":"service_account"}',
        variableType: 'file',
        protected: true,
      ),
    );

    expect(result.action, VariableProvisionAction.created);
    // Ensure we never assert on secret body contents in logs/tests by value dump.
    expect(result.key, 'PLAY_STORE_JSON');
    client.close();
  });

  test('ensureVariable is unchanged when metadata matches', () async {
    final httpClient = ScriptedHttpClient((request) {
      expect(request.method, 'GET');
      return jsonResponse({
        'key': 'FASTLANE_USER',
        'variable_type': 'env_var',
        'protected': true,
        'masked': true,
        'raw': false,
        'environment_scope': '*',
        // GitLab often omits value for masked vars.
      });
    });

    final client = GitlabClient(
      baseUrl: 'https://gitlab.com',
      token: 'token',
      httpClient: httpClient,
    );
    final service = GitlabVariableService(client);

    final result = await service.ensureVariable(
      42,
      const GitlabVariable(
        key: 'FASTLANE_USER',
        value: 'should-not-force-update',
        protected: true,
        masked: true,
      ),
    );

    expect(result.action, VariableProvisionAction.unchanged);
    client.close();
  });

  test('toSafeJson never includes value', () {
    const variable = GitlabVariable(
      key: 'SECRET',
      value: 'super-secret',
      masked: true,
    );
    expect(variable.toSafeJson().containsKey('value'), isFalse);
  });
}
