import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart';

import '../../core/errors/app_exception.dart';
import '../../models/project_config.dart';

/// Parses and serializes [MobileDeployConfig].
class ConfigSerializer {
  const ConfigSerializer();

  /// Parses YAML text into a typed configuration.
  MobileDeployConfig parse(String contents) {
    final Object? loaded;
    try {
      loaded = loadYaml(contents);
    } on YamlException catch (error) {
      throw ConfigException(
        'Failed to parse mobile_deploy.yaml.',
        details: error.message,
        cause: error,
      );
    }

    if (loaded == null) {
      throw const ConfigException('mobile_deploy.yaml is empty.');
    }
    if (loaded is! YamlMap) {
      throw const ConfigException(
        'mobile_deploy.yaml must contain a YAML mapping at the root.',
      );
    }

    return fromMap(_yamlToDart(loaded) as Map<String, dynamic>);
  }

  /// Builds a typed config from a Dart map (after migration).
  MobileDeployConfig fromMap(Map<String, dynamic> map) {
    try {
      final project = _requireMap(map, 'project');
      final gitlab = _requireMap(map, 'gitlab');
      final deployment = _requireMap(map, 'deployment');
      final build = _requireMap(map, 'build');
      final ios = _requireMap(deployment, 'ios');
      final android = _requireMap(deployment, 'android');

      return MobileDeployConfig(
        version: _requireInt(map, 'version'),
        project: ProjectConfigSection(
          name: _requireString(project, 'name'),
          platform: ProjectPlatform.parse(project['platform']?.toString()),
        ),
        gitlab: GitlabConfigSection(
          projectId: _optionalInt(gitlab, 'project_id'),
          branch: _requireString(gitlab, 'branch'),
        ),
        deployment: DeploymentConfigSection(
          ios: IosDeploymentConfig(
            enabled: _requireBool(ios, 'enabled'),
            scheme: _requireString(ios, 'scheme'),
            distribution: IosDistribution.parse(ios['distribution']?.toString()),
            lane: _requireString(ios, 'lane'),
            testflightGroups: _optionalStringList(ios, 'testflight_groups'),
          ),
          android: AndroidDeploymentConfig(
            enabled: _requireBool(android, 'enabled'),
            flavor: android['flavor']?.toString(),
            distribution:
                AndroidDistribution.parse(android['distribution']?.toString()),
            lane: _requireString(android, 'lane'),
          ),
        ),
        build: BuildConfigSection(
          buildNumber: _requireString(build, 'build_number'),
        ),
      );
    } on FormatException catch (error) {
      throw ConfigException(
        'Invalid mobile_deploy.yaml schema.',
        details: error.message,
        cause: error,
      );
    }
  }

  /// Serializes [config] to canonical YAML text.
  String toYaml(MobileDeployConfig config) {
    final editor = YamlEditor('');
    editor.update([], _sanitizeForYaml(config.toJson()));
    return '${editor.toString().trimRight()}\n';
  }

  Object? _yamlToDart(Object? node) {
    if (node is YamlMap) {
      return <String, dynamic>{
        for (final entry in node.entries)
          entry.key.toString(): _yamlToDart(entry.value),
      };
    }
    if (node is YamlList) {
      return node.map(_yamlToDart).toList();
    }
    return node;
  }

  Object? _sanitizeForYaml(Object? value) {
    if (value is Map) {
      return <String, Object?>{
        for (final entry in value.entries)
          entry.key.toString(): _sanitizeForYaml(entry.value),
      };
    }
    if (value is List) {
      return value.map(_sanitizeForYaml).toList();
    }
    return value;
  }

  Map<String, dynamic> _requireMap(Map<String, dynamic> parent, String key) {
    final value = parent[key];
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    throw FormatException('Missing or invalid "$key" mapping.');
  }

  int _requireInt(Map<String, dynamic> parent, String key) {
    final value = parent[key];
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    throw FormatException('"$key" must be an integer.');
  }

  int? _optionalInt(Map<String, dynamic> parent, String key) {
    final value = parent[key];
    if (value == null) {
      return null;
    }
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    throw FormatException('"$key" must be an integer or null.');
  }

  String _requireString(Map<String, dynamic> parent, String key) {
    final value = parent[key];
    if (value is String && value.trim().isNotEmpty) {
      return value;
    }
    if (value != null && value is! String) {
      return value.toString();
    }
    throw FormatException('"$key" must be a non-empty string.');
  }

  bool _requireBool(Map<String, dynamic> parent, String key) {
    final value = parent[key];
    if (value is bool) {
      return value;
    }
    throw FormatException('"$key" must be a boolean.');
  }

  List<String> _optionalStringList(Map<String, dynamic> parent, String key) {
    final value = parent[key];
    if (value == null) {
      return const [];
    }
    if (value is String) {
      return value
          .split(',')
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .toList(growable: false);
    }
    if (value is List) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }
    throw FormatException('"$key" must be a string list or comma-separated string.');
  }
}
