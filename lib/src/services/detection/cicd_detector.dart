import '../../core/filesystem/app_file_system.dart';
import '../../models/project_info.dart';

/// Detects existing GitLab CI and Fastlane configuration.
class CicdDetector {
  const CicdDetector(this._fs);

  final AppFileSystem _fs;

  CicdProjectInfo detect(String projectRoot) {
    final gitlabCiPath = _fs.join(projectRoot, '.gitlab-ci.yml');
    final hasGitlabCi = _fs.isFile(gitlabCiPath);

    final fastlaneDir = _fs.join(projectRoot, 'fastlane');
    final androidFastlane = _fs.join(projectRoot, 'android', 'fastlane');
    final iosFastlane = _fs.join(projectRoot, 'ios', 'fastlane');

    String? resolvedFastlaneDir;
    String? fastfilePath;

    for (final candidate in [fastlaneDir, androidFastlane, iosFastlane]) {
      final groovy = _fs.join(candidate, 'Fastfile');
      final ruby = _fs.join(candidate, 'Fastfile.rb');
      if (_fs.isFile(groovy)) {
        resolvedFastlaneDir = candidate;
        fastfilePath = groovy;
        break;
      }
      if (_fs.isFile(ruby)) {
        resolvedFastlaneDir = candidate;
        fastfilePath = ruby;
        break;
      }
      if (_fs.isDirectory(candidate)) {
        resolvedFastlaneDir ??= candidate;
      }
    }

    return CicdProjectInfo(
      hasGitlabCi: hasGitlabCi,
      hasFastlane: fastfilePath != null,
      gitlabCiPath: hasGitlabCi ? gitlabCiPath : null,
      fastlaneDir: resolvedFastlaneDir,
      fastfilePath: fastfilePath,
    );
  }
}
