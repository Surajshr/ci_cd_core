import 'dart:io';

import 'package:mobile_deploy/src/core/process/process_runner.dart';
import 'package:mobile_deploy/src/models/project_info.dart';
import 'package:mobile_deploy/src/services/project_detection_service.dart';
import 'package:mobile_deploy/src/services/project_inspection_service.dart';
import 'package:test/test.dart';

import '../helpers/fixture_path.dart';

void main() {
  final process = FakeProcessRunner({
    'git': (args, cwd) {
      final key = args.join(' ');
      if (key == 'rev-parse --is-inside-work-tree') {
        return ProcessResult(0, 0, 'true\n', '');
      }
      if (key == 'rev-parse --show-toplevel') {
        return ProcessResult(0, 0, '$cwd\n', '');
      }
      if (key == 'rev-parse --abbrev-ref HEAD') {
        return ProcessResult(0, 0, 'develop\n', '');
      }
      if (key == 'remote get-url origin') {
        return ProcessResult(
          0,
          0,
          'https://gitlab.com/acme/foodapp.git\n',
          '',
        );
      }
      if (key == 'status --porcelain') {
        return ProcessResult(0, 0, '', '');
      }
      return ProcessResult(0, 0, '', '');
    },
  });

  ProjectDetectionService serviceForFixtures() {
    return ProjectDetectionService(processRunner: process);
  }

  test('detects basic Flutter fixture', () async {
    final root = fixturePath('flutter_basic');
    final info = await serviceForFixtures().detect(directory: root);

    expect(info.isFlutterProject, isTrue);
    expect(info.flutter.name, 'foodapp');
    expect(info.android.detected, isTrue);
    expect(info.android.applicationId, 'com.example.foodapp');
    expect(info.android.hasSigningConfig, isTrue);
    expect(info.ios.detected, isTrue);
    expect(info.ios.bundleId, 'com.example.foodapp');
    expect(info.ios.schemes, contains('Runner'));
    expect(info.git.host, GitHost.gitlab);
    expect(info.cicd.hasGitlabCi, isFalse);
    expect(info.cicd.hasFastlane, isFalse);
  });

  test('detects flavors and multiple iOS schemes', () async {
    final root = fixturePath('flutter_flavors');
    final info = await serviceForFixtures().detect(directory: root);

    expect(info.flutter.name, 'flavored_app');
    expect(info.android.flavors, containsAll(['prod', 'dev']));
    expect(info.ios.schemes, containsAll(['Runner', 'Runner-Dev']));
  });

  test('detects existing CI/CD configuration', () async {
    final root = fixturePath('flutter_with_cicd');
    final info = await serviceForFixtures().detect(directory: root);

    expect(info.android.usesKotlinDsl, isTrue);
    expect(info.cicd.hasGitlabCi, isTrue);
    expect(info.cicd.hasFastlane, isTrue);
  });

  test('detectFlutterProject fails for non-Flutter directories', () async {
    final root = fixturePath('not_flutter');
    expect(
      () => serviceForFixtures().detectFlutterProject(directory: root),
      throwsA(
        isA<Object>().having(
          (error) => error.toString(),
          'message',
          contains('No Flutter project detected'),
        ),
      ),
    );
  });

  test('inspection summary matches expected shape', () async {
    final root = fixturePath('flutter_basic');
    final info = await serviceForFixtures().detect(directory: root);
    final summary = const ProjectInspectionService().summarize(info);

    expect(summary, contains('Flutter Project'));
    expect(summary, contains('Name: foodapp'));
    expect(summary, contains('Android: Detected'));
    expect(summary, contains('Package: com.example.foodapp'));
    expect(summary, contains('Bundle ID: com.example.foodapp'));
    expect(summary, contains('Repository: GitLab'));
    expect(summary, contains('GitLab CI: Not configured'));
    expect(summary, contains('Fastlane: Not configured'));
    expect(summary, contains('Mobile Deploy:'));
    expect(summary, contains('Config: Not configured'));
    expect(summary, contains('GitLab Auth:'));
  });
}
