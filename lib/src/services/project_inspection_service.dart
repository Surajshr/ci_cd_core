import '../models/project_config.dart';
import '../models/project_info.dart';

/// Formats project detection and configuration into read-only summaries.
class ProjectInspectionService {
  const ProjectInspectionService();

  /// Builds the inspection report text for detected project metadata.
  String summarize(
    ProjectInfo info, {
    MobileDeployConfig? config,
    String? gitlabUsername,
    String? gitlabBaseUrl,
    bool? gitlabLoggedIn,
  }) {
    final buffer = StringBuffer()
      ..writeln('Flutter Project')
      ..writeln()
      ..writeln('Name: ${_value(info.flutter.name)}')
      ..writeln('Flutter: ${_detected(info.flutter.detected)}')
      ..writeln('Android: ${_detected(info.android.detected)}')
      ..writeln('iOS: ${_detected(info.ios.detected)}')
      ..writeln();

    _writeAndroid(buffer, info.android);
    buffer.writeln();
    _writeIos(buffer, info.ios);
    buffer.writeln();
    _writeGit(buffer, info.git);
    buffer.writeln();
    _writeCicd(buffer, info.cicd);

    buffer.writeln();
    _writeConfig(buffer, config);
    buffer.writeln();
    _writeAuth(
      buffer,
      loggedIn: gitlabLoggedIn,
      username: gitlabUsername,
      baseUrl: gitlabBaseUrl,
    );
    buffer.writeln();
    _writeReadiness(
      buffer,
      info: info,
      config: config,
      loggedIn: gitlabLoggedIn,
    );

    return buffer.toString().trimRight();
  }

  /// Summarizes only the Mobile Deploy configuration file.
  String summarizeConfig(MobileDeployConfig config) {
    final buffer = StringBuffer();
    _writeConfig(buffer, config, heading: 'Mobile Deploy Config');
    return buffer.toString().trimRight();
  }

  void _writeAndroid(StringBuffer buffer, AndroidProjectInfo android) {
    buffer.writeln('Android:');
    if (!android.detected) {
      buffer.writeln('  Not detected');
      return;
    }
    buffer.writeln('  Package: ${_value(android.packageId)}');
    buffer.writeln('  Flavors: ${_list(android.flavors)}');
    buffer.writeln(
      '  Signing config: ${android.hasSigningConfig ? 'Present' : 'Not configured'}',
    );
    buffer.writeln(
      '  Gradle DSL: ${android.usesKotlinDsl ? 'Kotlin' : 'Groovy'}',
    );
  }

  void _writeIos(StringBuffer buffer, IosProjectInfo ios) {
    buffer.writeln('iOS:');
    if (!ios.detected) {
      buffer.writeln('  Not detected');
      return;
    }
    buffer.writeln('  Bundle ID: ${_value(ios.bundleId)}');
    buffer.writeln('  Schemes: ${_list(ios.schemes)}');
    buffer.writeln(
      '  Workspace: ${ios.xcworkspacePath != null ? 'Detected' : 'Not found'}',
    );
  }

  void _writeGit(StringBuffer buffer, GitProjectInfo git) {
    buffer.writeln('Git:');
    if (!git.detected) {
      buffer.writeln('  Not detected');
      return;
    }
    buffer.writeln('  Repository: ${_hostLabel(git.host)}');
    buffer.writeln('  Branch: ${_value(git.currentBranch)}');
    buffer.writeln('  Dirty: ${git.isDirty ? 'Yes' : 'No'}');
    if (git.remoteUrl != null) {
      buffer.writeln('  Remote: ${git.remoteUrl}');
    }
  }

  void _writeCicd(StringBuffer buffer, CicdProjectInfo cicd) {
    buffer
      ..writeln('CI/CD:')
      ..writeln(
        '  GitLab CI: ${cicd.hasGitlabCi ? 'Configured' : 'Not configured'}',
      )
      ..writeln(
        '  Fastlane: ${cicd.hasFastlane ? 'Configured' : 'Not configured'}',
      );
  }

  void _writeConfig(
    StringBuffer buffer,
    MobileDeployConfig? config, {
    String heading = 'Mobile Deploy',
  }) {
    buffer.writeln('$heading:');
    if (config == null) {
      buffer.writeln('  Config: Not configured');
      return;
    }

    buffer
      ..writeln('  Config: $mobileDeployConfigFileName')
      ..writeln('  Version: ${config.version}')
      ..writeln('  Project: ${config.project.name}')
      ..writeln('  Platform: ${config.project.platform.toYaml()}')
      ..writeln('  GitLab branch: ${config.gitlab.branch}')
      ..writeln(
        '  GitLab project_id: ${config.gitlab.projectId ?? 'Not set'}',
      )
      ..writeln(
        '  Android deployment: ${config.deployment.android.enabled ? 'Enabled' : 'Disabled'}',
      )
      ..writeln(
        '  iOS deployment: ${config.deployment.ios.enabled ? 'Enabled' : 'Disabled'}',
      );
  }

  void _writeAuth(
    StringBuffer buffer, {
    bool? loggedIn,
    String? username,
    String? baseUrl,
  }) {
    buffer.writeln('GitLab Auth:');
    if (loggedIn == null) {
      buffer.writeln('  Status: Unknown');
      return;
    }
    if (!loggedIn) {
      buffer.writeln('  Status: Not authenticated');
      return;
    }
    buffer.writeln('  Status: Authenticated');
    buffer.writeln('  User: ${_value(username)}');
    buffer.writeln('  Host: ${_value(baseUrl)}');
  }

  void _writeReadiness(
    StringBuffer buffer, {
    required ProjectInfo info,
    required MobileDeployConfig? config,
    required bool? loggedIn,
  }) {
    buffer.writeln('Deploy readiness:');
    final blockers = <String>[];

    if (config == null) {
      blockers.add('Missing mobile_deploy.yaml — run: mobile-deploy init');
    } else {
      if (config.gitlab.projectId == null) {
        blockers.add('GitLab project_id not set — run: mobile-deploy setup');
      }
      if (!config.deployment.android.enabled &&
          !config.deployment.ios.enabled) {
        blockers.add('No deployment platforms enabled in mobile_deploy.yaml');
      }
    }

    if (!info.cicd.hasGitlabCi) {
      blockers.add('Missing .gitlab-ci.yml — run: mobile-deploy setup');
    }
    if (!info.cicd.hasFastlane) {
      blockers.add('Missing Fastlane — run: mobile-deploy setup');
    }
    if (loggedIn != true) {
      blockers.add('Not authenticated — run: mobile-deploy auth login');
    }

    if (blockers.isEmpty) {
      buffer.writeln('  Ready: Yes');
      buffer.writeln('  Next: mobile-deploy deploy --dry-run');
      return;
    }

    buffer.writeln('  Ready: No');
    for (final blocker in blockers) {
      buffer.writeln('  - $blocker');
    }
  }

  String _detected(bool value) => value ? 'Detected' : 'Not detected';

  String _value(String? value) =>
      (value == null || value.isEmpty) ? 'Unknown' : value;

  String _list(List<String> values) =>
      values.isEmpty ? 'None' : values.join(', ');

  String _hostLabel(GitHost host) {
    switch (host) {
      case GitHost.gitlab:
        return 'GitLab';
      case GitHost.github:
        return 'GitHub';
      case GitHost.bitbucket:
        return 'Bitbucket';
      case GitHost.other:
        return 'Other';
      case GitHost.unknown:
        return 'Unknown';
    }
  }
}
