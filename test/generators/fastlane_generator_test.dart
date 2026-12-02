import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:mobile_deploy/src/generators/fastlane/fastlane_generator.dart';
import 'package:test/test.dart';

void main() {
  test('renders Fastfile without embedding secrets', () {
    final generator = FastlaneGenerator();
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
          testflightGroups: ['Internal Testers', 'QA'],
        ),
        android: AndroidDeploymentConfig(
          enabled: true,
          flavor: 'prod',
          distribution: AndroidDistribution.beta,
          lane: 'beta',
        ),
      ),
      build: BuildConfigSection(buildNumber: 'pipeline_id'),
    );

    final fastfile = generator.renderFastfile(config);
    expect(fastfile, contains('lane :beta'));
    expect(fastfile, contains('Scheme: Runner'));
    expect(fastfile, contains('GOOGLE_PLAY_JSON_KEY'));
    expect(fastfile, contains('ANDROID_PLAY_TRACK'));
    expect(fastfile, contains('"beta"'));
    expect(fastfile, contains('prodRelease'));
    expect(fastfile, contains('app_store_connect_api_key'));
    expect(fastfile, contains('MATCH_GIT_URL'));
    expect(fastfile, contains('upload_to_testflight'));
    expect(fastfile, contains('"Internal Testers"'));
    expect(fastfile, contains('"QA"'));
    expect(fastfile, contains('flutter", "build", "ipa'));
    expect(fastfile, isNot(contains('storePassword=')));
    expect(fastfile, isNot(contains('{{')));
  });

  test('omits TestFlight groups when none configured', () {
    final generator = FastlaneGenerator();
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
          distribution: AndroidDistribution.production,
          lane: 'production',
        ),
      ),
      build: BuildConfigSection(buildNumber: 'pipeline_id'),
    );

    final fastfile = generator.renderFastfile(config);
    expect(fastfile, contains('groups = nil'));
    expect(fastfile, contains('"production"'));
  });

  test('writes Gemfile.example', () async {
    final fs = MemoryFileSystem(directories: {'app'});
    final generator = FastlaneGenerator(fileSystem: fs);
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

    await generator.generate(
      project: project,
      config: config,
      projectRoot: 'app',
    );
    expect(fs.isFile('app/Gemfile.example'), isTrue);
    expect(fs.readAsString('app/Gemfile.example'), contains('fastlane'));
  });

  test('writes Fastlane files and skips existing without force', () async {
    final fs = MemoryFileSystem(directories: {'app'});
    final generator = FastlaneGenerator(fileSystem: fs);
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

    final first = await generator.generate(
      project: project,
      config: config,
      projectRoot: 'app',
    );
    expect(first.files.every((f) => f.action == GenerationAction.created), isTrue);

    final second = await generator.generate(
      project: project,
      config: config,
      projectRoot: 'app',
    );
    expect(
      second.files.every((f) => f.action == GenerationAction.unchanged),
      isTrue,
    );
  });
}
