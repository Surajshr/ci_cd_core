import 'package:path/path.dart' as p;

import '../core/errors/app_exception.dart';
import '../core/filesystem/app_file_system.dart';
import '../core/process/process_runner.dart';
import '../models/project_info.dart';
import 'detection/android_detector.dart';
import 'detection/cicd_detector.dart';
import 'detection/flutter_detector.dart';
import 'detection/git_detector.dart';
import 'detection/ios_detector.dart';

/// Orchestrates read-only project detection.
class ProjectDetectionService {
  ProjectDetectionService({
    AppFileSystem? fileSystem,
    ProcessRunner? processRunner,
  })  : _fs = fileSystem ?? const IoFileSystem(),
        _process = processRunner ?? const IoProcessRunner() {
    _flutterDetector = FlutterDetector(_fs);
    _androidDetector = AndroidDetector(_fs);
    _iosDetector = IosDetector(_fs);
    _gitDetector = GitDetector(_fs, _process);
    _cicdDetector = CicdDetector(_fs);
  }

  final AppFileSystem _fs;
  final ProcessRunner _process;

  late final FlutterDetector _flutterDetector;
  late final AndroidDetector _androidDetector;
  late final IosDetector _iosDetector;
  late final GitDetector _gitDetector;
  late final CicdDetector _cicdDetector;

  /// Detects project information for [directory] (defaults to CWD).
  ///
  /// Throws [ConfigException] when the path does not exist.
  Future<ProjectInfo> detect({String? directory}) async {
    final root = p.normalize(directory ?? p.current);
    if (!_fs.exists(root) || !_fs.isDirectory(root)) {
      throw ConfigException(
        'Project directory not found.',
        details: root,
      );
    }

    final flutter = _flutterDetector.detect(root);
    final android = _androidDetector.detect(root);
    final ios = _iosDetector.detect(root);
    final git = await _gitDetector.detect(root);
    final cicd = _cicdDetector.detect(root);

    return ProjectInfo(
      rootPath: root,
      flutter: flutter,
      android: android,
      ios: ios,
      git: git,
      cicd: cicd,
    );
  }

  /// Like [detect], but requires a Flutter project.
  Future<ProjectInfo> detectFlutterProject({String? directory}) async {
    final info = await detect(directory: directory);
    if (!info.isFlutterProject) {
      throw ConfigException(
        'No Flutter project detected.',
        details: 'Expected pubspec.yaml in ${info.rootPath}',
      );
    }
    return info;
  }
}
