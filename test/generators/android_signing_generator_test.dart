import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:mobile_deploy/src/generators/android/android_signing_generator.dart';
import 'package:test/test.dart';

void main() {
  const project = ProjectInfo(
    rootPath: 'app',
    flutter: FlutterProjectInfo(detected: true, name: 'foodapp'),
    android: AndroidProjectInfo(
      detected: true,
      applicationId: 'com.example.foodapp',
      usesKotlinDsl: false,
      gradlePath: 'app/android/app/build.gradle',
    ),
    ios: IosProjectInfo.absent,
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
  );

  test('writes example signing files without secrets', () async {
    final fs = MemoryFileSystem(directories: {'app', 'app/android/app'});
    final generator = AndroidSigningGenerator(fileSystem: fs);

    final result = await generator.generate(
      project: project,
      config: config,
      projectRoot: 'app',
    );

    expect(result.files, hasLength(2));
    expect(fs.isFile('app/android/key.properties.example'), isTrue);
    expect(
      fs.isFile('app/android/app/signing_config.gradle.example'),
      isTrue,
    );
    final example = fs.readAsString('app/android/key.properties.example')!;
    expect(example, contains('ANDROID_KEYSTORE'));
    expect(example, contains('REPLACE_ME'));
    expect(example, isNot(contains('super-secret')));
  });

  test('skips when android deployment disabled', () async {
    final fs = MemoryFileSystem(directories: {'app'});
    final generator = AndroidSigningGenerator(fileSystem: fs);
    final disabled = config.copyWith(
      deployment: const DeploymentConfigSection(
        ios: IosDeploymentConfig(
          enabled: false,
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
    );

    final result = await generator.generate(
      project: project,
      config: disabled,
      projectRoot: 'app',
    );
    expect(result.files, isEmpty);
  });
}
