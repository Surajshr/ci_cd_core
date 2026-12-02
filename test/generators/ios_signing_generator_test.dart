import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:mobile_deploy/src/generators/ios/ios_signing_generator.dart';
import 'package:test/test.dart';

void main() {
  const project = ProjectInfo(
    rootPath: 'app',
    flutter: FlutterProjectInfo(detected: true, name: 'foodapp'),
    android: AndroidProjectInfo.absent,
    ios: IosProjectInfo(
      detected: true,
      bundleId: 'com.example.foodapp',
      schemes: ['Runner'],
    ),
    git: GitProjectInfo.absent,
    cicd: CicdProjectInfo.absent,
  );

  const config = MobileDeployConfig(
    version: 1,
    project: ProjectConfigSection(
      name: 'foodapp',
      platform: ProjectPlatform.flutter,
    ),
    gitlab: GitlabConfigSection(projectId: null, branch: 'main'),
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
  );

  test('writes Match/ASC example files without secrets', () async {
    final fs = MemoryFileSystem(directories: {'app', 'app/fastlane'});
    final generator = IosSigningGenerator(fileSystem: fs);

    final result = await generator.generate(
      project: project,
      config: config,
      projectRoot: 'app',
    );

    expect(result.files, hasLength(2));
    expect(fs.isFile('app/fastlane/Matchfile.example'), isTrue);
    expect(fs.isFile('app/fastlane/ios_signing_env.example'), isTrue);
    final matchfile = fs.readAsString('app/fastlane/Matchfile.example')!;
    expect(matchfile, contains('MATCH_GIT_URL'));
    expect(matchfile, contains('com.example.foodapp'));
    expect(matchfile, isNot(contains('BEGIN PRIVATE KEY')));
  });

  test('skips when ios deployment disabled', () async {
    final fs = MemoryFileSystem(directories: {'app'});
    final generator = IosSigningGenerator(fileSystem: fs);
    final disabled = config.copyWith(
      deployment: const DeploymentConfigSection(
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
    );

    final result = await generator.generate(
      project: project,
      config: disabled,
      projectRoot: 'app',
    );
    expect(result.files, isEmpty);
  });
}
