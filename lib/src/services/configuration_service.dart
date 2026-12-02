import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../core/errors/app_exception.dart';
import '../core/filesystem/app_file_system.dart';
import '../models/project_config.dart';
import '../models/project_info.dart';
import 'config/config_migrator.dart';
import 'config/config_serializer.dart';
import 'config/config_validation_result.dart';
import 'config/config_validator.dart';

/// Result of initializing a Mobile Deploy configuration file.
class InitConfigResult {
  const InitConfigResult({
    required this.config,
    required this.path,
    required this.created,
    required this.validation,
  });

  final MobileDeployConfig config;
  final String path;
  final bool created;
  final ConfigValidationResult validation;
}

/// Loads, validates, migrates, and persists `mobile_deploy.yaml`.
class ConfigurationService {
  ConfigurationService({
    AppFileSystem? fileSystem,
    ConfigSerializer? serializer,
    ConfigValidator? validator,
    ConfigMigrator? migrator,
  })  : _fs = fileSystem ?? const IoFileSystem(),
        _serializer = serializer ?? const ConfigSerializer(),
        _validator = validator ?? const ConfigValidator(),
        _migrator = migrator ?? ConfigMigrator();

  final AppFileSystem _fs;
  final ConfigSerializer _serializer;
  final ConfigValidator _validator;
  final ConfigMigrator _migrator;

  /// Resolves the configuration file path for [directory].
  String configPath({String? directory}) {
    final root = p.normalize(directory ?? p.current);
    return _fs.join(root, mobileDeployConfigFileName);
  }

  /// Whether a configuration file exists.
  bool exists({String? directory}) => _fs.isFile(configPath(directory: directory));

  /// Loads and validates configuration, applying migrations when needed.
  MobileDeployConfig load({String? directory}) {
    final path = configPath(directory: directory);
    final contents = _fs.readAsString(path);
    if (contents == null) {
      throw ConfigException(
        'Configuration file not found.',
        details: path,
      );
    }
    return parseContents(contents);
  }

  /// Loads configuration when present; otherwise returns `null`.
  MobileDeployConfig? tryLoad({String? directory}) {
    if (!exists(directory: directory)) {
      return null;
    }
    return load(directory: directory);
  }

  /// Parses YAML [contents] into a typed, migrated configuration.
  MobileDeployConfig parseContents(String contents) {
    final rawNode = loadYaml(contents);
    if (rawNode is! YamlMap) {
      throw const ConfigException(
        'mobile_deploy.yaml must contain a YAML mapping at the root.',
      );
    }

    final rawMap = <String, dynamic>{
      for (final entry in rawNode.entries)
        entry.key.toString(): _yamlToDart(entry.value),
    };

    final secretIssues = _validator.validateRawMap(rawMap);
    if (!secretIssues.isValid) {
      final first = secretIssues.errors.first;
      throw ConfigException(
        first.message,
        details: first.recommendation,
      );
    }

    final migrated = _migrator.migrateToCurrent(rawMap);
    final config = _serializer.fromMap(migrated);
    final validation = _validator.validate(config);
    if (!validation.isValid) {
      throw ConfigException(
        'Invalid mobile_deploy.yaml.',
        details: validation.errors.map((e) => e.message).join('\n'),
      );
    }
    return config;
  }

  /// Validates a typed configuration without IO.
  ConfigValidationResult validate(MobileDeployConfig config) =>
      _validator.validate(config);

  /// Serializes and writes [config], optionally creating a backup first.
  void save(
    MobileDeployConfig config, {
    String? directory,
    bool backup = true,
  }) {
    final path = configPath(directory: directory);
    final validation = validate(config);
    if (!validation.isValid) {
      throw ConfigException(
        'Refusing to save invalid configuration.',
        details: validation.errors.map((e) => e.message).join('\n'),
      );
    }

    if (backup && _fs.isFile(path)) {
      final stamp = DateTime.now().toUtc().toIso8601String().replaceAll(':', '');
      _fs.copyFile(path, '$path.bak.$stamp');
    }

    _fs.writeAsString(path, _serializer.toYaml(config));
  }

  /// Creates a default configuration from [info] and writes it.
  InitConfigResult initializeFromProject(
    ProjectInfo info, {
    String? directory,
    bool force = false,
  }) {
    final path = configPath(directory: directory ?? info.rootPath);
    if (_fs.isFile(path) && !force) {
      throw ConfigException(
        'Configuration already exists.',
        details: 'Use --force to overwrite: $path',
      );
    }

    final config = MobileDeployConfig.fromProjectInfo(info);
    final validation = validate(config);
    // Warnings are allowed on init (e.g. missing GitLab project id).
    if (!validation.isValid) {
      throw ConfigException(
        'Generated configuration is invalid.',
        details: validation.errors.map((e) => e.message).join('\n'),
      );
    }

    _fs.writeAsString(path, _serializer.toYaml(config));
    return InitConfigResult(
      config: config,
      path: path,
      created: true,
      validation: validation,
    );
  }

  /// Returns YAML text for [config] (useful for dry-run / tests).
  String encode(MobileDeployConfig config) => _serializer.toYaml(config);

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
}
