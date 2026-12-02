import 'package:yaml/yaml.dart';

import '../../core/filesystem/app_file_system.dart';
import '../../models/project_info.dart';

/// Detects Flutter project metadata from `pubspec.yaml`.
class FlutterDetector {
  const FlutterDetector(this._fs);

  final AppFileSystem _fs;

  FlutterProjectInfo detect(String projectRoot) {
    final pubspecPath = _fs.join(projectRoot, 'pubspec.yaml');
    if (!_fs.isFile(pubspecPath)) {
      return FlutterProjectInfo.absent;
    }

    final contents = _fs.readAsString(pubspecPath);
    if (contents == null) {
      return FlutterProjectInfo.absent;
    }

    try {
      final yaml = loadYaml(contents);
      if (yaml is! YamlMap) {
        return FlutterProjectInfo(
          detected: true,
          pubspecPath: pubspecPath,
        );
      }

      final name = yaml['name']?.toString();
      final environment = yaml['environment'];
      String? sdkConstraint;
      if (environment is YamlMap) {
        sdkConstraint = environment['sdk']?.toString();
      }

      final hasFlutter = _hasFlutterDependency(yaml['dependencies']) ||
          _hasFlutterDependency(yaml['dev_dependencies']);

      return FlutterProjectInfo(
        detected: true,
        name: name,
        sdkConstraint: sdkConstraint,
        hasFlutterDependency: hasFlutter,
        pubspecPath: pubspecPath,
      );
    } on Object {
      return FlutterProjectInfo(
        detected: true,
        pubspecPath: pubspecPath,
      );
    }
  }

  bool _hasFlutterDependency(Object? node) {
    if (node is! YamlMap) {
      return false;
    }
    return node.containsKey('flutter');
  }
}
