import 'dart:io';

import 'package:logging/logging.dart';
import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_client.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../helpers/fixture_path.dart';
import '../helpers/memory_io.dart';
import '../helpers/scripted_http_client.dart';

void main() {
  late MemorySink out;
  late MemorySink err;
  late Terminal terminal;
  late AppLogger logger;
  late Directory tempDir;
  late MemoryCredentialStore store;
  late ScriptedHttpClient httpClient;
  late GitlabAuthService auth;

  setUp(() async {
    out = MemorySink();
    err = MemorySink();
    terminal = Terminal(out: out, err: err, color: false);
    logger = AppLogger(terminal: terminal, sink: out, level: Level.WARNING);
    store = MemoryCredentialStore();
    await store.write(CredentialKeys.gitlabToken, 'glpat-test-token');
    await store.write(CredentialKeys.gitlabBaseUrl, 'https://gitlab.com');
    await store.write(CredentialKeys.gitlabUsername, 'alice');

    httpClient = ScriptedHttpClient((request) {
      final path = request.url.path;
      if (path.endsWith('/user')) {
        return jsonResponse({
          'id': 1,
          'username': 'alice',
          'name': 'Alice',
        });
      }
      if (path.contains('/projects/10')) {
        return jsonResponse({
          'id': 10,
          'name': 'foodapp',
          'path_with_namespace': 'acme/foodapp',
          'default_branch': 'main',
          'web_url': 'https://gitlab.com/acme/foodapp',
        });
      }
      if (path.endsWith('/projects') || path.contains('/projects?')) {
        return jsonResponse([
          {
            'id': 10,
            'name': 'foodapp',
            'path_with_namespace': 'acme/foodapp',
            'default_branch': 'main',
            'web_url': 'https://gitlab.com/acme/foodapp',
          },
        ]);
      }
      return jsonResponse({'message': 'not found'}, statusCode: 404);
    });

    auth = GitlabAuthService(
      credentialStore: store,
      clientFactory: (baseUrl, token) => GitlabClient(
        baseUrl: baseUrl,
        token: token,
        httpClient: httpClient,
      ),
    );

    tempDir = await Directory.systemTemp.createTemp('mobile_deploy_setup_');
    await _copyFixture(fixturePath('flutter_basic'), tempDir.path);
  });

  tearDown(() async {
    await logger.dispose();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<int> run(List<String> args) {
    return runMobileDeploy(
      args,
      terminal: terminal,
      logger: logger,
      credentialStore: store,
      gitlabAuthService: auth,
      detectionService: ProjectDetectionService(
        processRunner: FakeProcessRunner({
          'git': (args, cwd) {
            final key = args.join(' ');
            if (key.contains('is-inside-work-tree')) {
              return ProcessResult(0, 0, 'true\n', '');
            }
            if (key.contains('abbrev-ref')) {
              return ProcessResult(0, 0, 'main\n', '');
            }
            if (key.contains('remote get-url')) {
              return ProcessResult(
                0,
                0,
                'https://gitlab.com/acme/foodapp.git\n',
                '',
              );
            }
            return ProcessResult(0, 0, '', '');
          },
        }),
      ),
    );
  }

  List<String> setupArgs({
    bool dryRun = false,
    bool force = false,
  }) =>
      [
        'setup',
        '-C',
        tempDir.path,
        '--no-interactive',
        '--project-id',
        '10',
        '--skip-variables',
        if (dryRun) '--dry-run',
        if (force) '--force',
      ];

  test('setup requires init first', () async {
    final code = await run(setupArgs(dryRun: true));
    expect(code, ExitCodes.config);
    expect(err.toString(), contains('mobile_deploy.yaml not found'));
  });

  test('setup requires auth', () async {
    expect(await run(['init', '-C', tempDir.path]), ExitCodes.success);
    await store.delete(CredentialKeys.gitlabToken);

    out = MemorySink();
    err = MemorySink();
    terminal = Terminal(out: out, err: err, color: false);

    final code = await run(setupArgs(dryRun: true));
    expect(code, ExitCodes.auth);
    expect(err.toString(), contains('Not authenticated'));
  });

  test('setup --dry-run previews generation after init', () async {
    expect(await run(['init', '-C', tempDir.path]), ExitCodes.success);
    out = MemorySink();
    err = MemorySink();
    terminal = Terminal(out: out, err: err, color: false);

    final code = await run(setupArgs(dryRun: true));
    expect(code, ExitCodes.success);
    expect(out.toString(), contains('would create'));
    expect(out.toString(), contains('.gitlab-ci.yml'));
    expect(out.toString(), contains('Fastfile'));
    expect(out.toString(), contains('Setup complete'));
    expect(File(p.join(tempDir.path, '.gitlab-ci.yml')).existsSync(), isFalse);
  });

  test('setup writes CI and Fastlane files and updates project_id', () async {
    expect(await run(['init', '-C', tempDir.path]), ExitCodes.success);
    final code = await run(setupArgs());
    expect(code, ExitCodes.success);
    expect(File(p.join(tempDir.path, '.gitlab-ci.yml')).existsSync(), isTrue);
    expect(
      File(p.join(tempDir.path, 'fastlane', 'Fastfile')).existsSync(),
      isTrue,
    );
    expect(
      File(p.join(tempDir.path, 'fastlane', 'Appfile')).existsSync(),
      isTrue,
    );

    final config = ConfigurationService().load(directory: tempDir.path);
    expect(config.gitlab.projectId, 10);
    expect(out.toString(), isNot(contains('glpat-test-token')));
  });
}

Future<void> _copyFixture(String source, String destination) async {
  final root = Directory(source);
  await for (final entity in root.list(recursive: true, followLinks: false)) {
    final relative = p.relative(entity.path, from: source);
    final target = p.join(destination, relative);
    if (entity is Directory) {
      await Directory(target).create(recursive: true);
    } else if (entity is File) {
      await File(target).parent.create(recursive: true);
      await entity.copy(target);
    }
  }
}
