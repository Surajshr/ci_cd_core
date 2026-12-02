import 'dart:io';

import 'package:logging/logging.dart';
import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_client.dart';
import 'package:mobile_deploy/src/validators/validator.dart';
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
    await store.write(CredentialKeys.gitlabToken, 'glpat-test');
    await store.write(CredentialKeys.gitlabBaseUrl, 'https://gitlab.com');

    httpClient = ScriptedHttpClient((request) {
      if (request.url.path.endsWith('/user')) {
        return jsonResponse({
          'id': 1,
          'username': 'alice',
          'name': 'Alice',
        });
      }
      if (request.url.path.endsWith('/pipeline') && request.method == 'POST') {
        return jsonResponse({
          'id': 11,
          'iid': 3,
          'status': 'created',
          'ref': 'main',
          'web_url': 'https://gitlab.com/acme/foodapp/-/pipelines/11',
        });
      }
      return jsonResponse({'message': 'nope'}, statusCode: 404);
    });

    auth = GitlabAuthService(
      credentialStore: store,
      clientFactory: (baseUrl, token) => GitlabClient(
        baseUrl: baseUrl,
        token: token,
        httpClient: httpClient,
      ),
    );

    tempDir = await Directory.systemTemp.createTemp('mobile_deploy_deploy_cli_');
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
    File(p.join(tempDir.path, 'fastlane', 'Fastfile')).writeAsStringSync('lane :x do\nend\n');
  });

  tearDown(() async {
    await logger.dispose();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<int> run(List<String> args) {
    final process = FakeProcessRunner({
      'git': (cmdArgs, cwd) {
        final key = cmdArgs.join(' ');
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

    return runMobileDeploy(
      args,
      terminal: terminal,
      logger: logger,
      credentialStore: store,
      gitlabAuthService: auth,
      detectionService: ProjectDetectionService(processRunner: process),
      validationService: ValidationService(
        processRunner: process,
        validators: const [_OkValidator()],
      ),
      gitlabClientProvider: () async => GitlabClient(
        baseUrl: 'https://gitlab.com',
        token: 'glpat-test',
        httpClient: httpClient,
      ),
    );
  }

  test('deploy --dry-run succeeds for android', () async {
    final code = await run([
      'deploy',
      '-C',
      tempDir.path,
      '--platform',
      'android',
      '--dry-run',
    ]);
    expect(code, ExitCodes.success);
    expect(out.toString(), contains('Would trigger pipeline'));
  });

  test('deploy --platform ios dry-run succeeds when ios enabled', () async {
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

    final code = await run([
      'deploy',
      '-C',
      tempDir.path,
      '--platform',
      'ios',
      '--dry-run',
    ]);
    expect(code, ExitCodes.success);
    expect(out.toString(), contains('Would trigger pipeline'));
    expect(out.toString(), contains('platform: ios'));
    expect(err.toString(), contains('macOS'));
  });
}

class _OkValidator implements Validator {
  const _OkValidator();

  @override
  String get name => 'ok';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    return [
      ValidationCheck.passed(validatorName: name, description: 'ok'),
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
