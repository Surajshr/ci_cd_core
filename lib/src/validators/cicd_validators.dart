import 'validation_result.dart';
import 'validator.dart';

/// Validates presence of mobile_deploy.yaml / deployment settings.
class DeploymentConfigValidator implements Validator {
  @override
  String get name => 'Deployment configuration';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final config = context.config;
    if (config == null) {
      return [
        ValidationCheck.failed(
          validatorName: name,
          description: 'mobile_deploy.yaml not found.',
          recommendation: 'Run: mobile-deploy init',
        ),
      ];
    }

    final checks = <ValidationCheck>[
      ValidationCheck.passed(
        validatorName: name,
        description:
            'mobile_deploy.yaml loaded (schema v${config.version}).',
      ),
    ];

    if (!config.deployment.android.enabled && !config.deployment.ios.enabled) {
      checks.add(
        ValidationCheck.warning(
          validatorName: name,
          description: 'Both Android and iOS deployments are disabled.',
          recommendation: 'Enable at least one platform under deployment.',
        ),
      );
    }

    if (config.gitlab.branch.trim().isEmpty) {
      checks.add(
        ValidationCheck.failed(
          validatorName: name,
          description: 'gitlab.branch is empty.',
          recommendation: 'Set a deployment branch in mobile_deploy.yaml.',
        ),
      );
    }

    return checks;
  }
}

/// Validates GitLab CI file presence.
class GitlabCiValidator implements Validator {
  @override
  String get name => 'GitLab CI configuration';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final project = context.project;
    if (project == null) {
      return [
        ValidationCheck.skipped(
          validatorName: name,
          description: 'Project detection was not provided.',
        ),
      ];
    }
    if (project.cicd.hasGitlabCi) {
      return [
        ValidationCheck.passed(
          validatorName: name,
          description: 'GitLab CI configuration detected.',
        ),
      ];
    }
    return [
      ValidationCheck.warning(
        validatorName: name,
        description: 'GitLab CI is not configured.',
        recommendation: 'Run: mobile-deploy setup',
      ),
    ];
  }
}

/// Validates Fastlane configuration presence.
class FastlaneConfigValidator implements Validator {
  @override
  String get name => 'Fastlane configuration';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final project = context.project;
    if (project == null) {
      return [
        ValidationCheck.skipped(
          validatorName: name,
          description: 'Project detection was not provided.',
        ),
      ];
    }
    if (project.cicd.hasFastlane) {
      return [
        ValidationCheck.passed(
          validatorName: name,
          description: 'Fastlane configuration detected.',
        ),
      ];
    }
    return [
      ValidationCheck.warning(
        validatorName: name,
        description: 'Fastlane is not configured.',
        recommendation: 'Run: mobile-deploy setup',
      ),
    ];
  }
}

/// Documents runner requirements based on enabled platforms.
class RunnerRequirementsValidator implements Validator {
  @override
  String get name => 'Runner requirements';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final config = context.config;
    if (config == null) {
      return [
        ValidationCheck.skipped(
          validatorName: name,
          description: 'No mobile_deploy.yaml to evaluate runner needs.',
        ),
      ];
    }

    final checks = <ValidationCheck>[];
    if (config.deployment.android.enabled) {
      checks.add(
        ValidationCheck.warning(
          validatorName: name,
          description:
              'Android deployment requires a Linux GitLab runner with Flutter + Android SDK.',
          recommendation:
              'Register/tag a compatible Linux runner before enabling protected deploy jobs.',
        ),
      );
    }
    if (config.deployment.ios.enabled) {
      checks.add(
        ValidationCheck.warning(
          validatorName: name,
          description: 'iOS deployment requires a compatible macOS GitLab runner.',
          recommendation:
              'Configure a macOS GitLab runner with Xcode, Flutter, and Fastlane. '
              'Automatic runner discovery arrives with deeper GitLab setup checks.',
        ),
      );
    }
    if (checks.isEmpty) {
      checks.add(
        ValidationCheck.skipped(
          validatorName: name,
          description: 'No enabled platforms require runners.',
        ),
      );
    }
    return checks;
  }
}

/// Smoke-style readiness checks before `mobile-deploy deploy`.
class DeployReadinessValidator implements Validator {
  @override
  String get name => 'Deploy readiness';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final config = context.config;
    final project = context.project;
    if (config == null) {
      return [
        ValidationCheck.failed(
          validatorName: name,
          description: 'mobile_deploy.yaml missing; cannot assess deploy readiness.',
          recommendation: 'Run: mobile-deploy init && mobile-deploy setup',
        ),
      ];
    }

    final checks = <ValidationCheck>[];
    if (config.gitlab.projectId == null) {
      checks.add(
        ValidationCheck.failed(
          validatorName: name,
          description: 'gitlab.project_id is not set.',
          recommendation: 'Run: mobile-deploy setup',
        ),
      );
    } else {
      checks.add(
        ValidationCheck.passed(
          validatorName: name,
          description: 'GitLab project_id is configured (${config.gitlab.projectId}).',
        ),
      );
    }

    final ciPath = context.fileSystem.join(context.projectRoot, '.gitlab-ci.yml');
    final fastfilePath =
        context.fileSystem.join(context.projectRoot, 'fastlane', 'Fastfile');
    if (!context.fileSystem.isFile(ciPath)) {
      checks.add(
        ValidationCheck.failed(
          validatorName: name,
          description: '.gitlab-ci.yml is missing.',
          recommendation: 'Run: mobile-deploy setup',
        ),
      );
    } else {
      checks.add(
        ValidationCheck.passed(
          validatorName: name,
          description: '.gitlab-ci.yml is present.',
        ),
      );
    }
    if (!context.fileSystem.isFile(fastfilePath)) {
      checks.add(
        ValidationCheck.failed(
          validatorName: name,
          description: 'fastlane/Fastfile is missing.',
          recommendation: 'Run: mobile-deploy setup',
        ),
      );
    } else {
      checks.add(
        ValidationCheck.passed(
          validatorName: name,
          description: 'fastlane/Fastfile is present.',
        ),
      );
    }

    final auth = context.gitlabAuthService;
    if (auth == null) {
      checks.add(
        ValidationCheck.skipped(
          validatorName: name,
          description: 'GitLab auth service not provided for deploy readiness.',
        ),
      );
    } else if (!await auth.isLoggedIn()) {
      checks.add(
        ValidationCheck.failed(
          validatorName: name,
          description: 'Not authenticated with GitLab.',
          recommendation: 'Run: mobile-deploy auth login',
        ),
      );
    } else {
      checks.add(
        ValidationCheck.passed(
          validatorName: name,
          description: 'GitLab credentials are available locally.',
        ),
      );
    }

    if (project != null &&
        config.deployment.android.enabled &&
        !project.android.detected) {
      checks.add(
        ValidationCheck.failed(
          validatorName: name,
          description: 'Android is enabled but no android/ module was detected.',
        ),
      );
    }
    if (project != null &&
        config.deployment.ios.enabled &&
        !project.ios.detected) {
      checks.add(
        ValidationCheck.failed(
          validatorName: name,
          description: 'iOS is enabled but no ios/ module was detected.',
        ),
      );
    }

    checks.add(
      ValidationCheck.warning(
        validatorName: name,
        description:
            'Before first deploy: provision CI secrets, confirm runner tags, '
            'and run docs/SMOKE.md checklist.',
        recommendation:
            'Use mobile-deploy setup for variables, then '
            'mobile-deploy deploy --dry-run, then deploy --wait.',
      ),
    );

    return checks;
  }
}

/// Validates that required CI variable names are documented/expected.
///
/// Does not fetch secret values from GitLab.
class RequiredVariablesValidator implements Validator {
  @override
  String get name => 'Required variables';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final config = context.config;
    if (config == null) {
      return [
        ValidationCheck.skipped(
          validatorName: name,
          description: 'No configuration available for variable checks.',
        ),
      ];
    }

    final required = <String>[];
    if (config.deployment.android.enabled) {
      required.addAll([
        'GOOGLE_PLAY_JSON_KEY',
        'ANDROID_KEYSTORE',
        'ANDROID_KEYSTORE_PASSWORD',
        'ANDROID_KEY_ALIAS',
        'ANDROID_KEY_PASSWORD',
      ]);
    }
    if (config.deployment.ios.enabled) {
      required.addAll([
        'APP_STORE_CONNECT_API_KEY_ID',
        'APP_STORE_CONNECT_API_ISSUER_ID',
        'APP_STORE_CONNECT_API_KEY',
        'MATCH_GIT_URL',
        'MATCH_PASSWORD',
      ]);
    }

    if (required.isEmpty) {
      return [
        ValidationCheck.skipped(
          validatorName: name,
          description: 'No deployment platforms enabled.',
        ),
      ];
    }

    return [
      ValidationCheck.warning(
        validatorName: name,
        description:
            'Ensure GitLab CI variables are provisioned: ${required.join(', ')}.',
        recommendation:
            'Values must stay in GitLab CI variables (masked/protected/file as appropriate). '
            'Never store them in mobile_deploy.yaml. Use mobile-deploy setup to provision them.',
      ),
    ];
  }
}
