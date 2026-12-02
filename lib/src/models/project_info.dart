/// Aggregate read-only snapshot of a detected mobile project.
class ProjectInfo {
  const ProjectInfo({
    required this.rootPath,
    required this.flutter,
    required this.android,
    required this.ios,
    required this.git,
    required this.cicd,
  });

  final String rootPath;
  final FlutterProjectInfo flutter;
  final AndroidProjectInfo android;
  final IosProjectInfo ios;
  final GitProjectInfo git;
  final CicdProjectInfo cicd;

  bool get isFlutterProject => flutter.detected;
}

/// Flutter / Dart pubspec detection result.
class FlutterProjectInfo {
  const FlutterProjectInfo({
    required this.detected,
    this.name,
    this.sdkConstraint,
    this.hasFlutterDependency = false,
    this.pubspecPath,
  });

  static const FlutterProjectInfo absent = FlutterProjectInfo(detected: false);

  final bool detected;
  final String? name;
  final String? sdkConstraint;
  final bool hasFlutterDependency;
  final String? pubspecPath;
}

/// Android module detection result.
class AndroidProjectInfo {
  const AndroidProjectInfo({
    required this.detected,
    this.applicationId,
    this.namespace,
    this.flavors = const [],
    this.hasSigningConfig = false,
    this.usesKotlinDsl = false,
    this.gradlePath,
  });

  static const AndroidProjectInfo absent = AndroidProjectInfo(detected: false);

  final bool detected;
  final String? applicationId;
  final String? namespace;
  final List<String> flavors;
  final bool hasSigningConfig;
  final bool usesKotlinDsl;
  final String? gradlePath;

  /// Prefer applicationId, then namespace.
  String? get packageId => applicationId ?? namespace;
}

/// iOS module detection result.
class IosProjectInfo {
  const IosProjectInfo({
    required this.detected,
    this.bundleId,
    this.schemes = const [],
    this.xcodeprojPath,
    this.xcworkspacePath,
  });

  static const IosProjectInfo absent = IosProjectInfo(detected: false);

  final bool detected;
  final String? bundleId;
  final List<String> schemes;
  final String? xcodeprojPath;
  final String? xcworkspacePath;
}

/// Hosting provider inferred from Git remotes.
enum GitHost {
  gitlab,
  github,
  bitbucket,
  other,
  unknown,
}

/// Git repository detection result.
class GitProjectInfo {
  const GitProjectInfo({
    required this.detected,
    this.rootPath,
    this.currentBranch,
    this.remoteUrl,
    this.host = GitHost.unknown,
    this.isDirty = false,
  });

  static const GitProjectInfo absent = GitProjectInfo(detected: false);

  final bool detected;
  final String? rootPath;
  final String? currentBranch;
  final String? remoteUrl;
  final GitHost host;
  final bool isDirty;

  bool get isGitLab => host == GitHost.gitlab;
}

/// Existing CI/CD tooling detection result.
class CicdProjectInfo {
  const CicdProjectInfo({
    required this.hasGitlabCi,
    required this.hasFastlane,
    this.gitlabCiPath,
    this.fastlaneDir,
    this.fastfilePath,
  });

  static const CicdProjectInfo absent = CicdProjectInfo(
    hasGitlabCi: false,
    hasFastlane: false,
  );

  final bool hasGitlabCi;
  final bool hasFastlane;
  final String? gitlabCiPath;
  final String? fastlaneDir;
  final String? fastfilePath;
}
