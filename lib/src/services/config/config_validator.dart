import '../../models/project_config.dart';
import 'config_validation_result.dart';

/// Validates [MobileDeployConfig] and raw YAML maps for schema/security issues.
class ConfigValidator {
  const ConfigValidator();

  static const Set<String> _secretKeyFragments = {
    'token',
    'password',
    'secret',
    'private_key',
    'privatekey',
    'apikey',
    'api_key',
    'access_key',
    'client_secret',
    'keystore_password',
    'key_password',
    'auth_token',
  };

  /// Validates a typed configuration.
  ConfigValidationResult validate(MobileDeployConfig config) {
    final issues = <ConfigIssue>[];

    if (config.version < 1) {
      issues.add(
        const ConfigIssue(
          severity: ConfigIssueSeverity.error,
          path: 'version',
          message: 'Configuration version must be >= 1.',
        ),
      );
    }

    if (config.version > currentConfigSchemaVersion) {
      issues.add(
        ConfigIssue(
          severity: ConfigIssueSeverity.error,
          path: 'version',
          message:
              'Configuration version ${config.version} is newer than supported '
              'version $currentConfigSchemaVersion.',
          recommendation: 'Upgrade mobile-deploy and retry.',
        ),
      );
    }

    if (config.project.name.trim().isEmpty) {
      issues.add(
        const ConfigIssue(
          severity: ConfigIssueSeverity.error,
          path: 'project.name',
          message: 'Project name is required.',
        ),
      );
    }

    if (config.gitlab.branch.trim().isEmpty) {
      issues.add(
        const ConfigIssue(
          severity: ConfigIssueSeverity.error,
          path: 'gitlab.branch',
          message: 'GitLab branch is required.',
        ),
      );
    }

    if (config.gitlab.projectId == null) {
      issues.add(
        const ConfigIssue(
          severity: ConfigIssueSeverity.warning,
          path: 'gitlab.project_id',
          message: 'GitLab project_id is not set yet.',
          recommendation: 'Run mobile-deploy setup after authenticating.',
        ),
      );
    }

    if (config.deployment.ios.enabled &&
        config.deployment.ios.scheme.trim().isEmpty) {
      issues.add(
        const ConfigIssue(
          severity: ConfigIssueSeverity.error,
          path: 'deployment.ios.scheme',
          message: 'iOS scheme is required when iOS deployment is enabled.',
        ),
      );
    }

    if (config.build.buildNumber.trim().isEmpty) {
      issues.add(
        const ConfigIssue(
          severity: ConfigIssueSeverity.error,
          path: 'build.build_number',
          message: 'build.build_number is required.',
        ),
      );
    }

    if (!config.deployment.ios.enabled && !config.deployment.android.enabled) {
      issues.add(
        const ConfigIssue(
          severity: ConfigIssueSeverity.warning,
          path: 'deployment',
          message: 'Both iOS and Android deployments are disabled.',
        ),
      );
    }

    return ConfigValidationResult(issues);
  }

  /// Scans a raw YAML map for keys that look like secrets.
  ConfigValidationResult validateRawMap(Map<Object?, Object?> raw) {
    final issues = <ConfigIssue>[];
    _scanSecrets(raw, 'root', issues);
    return ConfigValidationResult(issues);
  }

  void _scanSecrets(
    Object? node,
    String path,
    List<ConfigIssue> issues,
  ) {
    if (node is Map) {
      for (final entry in node.entries) {
        final key = entry.key.toString();
        final childPath = path == 'root' ? key : '$path.$key';
        final normalized = key.toLowerCase().replaceAll('-', '_');
        if (_secretKeyFragments.any(normalized.contains)) {
          issues.add(
            ConfigIssue(
              severity: ConfigIssueSeverity.error,
              path: childPath,
              message:
                  'Refusing to load configuration containing possible secret key "$key".',
              recommendation:
                  'Remove secrets from mobile_deploy.yaml. Store credentials via '
                  'mobile-deploy auth / GitLab CI variables.',
            ),
          );
        }
        _scanSecrets(entry.value, childPath, issues);
      }
    } else if (node is List) {
      for (var i = 0; i < node.length; i++) {
        _scanSecrets(node[i], '$path[$i]', issues);
      }
    }
  }
}
