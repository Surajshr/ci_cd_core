import 'package:mobile_deploy/src/integrations/gitlab/gitlab_client.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_project_service.dart';
import 'package:test/test.dart';

import '../../helpers/scripted_http_client.dart';

void main() {
  test('listProjects maps GitLab payloads', () async {
    final httpClient = ScriptedHttpClient(
      (request) => jsonResponse([
        {
          'id': 10,
          'name': 'foodapp',
          'path_with_namespace': 'acme/foodapp',
          'default_branch': 'main',
          'web_url': 'https://gitlab.com/acme/foodapp',
        },
      ]),
    );

    final client = GitlabClient(
      baseUrl: 'https://gitlab.com',
      token: 'token',
      httpClient: httpClient,
    );
    final service = GitlabProjectService(client);
    final projects = await service.listProjects();

    expect(projects, hasLength(1));
    expect(projects.first.id, 10);
    expect(projects.first.pathWithNamespace, 'acme/foodapp');
    client.close();
  });
}
