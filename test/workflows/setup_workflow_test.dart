import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_client.dart';
import 'package:mobile_deploy/src/integrations/gitlab/gitlab_models/gitlab_variable.dart';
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
      final method = request.method;

      if (path.endsWith('/user')) {
        return jsonResponse({
          'id': 7,
          'username': 'bob',
          'name': 'Bob',
        });
      }
      if (RegExp(r'/projects/42$').hasMatch(path)) {
        return jsonResponse({
          'id': 42,
          'name': 'foodapp',
          'path_with_namespace': 'acme/foodapp',
          'default_branch': 'main',
        });
      }
      if (path.contains('/variables/') && method == 'GET') {
        return jsonResponse({'message': '404'}, statusCode: 404);
      }
      if (path.endsWith('/variables') && method == 'POST') {
        return jsonResponse({
          'key': 'GOOGLE_PLAY_JSON_KEY',
          'variable_type': 'file',
          'protected': true,
          'masked': false,
          'environment_scope': '*',
        });
      }
      return jsonResponse(
        {'message': 'unexpected ${request.method} $path'},
        statusCode: 500,
      );
    });

    tempDir = await Directory.systemTemp.createTemp('mobile_deploy_wf_');
    await _copyFixture(fixturePath('flutter_basic'), tempDir.path);
    ConfigurationService().save(
      MobileDeployConfig.fromProjectInfo(
        ProjectInfo(
          rootPath: tempDir.path,
          flutter: const FlutterProjectInfo(
            detected: true,
            name: 'foodapp',
            hasFlutterDependency: true,
          ),
          android: const AndroidProjectInfo(
            detected: true,
            applicationId: 'com.example.foodapp',
            hasSigningConfig: false,
          ),
          ios: const IosProjectInfo(detected: false),
          git: const GitProjectInfo(
            detected: true,
            currentBranch: 'main',
            host: GitHost.gitlab,
          ),
          cicd: CicdProjectInfo.absent,
        ),
      ),
      directory: tempDir.path,
    );
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  SetupWorkflow buildWorkflow() {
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
        if (args.isNotEmpty && (args.first == 'add' || args.first == 'commit')) {
          return ProcessResult(0, 0, '', '');
        }
        return ProcessResult(0, 0, '', '');
      },
    });

    return SetupWorkflow(
      terminal: terminal,
      detectionService: ProjectDetectionService(processRunner: process),
      configurationService: ConfigurationService(),
      generationService: GenerationService(),
      validationService: ValidationService(processRunner: process),
      gitlabAuthService: auth,
      processRunner: process,
      clientProvider: () async => GitlabClient(
        baseUrl: 'https://gitlab.com',
        token: 'glpat-secret',
        httpClient: httpClient,
      ),
    );
  }

  test('non-interactive dry-run selects project and skips writes', () async {
    final result = await buildWorkflow().run(
      SetupOptions(
        directory: tempDir.path,
        dryRun: true,
        interactive: false,
        projectId: 42,
        skipVariables: true,
      ),
    );

    expect(result.dryRun, isTrue);
    expect(result.config.gitlab.projectId, 42);
    expect(result.projectPath, 'acme/foodapp');
    expect(result.steps, contains('Selected GitLab project acme/foodapp'));
    expect(File(p.join(tempDir.path, '.gitlab-ci.yml')).existsSync(), isFalse);
    expect(out.toString(), isNot(contains('glpat-secret')));
  });

  test('provisions file variable from android key path', () async {
    final keyFile = File(p.join(tempDir.path, 'play.json'))
      ..writeAsStringSync('{"type":"service_account"}');

    final result = await buildWorkflow().run(
      SetupOptions(
        directory: tempDir.path,
        interactive: false,
        projectId: 42,
        force: true,
        androidKeyPath: keyFile.path,
      ),
    );

    expect(result.variableResults, isNotEmpty);
    expect(result.variableResults.first.key, 'GOOGLE_PLAY_JSON_KEY');
    expect(
      result.variableResults.first.action,
      VariableProvisionAction.created,
    );
    expect(
      httpClient.requests.any(
        (http.BaseRequest r) =>
            r.method == 'POST' && r.url.path.contains('/variables'),
      ),
      isTrue,
    );
    expect(out.toString(), isNot(contains('service_account')));
    expect(out.toString(), isNot(contains('glpat-secret')));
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
