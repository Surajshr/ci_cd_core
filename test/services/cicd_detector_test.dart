import 'package:mobile_deploy/src/core/filesystem/app_file_system.dart';
import 'package:mobile_deploy/src/services/detection/cicd_detector.dart';
import 'package:test/test.dart';

void main() {
  test('detects GitLab CI and Fastlane', () {
    final fs = MemoryFileSystem(files: {
      'app/.gitlab-ci.yml': 'stages: [build]',
      'app/fastlane/Fastfile': 'lane :beta do\nend',
    });

    final info = CicdDetector(fs).detect('app');
    expect(info.hasGitlabCi, isTrue);
    expect(info.hasFastlane, isTrue);
    expect(info.gitlabCiPath, endsWith('.gitlab-ci.yml'));
    expect(info.fastfilePath, endsWith('Fastfile'));
  });

  test('reports missing CI/CD tooling', () {
    final fs = MemoryFileSystem(directories: {'app'});
    final info = CicdDetector(fs).detect('app');
    expect(info.hasGitlabCi, isFalse);
    expect(info.hasFastlane, isFalse);
  });
}
