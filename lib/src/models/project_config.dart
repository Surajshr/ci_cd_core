import 'project_info.dart';

/// Current `mobile_deploy.yaml` schema version.
const int currentConfigSchemaVersion = 1;

/// Filename for the Mobile Deploy project configuration.
const String mobileDeployConfigFileName = 'mobile_deploy.yaml';

/// Supported application platforms for Mobile Deploy.
enum ProjectPlatform {
  flutter;

  static ProjectPlatform parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'flutter':
      case null:
      case '':
        return ProjectPlatform.flutter;
      default:
        throw FormatException('Unsupported project.platform: $raw');
    }
  }

  String toYaml() => name;
}

/// iOS distribution target.
enum IosDistribution {
  testflight;

  static IosDistribution parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'testflight':
      case null:
      case '':
        return IosDistribution.testflight;
      default:
        throw FormatException('Unsupported deployment.ios.distribution: $raw');
    }
  }

  String toYaml() => name;

  /// Default Fastlane lane name for this distribution.
  String get defaultLane => 'beta';
}

/// Android / Google Play distribution track.
enum AndroidDistribution {
  internal,
  alpha,
  beta,
  production;

  static AndroidDistribution parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'internal':
      case null:
      case '':
        return AndroidDistribution.internal;
      case 'alpha':
        return AndroidDistribution.alpha;
      case 'beta':
        return AndroidDistribution.beta;
      case 'production':
      case 'prod':
        return AndroidDistribution.production;
      default:
        throw FormatException(
          'Unsupported deployment.android.distribution: $raw '
          '(use internal, alpha, beta, or production).',
        );
    }
  }

  String toYaml() => name;

  /// Google Play Console track name used by Fastlane.
  String get playTrack => name;

  /// Default Fastlane lane name for this track.
  String get defaultLane => name;
}

/// Typed Mobile Deploy project configuration (`mobile_deploy.yaml`).
///
/// Secrets must never be stored in this file.
class MobileDeployConfig {
  const MobileDeployConfig({
    required this.version,
    required this.project,
    required this.gitlab,
    required this.deployment,
    required this.build,
  });

  final int version;
  final ProjectConfigSection project;
  final GitlabConfigSection gitlab;
  final DeploymentConfigSection deployment;
  final BuildConfigSection build;

  /// Creates defaults seeded from detected [info].
  factory MobileDeployConfig.fromProjectInfo(ProjectInfo info) {
    final iosScheme = info.ios.schemes.isNotEmpty
        ? info.ios.schemes.first
        : 'Runner';
    final androidFlavor =
        info.android.flavors.isNotEmpty ? info.android.flavors.first : null;

    return MobileDeployConfig(
      version: currentConfigSchemaVersion,
      project: ProjectConfigSection(
        name: info.flutter.name ?? 'app',
        platform: ProjectPlatform.flutter,
      ),
      gitlab: GitlabConfigSection(
        projectId: null,
        branch: info.git.currentBranch ?? 'main',
      ),
      deployment: DeploymentConfigSection(
        ios: IosDeploymentConfig(
          enabled: info.ios.detected,
          scheme: iosScheme,
          distribution: IosDistribution.testflight,
          lane: 'beta',
        ),
        android: AndroidDeploymentConfig(
          enabled: info.android.detected,
          flavor: androidFlavor,
          distribution: AndroidDistribution.internal,
          lane: 'internal',
        ),
      ),
      build: const BuildConfigSection(buildNumber: 'pipeline_id'),
    );
  }

  MobileDeployConfig copyWith({
    int? version,
    ProjectConfigSection? project,
    GitlabConfigSection? gitlab,
    DeploymentConfigSection? deployment,
    BuildConfigSection? build,
  }) {
    return MobileDeployConfig(
      version: version ?? this.version,
      project: project ?? this.project,
      gitlab: gitlab ?? this.gitlab,
      deployment: deployment ?? this.deployment,
      build: build ?? this.build,
    );
  }

  Map<String, Object?> toJson() => {
        'version': version,
        'project': project.toJson(),
        'gitlab': gitlab.toJson(),
        'deployment': deployment.toJson(),
        'build': build.toJson(),
      };
}

class ProjectConfigSection {
  const ProjectConfigSection({
    required this.name,
    required this.platform,
  });

  final String name;
  final ProjectPlatform platform;

  Map<String, Object?> toJson() => {
        'name': name,
        'platform': platform.toYaml(),
      };
}

class GitlabConfigSection {
  const GitlabConfigSection({
    required this.projectId,
    required this.branch,
  });

  /// GitLab numeric project id. Optional until `setup` / auth completes.
  final int? projectId;
  final String branch;

  GitlabConfigSection copyWith({
    int? projectId,
    String? branch,
    bool clearProjectId = false,
  }) {
    return GitlabConfigSection(
      projectId: clearProjectId ? null : (projectId ?? this.projectId),
      branch: branch ?? this.branch,
    );
  }

  Map<String, Object?> toJson() => {
        if (projectId != null) 'project_id': projectId,
        'branch': branch,
      };
}

class DeploymentConfigSection {
  const DeploymentConfigSection({
    required this.ios,
    required this.android,
  });

  final IosDeploymentConfig ios;
  final AndroidDeploymentConfig android;

  DeploymentConfigSection copyWith({
    IosDeploymentConfig? ios,
    AndroidDeploymentConfig? android,
  }) {
    return DeploymentConfigSection(
      ios: ios ?? this.ios,
      android: android ?? this.android,
    );
  }

  Map<String, Object?> toJson() => {
        'ios': ios.toJson(),
        'android': android.toJson(),
      };
}

class IosDeploymentConfig {
  const IosDeploymentConfig({
    required this.enabled,
    required this.scheme,
    required this.distribution,
    required this.lane,
    this.testflightGroups = const [],
  });

  final bool enabled;
  final String scheme;
  final IosDistribution distribution;
  final String lane;

  /// Optional TestFlight external/internal group names for Fastlane upload.
  final List<String> testflightGroups;

  IosDeploymentConfig copyWith({
    bool? enabled,
    String? scheme,
    IosDistribution? distribution,
    String? lane,
    List<String>? testflightGroups,
  }) {
    return IosDeploymentConfig(
      enabled: enabled ?? this.enabled,
      scheme: scheme ?? this.scheme,
      distribution: distribution ?? this.distribution,
      lane: lane ?? this.lane,
      testflightGroups: testflightGroups ?? this.testflightGroups,
    );
  }

  Map<String, Object?> toJson() => {
        'enabled': enabled,
        'scheme': scheme,
        'distribution': distribution.toYaml(),
        'lane': lane,
        if (testflightGroups.isNotEmpty) 'testflight_groups': testflightGroups,
      };
}

class AndroidDeploymentConfig {
  const AndroidDeploymentConfig({
    required this.enabled,
    required this.flavor,
    required this.distribution,
    required this.lane,
  });

  final bool enabled;
  final String? flavor;
  final AndroidDistribution distribution;
  final String lane;

  AndroidDeploymentConfig copyWith({
    bool? enabled,
    String? flavor,
    AndroidDistribution? distribution,
    String? lane,
    bool clearFlavor = false,
  }) {
    return AndroidDeploymentConfig(
      enabled: enabled ?? this.enabled,
      flavor: clearFlavor ? null : (flavor ?? this.flavor),
      distribution: distribution ?? this.distribution,
      lane: lane ?? this.lane,
    );
  }

  Map<String, Object?> toJson() => {
        'enabled': enabled,
        if (flavor != null && flavor!.trim().isNotEmpty) 'flavor': flavor,
        'distribution': distribution.toYaml(),
        'lane': lane,
      };
}

class BuildConfigSection {
  const BuildConfigSection({
    required this.buildNumber,
  });

  /// Strategy name, e.g. `pipeline_id`.
  final String buildNumber;

  Map<String, Object?> toJson() => {
        'build_number': buildNumber,
      };
}
