import 'dart:io';

import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_client.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../helpers/fixture_path.dart';
import '../helpers/memory_io.dart';
import '../helpers/scripted_http_client.dart';

void main() {
  late Directory tempDir;
  late MemorySink out;
  late MemorySink err;
  late Terminal terminal;
  late MemoryCredentialStore store;
  late ScriptedHttpClient httpClient;

  setUp(() async {
    out = MemorySink();
    err = MemorySink();
    terminal = Terminal(out: out, err: err, color: false);
    store = MemoryCredentialStore();
    await store.write(CredentialKeys.gitlabToken, 'glpat-secret');
    await store.write(CredentialKeys.gitlabBaseUrl, 'https://gitlab.com');

    httpClient = ScriptedHttpClient((request) {
      final path = request.url.path;
      if (path.endsWith('/user')) {
        return jsonResponse({
          'id': 1,
          'username': 'alice',
          'name': 'Alice',
        });
      }
      if (path.endsWith('/pipelines') && request.method == 'GET') {
        return jsonResponse([
          {
            'id': 10,
            'iid': 3,
            'status': 'failed',
            'ref': 'main',
            'web_url': 'https://gitlab.com/acme/foodapp/-/pipelines/10',
          },
        ]);
      }
      if (path.endsWith('/pipelines/10/retry') && request.method == 'POST') {
        return jsonResponse({
          'id': 11,
          'iid': 4,
          'status': 'pending',
          'ref': 'main',
          'web_url': 'https://gitlab.com/acme/foodapp/-/pipelines/11',
        });
      }
      if (path.endsWith('/pipelines/10/cancel') && request.method == 'POST') {
        return jsonResponse({
          'id': 10,
          'iid': 3,
          'status': 'canceled',
          'ref': 'main',
        });
      }
      return jsonResponse({'message': 'unexpected'}, statusCode: 500);
    });

    tempDir = await Directory.systemTemp.createTemp('mobile_deploy_rollback_');
    await _copyFixture(fixturePath('flutter_basic'), tempDir.path);
    ConfigurationService().save(
      const MobileDeployConfig(
        version: 1,
        project: ProjectConfigSection(
          name: 'foodapp',
          platform: ProjectPlatform.flutter,
        ),
        gitlab: GitlabConfigSection(projectId: 42, branch: 'main'),
        deployment: DeploymentConfigSection(
          ios: IosDeploymentConfig(
            enabled: false,
            scheme: 'Runner',
            distribution: IosDistribution.testflight,
            lane: 'beta',
          ),
          android: AndroidDeploymentConfig(
            enabled: true,
            flavor: null,
            distribution: AndroidDistribution.internal,
            lane: 'internal',
          ),
        ),
        build: BuildConfigSection(buildNumber: 'pipeline_id'),
      ),
      directory: tempDir.path,
    );
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  RollbackWorkflow buildWorkflow() {
    final auth = GitlabAuthService(
      credentialStore: store,
      clientFactory: (baseUrl, token) => GitlabClient(
        baseUrl: baseUrl,
        token: token,
        httpClient: httpClient,
      ),
    );
    final process = FakeProcessRunner({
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
    });

    return RollbackWorkflow(
      terminal: terminal,
      detectionService: ProjectDetectionService(processRunner: process),
      configurationService: ConfigurationService(),
      gitlabAuthService: auth,
      clientProvider: () async => GitlabClient(
        baseUrl: 'https://gitlab.com',
        token: 'glpat-secret',
        httpClient: httpClient,
      ),
    );
  }

  test('retries latest failed pipeline', () async {
    final result = await buildWorkflow().run(
      RollbackOptions(directory: tempDir.path),
    );
    expect(result.dryRun, isFalse);
    expect(result.action, 'retry');
    expect(result.pipeline?.iid, 4);
    expect(result.steps, contains('Retried pipeline #4'));
    expect(err.toString(), contains('does not demote'));
  });

  test('dry-run does not retry', () async {
    final result = await buildWorkflow().run(
      RollbackOptions(directory: tempDir.path, dryRun: true),
    );
    expect(result.dryRun, isTrue);
    expect(result.pipeline?.id, 10);
    expect(
      httpClient.requests.any((r) => r.url.path.endsWith('/retry')),
      isFalse,
    );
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
