import 'dart:io';

import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:mobile_deploy/src/validators/project_validators.dart';
import 'package:mobile_deploy/src/validators/validator.dart';
import 'package:test/test.dart';

void main() {
  late MemoryFileSystem fs;
  late FakeProcessRunner process;
  late ValidationService service;

  setUp(() {
    fs = MemoryFileSystem(directories: {'app'});
    process = FakeProcessRunner({
      'flutter': (args, cwd) => ProcessResult(0, 0, 'Flutter 3.47.0\n', ''),
      'dart': (args, cwd) => ProcessResult(0, 0, 'Dart 3.13.7\n', ''),
      'git': (args, cwd) => ProcessResult(0, 0, 'git version 2.45.0\n', ''),
      'fastlane': (args, cwd) => ProcessResult(1, 1, '', 'not found'),
    });
    service = ValidationService(fileSystem: fs, processRunner: process);
  });

  const project = ProjectInfo(
    rootPath: 'app',
    flutter: FlutterProjectInfo(
      detected: true,
      name: 'foodapp',
      hasFlutterDependency: true,
    ),
    android: AndroidProjectInfo(
      detected: true,
      applicationId: 'com.example.foodapp',
      hasSigningConfig: false,
    ),
    ios: IosProjectInfo(
      detected: true,
      bundleId: 'com.example.foodapp',
      schemes: ['Runner'],
    ),
    git: GitProjectInfo(
      detected: true,
      currentBranch: 'main',
      host: GitHost.gitlab,
    ),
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

  test('reports expected warnings for unsigned android and missing CI', () async {
    final store = MemoryCredentialStore();
    final report = await service.validate(
      projectRoot: 'app',
      project: project,
      config: config,
      gitlabAuthService: GitlabAuthService(credentialStore: store),
    );

    expect(report.checks, isNotEmpty);
    expect(
      report.checks.any(
        (check) =>
            check.description.contains('Android signing configuration missing'),
      ),
      isTrue,
    );
    expect(
      report.checks.any((check) => check.description.contains('GitLab CI')),
      isTrue,
    );
    expect(
      report.checks.any((check) => check.description.contains('Not authenticated')),
      isTrue,
    );
  });

  test('formatter matches doctor/validate style markers', () {
    const report = ValidationReport([
      ValidationCheck(
        validatorName: 'Flutter SDK',
        status: ValidationStatus.passed,
        severity: ValidationSeverity.info,
        description: 'Flutter SDK available',
      ),
      ValidationCheck(
        validatorName: 'Android',
        status: ValidationStatus.warning,
        severity: ValidationSeverity.warning,
        description: 'Android signing configuration missing',
        recommendation: 'Configure Android keystore and signing credentials.',
      ),
      ValidationCheck(
        validatorName: 'iOS runner',
        status: ValidationStatus.failed,
        severity: ValidationSeverity.error,
        description: 'iOS deployment requires macOS runner',
        recommendation: 'Configure a compatible GitLab runner.',
      ),
    ]);

    final text = service.format(report);
    expect(text, contains('✓ Flutter SDK available'));
    expect(text, contains('⚠ Android signing configuration missing'));
    expect(text, contains('✗ iOS deployment requires macOS runner'));
    expect(text, contains('Recommendation:'));
    expect(text, contains('Summary: 1 passed, 1 warning(s), 1 failed'));
    expect(text, contains('Next:'));
  });

  test('FlutterProjectValidator fails when not a flutter project', () async {
    const nonFlutter = ProjectInfo(
      rootPath: 'app',
      flutter: FlutterProjectInfo.absent,
      android: AndroidProjectInfo.absent,
      ios: IosProjectInfo.absent,
      git: GitProjectInfo.absent,
      cicd: CicdProjectInfo.absent,
    );
    final checks = await FlutterProjectValidator().validate(
      ValidationContext(
        projectRoot: 'app',
        fileSystem: fs,
        processRunner: process,
        project: nonFlutter,
      ),
    );
    expect(checks.single.status, ValidationStatus.failed);
  });
}
