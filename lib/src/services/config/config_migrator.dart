import '../../core/errors/app_exception.dart';
import '../../models/project_config.dart';

/// Migrates a raw configuration map between schema versions.
abstract class ConfigMigration {
  int get fromVersion;
  int get toVersion;

  /// Returns a new map migrated from [fromVersion] to [toVersion].
  Map<String, dynamic> migrate(Map<String, dynamic> data);
}

/// Applies a chain of [ConfigMigration]s up to [currentConfigSchemaVersion].
///
/// No migrations are registered yet (schema version 1). Future schema bumps
/// should add [ConfigMigration] implementations here.
class ConfigMigrator {
  ConfigMigrator({List<ConfigMigration>? migrations})
      : _migrations = List.unmodifiable(migrations ?? const []);

  final List<ConfigMigration> _migrations;

  /// Migrates [data] to the current schema version.
  Map<String, dynamic> migrateToCurrent(Map<String, dynamic> data) {
    final version = data['version'];
    if (version is! int) {
      throw const ConfigException(
        'Invalid configuration: "version" must be an integer.',
      );
    }

    if (version > currentConfigSchemaVersion) {
      throw ConfigException(
        'Configuration version $version is newer than supported '
        'version $currentConfigSchemaVersion.',
        details: 'Upgrade mobile-deploy and retry.',
      );
    }

    var current = Map<String, dynamic>.from(data);
    var currentVersion = version;

    while (currentVersion < currentConfigSchemaVersion) {
      final migration = _findMigration(currentVersion);
      if (migration == null) {
        throw ConfigException(
          'No migration registered from version $currentVersion.',
          details: 'Supported schema version is $currentConfigSchemaVersion.',
        );
      }
      current = migration.migrate(current);
      current['version'] = migration.toVersion;
      currentVersion = migration.toVersion;
    }

    return current;
  }

  ConfigMigration? _findMigration(int fromVersion) {
    for (final migration in _migrations) {
      if (migration.fromVersion == fromVersion) {
        return migration;
      }
    }
    return null;
  }
}
