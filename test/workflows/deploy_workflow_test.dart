import 'dart:io';

import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_client.dart';
import 'package:mobile_deploy/src/validators/validator.dart';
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

    var pipelinePolls = 0;
    httpClient = ScriptedHttpClient((request) {
      final path = request.url.path;
      if (path.endsWith('/user')) {
        return jsonResponse({
          'id': 1,
          'username': 'alice',
          'name': 'Alice',
        });
      }
      if (path.endsWith('/pipeline') && request.method == 'POST') {
        return jsonResponse({
          'id': 99,
          'iid': 7,
          'status': 'created',
          'ref': 'main',
          'web_url': 'https://gitlab.com/acme/foodapp/-/pipelines/99',
          'sha': 'abc',
        });
      }
      if (path.contains('/pipelines/99') && request.method == 'GET') {
        pipelinePolls++;
        return jsonResponse({
          'id': 99,
          'iid': 7,
          'status': pipelinePolls < 2 ? 'running' : 'success',
          'ref': 'main',
          'web_url': 'https://gitlab.com/acme/foodapp/-/pipelines/99',
        });
      }
      return jsonResponse({'message': 'unexpected'}, statusCode: 500);
    });

    tempDir = await Directory.systemTemp.createTemp('mobile_deploy_deploy_');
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

    File(p.join(tempDir.path, '.gitlab-ci.yml')).writeAsStringSync('stages: []\n');
    Directory(p.join(tempDir.path, 'fastlane')).createSync();
    File(p.join(tempDir.path, 'fastlane', 'Fastfile'))
        .writeAsStringSync('platform :android do\nend\n');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  DeployWorkflow buildWorkflow() {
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

    return DeployWorkflow(
      terminal: terminal,
      detectionService: ProjectDetectionService(processRunner: process),
      configurationService: ConfigurationService(),
      validationService: ValidationService(
        processRunner: process,
        validators: [
          _PassingValidator('ready'),
        ],
      ),
      gitlabAuthService: auth,
      sleeper: (_) async {},
      clientProvider: () async => GitlabClient(
        baseUrl: 'https://gitlab.com',
        token: 'glpat-secret',
        httpClient: httpClient,
      ),
    );
  }

  test('dry-run does not trigger pipeline', () async {
    final result = await buildWorkflow().run(
      DeployOptions(
        directory: tempDir.path,
        dryRun: true,
        platform: DeployPlatform.android,
      ),
    );
    expect(result.dryRun, isTrue);
    expect(result.pipeline, isNull);
    expect(out.toString(), contains('Would trigger pipeline'));
    expect(out.toString(), isNot(contains('glpat-secret')));
    expect(
      httpClient.requests.any((r) => r.url.path.endsWith('/pipeline')),
      isFalse,
    );
  });

  test('triggers android pipeline', () async {
    final result = await buildWorkflow().run(
      DeployOptions(
        directory: tempDir.path,
        platform: DeployPlatform.android,
      ),
    );
    expect(result.dryRun, isFalse);
    expect(result.pipeline?.iid, 7);
    expect(result.pipeline?.webUrl, contains('/pipelines/99'));
    expect(out.toString(), isNot(contains('glpat-secret')));
  });

  test('wait polls until pipeline succeeds', () async {
    final result = await buildWorkflow().run(
      DeployOptions(
        directory: tempDir.path,
        platform: DeployPlatform.android,
        wait: true,
        waitTimeout: const Duration(seconds: 30),
        pollInterval: const Duration(milliseconds: 1),
      ),
    );
    expect(result.waited, isTrue);
    expect(result.timedOut, isFalse);
    expect(result.pipelineSucceeded, isTrue);
    expect(result.pipeline?.status, 'success');
    expect(out.toString(), contains('succeeded'));
  });

  test('ios dry-run when ios enabled', () async {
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
            enabled: true,
            scheme: 'Runner',
            distribution: IosDistribution.testflight,
            lane: 'beta',
          ),
          android: AndroidDeploymentConfig(
            enabled: false,
            flavor: null,
            distribution: AndroidDistribution.internal,
            lane: 'internal',
          ),
        ),
        build: BuildConfigSection(buildNumber: 'pipeline_id'),
      ),
      directory: tempDir.path,
    );

    out = MemorySink();
    err = MemorySink();
    terminal = Terminal(out: out, err: err, color: false);

    final result = await buildWorkflow().run(
      DeployOptions(
        directory: tempDir.path,
        dryRun: true,
        platform: DeployPlatform.ios,
      ),
    );
    expect(result.platform, DeployPlatform.ios);
    expect(result.dryRun, isTrue);
    expect(out.toString(), contains('platform: ios'));
    expect(err.toString(), contains('macOS'));
  });

  test('all platform dry-run when both enabled', () async {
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
            enabled: true,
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

    out = MemorySink();
    err = MemorySink();
    terminal = Terminal(out: out, err: err, color: false);

    final result = await buildWorkflow().run(
      DeployOptions(
        directory: tempDir.path,
        dryRun: true,
        platform: DeployPlatform.all,
      ),
    );
    expect(result.platform, DeployPlatform.all);
    expect(out.toString(), contains('platform: all'));
  });
}

class _PassingValidator implements Validator {
  _PassingValidator(this.name);

  @override
  final String name;

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    return [
      ValidationCheck.passed(
        validatorName: name,
        description: 'ok',
      ),
    ];
  }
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
