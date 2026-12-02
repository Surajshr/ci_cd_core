import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_client.dart';
import 'package:test/test.dart';

import '../../helpers/scripted_http_client.dart';

void main() {
  test('login validates token and stores credentials securely in memory', () async {
    final store = MemoryCredentialStore();
    final httpClient = ScriptedHttpClient(
      (request) => jsonResponse({
        'id': 7,
        'username': 'alice',
        'name': 'Alice Example',
        'email': 'alice@example.com',
      }),
    );

    final auth = GitlabAuthService(
      credentialStore: store,
      clientFactory: (baseUrl, token) => GitlabClient(
        baseUrl: baseUrl,
        token: token,
        httpClient: httpClient,
      ),
    );

    final session = await auth.login(
      token: 'glpat-test-token',
      baseUrl: 'https://gitlab.com',
    );

    expect(session.user.username, 'alice');
    expect(await store.read(CredentialKeys.gitlabToken), 'glpat-test-token');
    expect(await store.read(CredentialKeys.gitlabUsername), 'alice');
    expect(await auth.isLoggedIn(), isTrue);

    await auth.logout();
    expect(await auth.isLoggedIn(), isFalse);
    expect(await store.read(CredentialKeys.gitlabToken), isNull);
  });

  test('insecure store requires explicit allow flag', () async {
    final store = InsecureFileCredentialStore(
      fileSystem: MemoryFileSystem(directories: {'/tmp'}),
      filePath: '/tmp/credentials.json',
    );
    final httpClient = ScriptedHttpClient(
      (request) => jsonResponse({
        'id': 1,
        'username': 'bob',
        'name': 'Bob',
      }),
    );
    final auth = GitlabAuthService(
      credentialStore: store,
      clientFactory: (baseUrl, token) => GitlabClient(
        baseUrl: baseUrl,
        token: token,
        httpClient: httpClient,
      ),
    );

    expect(
      () => auth.login(token: 'glpat-x', allowInsecureStorage: false),
      throwsA(isA<AuthException>()),
    );

    final session = await auth.login(
      token: 'glpat-x',
      allowInsecureStorage: true,
    );
    expect(session.storedSecurely, isFalse);
    expect(await store.read(CredentialKeys.gitlabToken), 'glpat-x');
  });
}
