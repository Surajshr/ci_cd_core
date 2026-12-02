import 'package:logging/logging.dart';
import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_client.dart';
import 'package:test/test.dart';

import '../helpers/memory_io.dart';
import '../helpers/scripted_http_client.dart';

void main() {
  late MemorySink out;
  late MemorySink err;
  late Terminal terminal;
  late AppLogger logger;
  late MemoryCredentialStore store;

  setUp(() {
    out = MemorySink();
    err = MemorySink();
    terminal = Terminal(out: out, err: err, color: false);
    logger = AppLogger(terminal: terminal, sink: out, level: Level.WARNING);
    store = MemoryCredentialStore();
  });

  tearDown(() async {
    await logger.dispose();
  });

  test('auth login stores credentials and never prints token', () async {
    final httpClient = ScriptedHttpClient(
      (request) => jsonResponse({
        'id': 1,
        'username': 'alice',
        'name': 'Alice',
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

    final code = await runMobileDeploy(
      [
        'auth',
        'login',
        '--token',
        'glpat-should-never-appear',
        '--host',
        'https://gitlab.com',
      ],
      terminal: terminal,
      logger: logger,
      credentialStore: store,
      gitlabAuthService: auth,
    );

    expect(code, ExitCodes.success);
    expect(out.toString(), contains('Authenticated as alice'));
    expect(out.toString(), contains('stored securely'));
    expect(out.toString(), isNot(contains('glpat-should-never-appear')));
    expect(err.toString(), isNot(contains('glpat-should-never-appear')));
    expect(await store.read(CredentialKeys.gitlabToken), 'glpat-should-never-appear');
  });

  test('auth login --allow-insecure-storage uses plaintext fallback', () async {
    final insecureFs = MemoryFileSystem(directories: {'/tmp'});
    final prefer = PreferOsSecureCredentialStore(
      secure: OsSecureCredentialStore(backend: MemorySecureStorageBackend()),
      insecure: InsecureFileCredentialStore(
        fileSystem: insecureFs,
        filePath: '/tmp/credentials.json',
      ),
    );
    final httpClient = ScriptedHttpClient(
      (request) => jsonResponse({
        'id': 2,
        'username': 'bob',
        'name': 'Bob',
      }),
    );
    final auth = GitlabAuthService(
      credentialStore: prefer,
      clientFactory: (baseUrl, token) => GitlabClient(
        baseUrl: baseUrl,
        token: token,
        httpClient: httpClient,
      ),
    );

    final code = await runMobileDeploy(
      [
        'auth',
        'login',
        '--token',
        'glpat-insecure-path-token',
        '--allow-insecure-storage',
      ],
      terminal: terminal,
      logger: logger,
      credentialStore: prefer,
      gitlabAuthService: auth,
    );

    expect(code, ExitCodes.success);
    expect(err.toString(), contains('insecure'));
    expect(out.toString(), isNot(contains('glpat-insecure-path-token')));
    expect(await prefer.read(CredentialKeys.gitlabToken), 'glpat-insecure-path-token');
    expect(insecureFs.isFile('/tmp/credentials.json'), isTrue);
  });

  test('auth logout clears credentials', () async {
    await store.write(CredentialKeys.gitlabToken, 'glpat-x');
    await store.write(CredentialKeys.gitlabUsername, 'alice');

    final code = await runMobileDeploy(
      ['auth', 'logout'],
      terminal: terminal,
      logger: logger,
      credentialStore: store,
      gitlabAuthService: GitlabAuthService(credentialStore: store),
    );

    expect(code, ExitCodes.success);
    expect(await store.read(CredentialKeys.gitlabToken), isNull);
    expect(out.toString(), contains('credentials removed'));
  });
}
