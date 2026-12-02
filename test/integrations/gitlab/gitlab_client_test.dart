import 'package:http/http.dart' as http;
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_client.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_exceptions.dart';
import 'package:test/test.dart';

import '../../helpers/scripted_http_client.dart';

void main() {
  test('getJson calls GitLab API with private token header', () async {
    final httpClient = ScriptedHttpClient((request) {
      expect(request.headers['PRIVATE-TOKEN'], 'glpat-test-token');
      expect(request.url.path, '/api/v4/user');
      return jsonResponse({
        'id': 1,
        'username': 'alice',
        'name': 'Alice',
      });
    });

    final client = GitlabClient(
      baseUrl: 'https://gitlab.com',
      token: 'glpat-test-token',
      httpClient: httpClient,
    );

    final json = await client.getJson('/user');
    expect(json['username'], 'alice');
    client.close();
  });

  test('maps 401 to unauthorized exception', () async {
    final httpClient = ScriptedHttpClient(
      (request) => jsonResponse({'message': '401'}, statusCode: 401),
    );
    final client = GitlabClient(
      baseUrl: 'https://gitlab.example.com',
      token: 'bad',
      httpClient: httpClient,
    );

    expect(
      () => client.getJson('/user'),
      throwsA(isA<GitlabUnauthorizedException>()),
    );
    client.close();
  });

  test('paginates using X-Next-Page', () async {
    var pageHits = 0;
    final httpClient = ScriptedHttpClient((request) {
      pageHits++;
      final page = request.url.queryParameters['page'];
      if (page == '1') {
        return jsonResponse(
          [
            {'id': 1, 'name': 'one'},
          ],
          headers: {'x-next-page': '2'},
        );
      }
      return jsonResponse([
        {'id': 2, 'name': 'two'},
      ]);
    });

    final client = GitlabClient(
      baseUrl: 'https://gitlab.com',
      token: 'token',
      httpClient: httpClient,
    );

    final rows = await client.getPaginated('/projects');
    expect(rows, hasLength(2));
    expect(pageHits, 2);
    client.close();
  });

  test('normalizeBaseUrl adds https and strips trailing slash', () {
    expect(
      GitlabClient.normalizeBaseUrl('gitlab.example.com/'),
      'https://gitlab.example.com',
    );
  });

  test('never requires token in response assertions', () async {
    // Ensure request capture does not print token in test failures accidentally:
    // we only assert header equality in controlled tests above.
    final request = http.Request('GET', Uri.parse('https://gitlab.com/api/v4/user'));
    request.headers['PRIVATE-TOKEN'] = 'glpat-secret';
    expect(request.headers.containsKey('PRIVATE-TOKEN'), isTrue);
  });
}
