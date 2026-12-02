import 'dart:io';

import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:mobile_deploy/src/services/config/config_migrator.dart';
import 'package:test/test.dart';

import '../helpers/fixture_path.dart';

void main() {
  late MemoryFileSystem fs;
  late ConfigurationService service;

  setUp(() {
    fs = MemoryFileSystem(directories: {'app'});
    service = ConfigurationService(fileSystem: fs);
  });

  test('round-trips a valid configuration', () {
    const yaml = '''
version: 1
project:
  name: foodapp
  platform: flutter
gitlab:
  project_id: 12345
  branch: release
deployment:
  ios:
    enabled: true
    scheme: Runner
    distribution: testflight
    lane: beta
    testflight_groups:
      - Internal Testers
  android:
    enabled: true
    flavor: prod
    distribution: alpha
    lane: alpha
build:
  build_number: pipeline_id
''';
    fs.writeAsString('app/mobile_deploy.yaml', yaml);

    final loaded = service.load(directory: 'app');
    expect(loaded.project.name, 'foodapp');
    expect(loaded.gitlab.projectId, 12345);
    expect(loaded.deployment.android.flavor, 'prod');
    expect(loaded.deployment.android.distribution, AndroidDistribution.alpha);
    expect(loaded.deployment.ios.distribution, IosDistribution.testflight);
    expect(loaded.deployment.ios.testflightGroups, ['Internal Testers']);

    service.save(loaded, directory: 'app', backup: false);
    final again = service.load(directory: 'app');
    expect(again.project.name, 'foodapp');
    expect(again.gitlab.branch, 'release');
  });

  test('rejects configuration files containing secrets', () {
    fs.writeAsString(
      'app/mobile_deploy.yaml',
      '''
version: 1
project:
  name: foodapp
  platform: flutter
gitlab:
  branch: main
  access_token: super-secret
deployment:
  ios:
    enabled: false
    scheme: Runner
    distribution: testflight
    lane: beta
  android:
    enabled: true
    distribution: internal
    lane: internal
build:
  build_number: pipeline_id
''',
    );

    expect(
      () => service.load(directory: 'app'),
      throwsA(isA<ConfigException>()),
    );
  });

  test('initializeFromProject writes defaults from ProjectInfo', () {
    const info = ProjectInfo(
      rootPath: 'app',
      flutter: FlutterProjectInfo(
        detected: true,
        name: 'foodapp',
        hasFlutterDependency: true,
      ),
      android: AndroidProjectInfo(
        detected: true,
        applicationId: 'com.example.foodapp',
        flavors: ['prod', 'dev'],
      ),
      ios: IosProjectInfo(
        detected: true,
        bundleId: 'com.example.foodapp',
        schemes: ['Runner', 'Runner-Dev'],
      ),
      git: GitProjectInfo(
        detected: true,
        currentBranch: 'develop',
        host: GitHost.gitlab,
      ),
      cicd: CicdProjectInfo.absent,
    );

    final result = service.initializeFromProject(info);
    expect(result.created, isTrue);
    expect(fs.isFile('app/mobile_deploy.yaml'), isTrue);

    final loaded = service.load(directory: 'app');
    expect(loaded.project.name, 'foodapp');
    expect(loaded.gitlab.branch, 'develop');
    expect(loaded.gitlab.projectId, isNull);
    expect(loaded.deployment.android.flavor, 'prod');
    expect(loaded.deployment.ios.scheme, 'Runner');
    expect(result.validation.warnings, isNotEmpty);
  });

  test('initializeFromProject refuses overwrite without force', () {
    fs.writeAsString('app/mobile_deploy.yaml', 'version: 1\n');
    const info = ProjectInfo(
      rootPath: 'app',
      flutter: FlutterProjectInfo(detected: true, name: 'foodapp'),
      android: AndroidProjectInfo.absent,
      ios: IosProjectInfo.absent,
      git: GitProjectInfo.absent,
      cicd: CicdProjectInfo.absent,
    );

    expect(
      () => service.initializeFromProject(info),
      throwsA(isA<ConfigException>()),
    );
  });

  test('migrator architecture upgrades registered versions', () {
    final migrator = ConfigMigrator(migrations: [_BumpMigration()]);
    final upgraded = migrator.migrateToCurrent({
      'version': 0,
      'project': {'name': 'x', 'platform': 'flutter'},
    });
    expect(upgraded['version'], currentConfigSchemaVersion);
    expect(upgraded['migrated'], isTrue);
  });

  test('parses fixture valid_mobile_deploy.yaml from disk', () {
    final path = fixturePath('config/valid_mobile_deploy.yaml');
    final contents = File(path).readAsStringSync();
    final config = ConfigurationService().parseContents(contents);

    expect(config.project.name, 'foodapp');
    expect(config.gitlab.projectId, 12345);
    expect(config.deployment.android.flavor, 'prod');
  });

  test('rejects fixture secret_mobile_deploy.yaml', () {
    final path = fixturePath('config/secret_mobile_deploy.yaml');
    final contents = File(path).readAsStringSync();

    expect(
      () => ConfigurationService().parseContents(contents),
      throwsA(isA<ConfigException>()),
    );
  });
}

class _BumpMigration implements ConfigMigration {
  @override
  int get fromVersion => 0;

  @override
  int get toVersion => currentConfigSchemaVersion;

  @override
  Map<String, dynamic> migrate(Map<String, dynamic> data) {
    return {
      ...data,
      'migrated': true,
      'gitlab': {'branch': 'main'},
      'deployment': {
        'ios': {
          'enabled': false,
          'scheme': 'Runner',
          'distribution': 'testflight',
          'lane': 'beta',
        },
        'android': {
          'enabled': false,
          'distribution': 'internal',
          'lane': 'internal',
        },
      },
      'build': {'build_number': 'pipeline_id'},
    };
  }
}
