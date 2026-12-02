import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:mobile_deploy/src/generators/gitlab/gitlab_ci_generator.dart';
import 'package:test/test.dart';

void main() {
  test('renders android and ios jobs from config', () {
    final generator = GitlabCiGenerator();
    const config = MobileDeployConfig(
      version: 1,
      project: ProjectConfigSection(
        name: 'foodapp',
        platform: ProjectPlatform.flutter,
      ),
      gitlab: GitlabConfigSection(projectId: 1, branch: 'release'),
      deployment: DeploymentConfigSection(
        ios: IosDeploymentConfig(
          enabled: true,
          scheme: 'Runner',
          distribution: IosDistribution.testflight,
          lane: 'beta',
        ),
        android: AndroidDeploymentConfig(
          enabled: true,
          flavor: 'prod',
          distribution: AndroidDistribution.internal,
          lane: 'internal',
        ),
      ),
      build: BuildConfigSection(buildNumber: 'pipeline_id'),
    );

    final yaml = generator.renderContent(config);
    expect(yaml, contains('deploy_android'));
    expect(yaml, contains('deploy_ios'));
    expect(yaml, contains('release'));
    expect(yaml, contains('macos'));
    expect(yaml, contains('linux'));
    expect(yaml, contains('MATCH_GIT_URL'));
    expect(yaml, contains('GOOGLE_PLAY_JSON_KEY'));
    expect(yaml, contains('set -euo pipefail'));
    expect(yaml, isNot(contains('{{')));
  });

  test('omits disabled platform jobs', () {
    final generator = GitlabCiGenerator();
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

    final yaml = generator.renderContent(config);
    expect(yaml, contains('deploy_android'));
    expect(yaml, isNot(contains('deploy_ios:')));
  });

  test('dry-run does not write files', () async {
    final fs = MemoryFileSystem(directories: {'app'});
    final generator = GitlabCiGenerator(fileSystem: fs);
    const project = ProjectInfo(
      rootPath: 'app',
      flutter: FlutterProjectInfo(detected: true, name: 'foodapp'),
      android: AndroidProjectInfo.absent,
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
    );

    final result = await generator.generate(
      project: project,
      config: config,
      projectRoot: 'app',
      options: const GenerationOptions(dryRun: true),
    );

    expect(result.files.single.action, GenerationAction.wouldCreate);
    expect(fs.isFile('app/.gitlab-ci.yml'), isFalse);
  });
}
