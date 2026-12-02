import 'validation_result.dart';
import 'validator.dart';

/// Validates Flutter project structure from detection results.
class FlutterProjectValidator implements Validator {
  @override
  String get name => 'Flutter project';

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
    if (!project.isFlutterProject) {
      return [
        ValidationCheck.failed(
          validatorName: name,
          description: 'No Flutter project detected.',
          recommendation: 'Run this command inside a Flutter app directory.',
        ),
      ];
    }
    if (!project.flutter.hasFlutterDependency) {
      return [
        ValidationCheck.warning(
          validatorName: name,
          description:
              'pubspec.yaml found but Flutter dependency was not detected.',
          recommendation: 'Ensure `flutter` is listed under dependencies.',
        ),
      ];
    }
    return [
      ValidationCheck.passed(
        validatorName: name,
        description:
            'Flutter project detected (${project.flutter.name ?? 'unnamed'}).',
      ),
    ];
  }
}

/// Validates Android module readiness for deployment.
class AndroidConfigValidator implements Validator {
  @override
  String get name => 'Android configuration';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final project = context.project;
    final config = context.config;
    if (project == null) {
      return [
        ValidationCheck.skipped(
          validatorName: name,
          description: 'Project detection was not provided.',
        ),
      ];
    }
    if (config != null && !config.deployment.android.enabled) {
      return [
        ValidationCheck.skipped(
          validatorName: name,
          description: 'Android deployment disabled in mobile_deploy.yaml.',
        ),
      ];
    }
    if (!project.android.detected) {
      return [
        ValidationCheck.failed(
          validatorName: name,
          description: 'Android module not detected.',
          recommendation: 'Ensure the Flutter project contains an android/ directory.',
        ),
      ];
    }

    final checks = <ValidationCheck>[
      ValidationCheck.passed(
        validatorName: name,
        description:
            'Android detected (package: ${project.android.packageId ?? 'unknown'}).',
      ),
    ];

    if (!project.android.hasSigningConfig) {
      checks.add(
        ValidationCheck.warning(
          validatorName: name,
          description: 'Android signing configuration missing.',
          recommendation:
              'Run mobile-deploy setup to generate android/key.properties.example '
              'and signing snippet examples, then wire release signing. '
              'Provision ANDROID_KEYSTORE* GitLab CI variables (never in YAML).',
        ),
      );
    } else {
      checks.add(
        ValidationCheck.passed(
          validatorName: name,
          description: 'Android signingConfigs block detected in Gradle.',
        ),
      );
    }

    if (config != null &&
        config.deployment.android.flavor != null &&
        project.android.flavors.isNotEmpty &&
        !project.android.flavors.contains(config.deployment.android.flavor)) {
      checks.add(
        ValidationCheck.warning(
          validatorName: name,
          description:
              'Configured flavor "${config.deployment.android.flavor}" was not detected.',
          recommendation:
              'Update deployment.android.flavor or verify productFlavors in Gradle.',
        ),
      );
    }

    return checks;
  }
}

/// Validates iOS module readiness for deployment.
class IosConfigValidator implements Validator {
  @override
  String get name => 'iOS configuration';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final project = context.project;
    final config = context.config;
    if (project == null) {
      return [
        ValidationCheck.skipped(
          validatorName: name,
          description: 'Project detection was not provided.',
        ),
      ];
    }
    if (config != null && !config.deployment.ios.enabled) {
      return [
        ValidationCheck.skipped(
          validatorName: name,
          description: 'iOS deployment disabled in mobile_deploy.yaml.',
        ),
      ];
    }
    if (!project.ios.detected) {
      return [
        ValidationCheck.failed(
          validatorName: name,
          description: 'iOS module not detected.',
          recommendation: 'Ensure the Flutter project contains an ios/ directory.',
        ),
      ];
    }

    final checks = <ValidationCheck>[
      ValidationCheck.passed(
        validatorName: name,
        description:
            'iOS detected (bundle: ${project.ios.bundleId ?? 'unknown'}).',
      ),
    ];

    if (config != null &&
        config.deployment.ios.enabled &&
        project.ios.schemes.isNotEmpty &&
        !project.ios.schemes.contains(config.deployment.ios.scheme)) {
      checks.add(
        ValidationCheck.warning(
          validatorName: name,
          description:
              'Configured scheme "${config.deployment.ios.scheme}" was not detected.',
          recommendation: 'Update deployment.ios.scheme to a known Xcode scheme.',
        ),
      );
    }

    if (config != null && config.deployment.ios.enabled) {
      checks.add(
        ValidationCheck.warning(
          validatorName: name,
          description:
              'iOS signing relies on App Store Connect API + optional Match.',
          recommendation:
              'Run mobile-deploy setup to provision ASC/Match CI variables and '
              'generate fastlane/Matchfile.example. iOS jobs need a macOS runner.',
        ),
      );
    }

    return checks;
  }
}

/// Validates Git repository presence.
class GitRepositoryValidator implements Validator {
  @override
  String get name => 'Git repository';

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
    if (!project.git.detected) {
      return [
        ValidationCheck.failed(
          validatorName: name,
          description: 'Git repository not detected.',
          recommendation: 'Initialize git and add a remote before CI setup.',
        ),
      ];
    }
    if (!project.git.isGitLab) {
      return [
        ValidationCheck.warning(
          validatorName: name,
          description:
              'Git repository detected, but remote host is not classified as GitLab.',
          recommendation:
              'Point origin at GitLab, or continue with a manually selected GitLab project.',
        ),
      ];
    }
    return [
      ValidationCheck.passed(
        validatorName: name,
        description:
            'Git repository detected (branch: ${project.git.currentBranch ?? 'unknown'}).',
      ),
    ];
  }
}
