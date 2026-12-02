import '../core/errors/app_exception.dart';
import '../core/filesystem/app_file_system.dart';
import '../core/terminal/terminal.dart';
import '../integrations/gitlab/gitlab_auth_service.dart';
import '../integrations/gitlab/gitlab_client.dart';
import '../integrations/gitlab/gitlab_pipeline_service.dart';
import '../models/deploy_result.dart';
import '../models/project_config.dart';
import '../models/project_info.dart';
import '../services/configuration_service.dart';
import '../services/project_detection_service.dart';
import '../services/validation_service.dart';

/// Options for triggering a deployment pipeline.
class DeployOptions {
  const DeployOptions({
    this.directory,
    this.dryRun = false,
    this.platform = DeployPlatform.android,
    this.ref,
    this.androidTrack,
    this.wait = false,
    this.waitTimeout = const Duration(minutes: 45),
    this.pollInterval = const Duration(seconds: 10),
  });

  final String? directory;
  final bool dryRun;
  final DeployPlatform platform;
  final String? ref;

  /// Optional one-shot Google Play track override (`ANDROID_PLAY_TRACK`).
  final String? androidTrack;
  final bool wait;
  final Duration waitTimeout;
  final Duration pollInterval;
}

/// Triggers GitLab CI deploy jobs for configured platforms.
class DeployWorkflow {
  DeployWorkflow({
    required this.terminal,
    required this.detectionService,
    required this.configurationService,
    required this.validationService,
    required this.gitlabAuthService,
    AppFileSystem? fileSystem,
    this._clientProvider,
    this._sleeper,
  }) : _fs = fileSystem ?? const IoFileSystem();

  final Terminal terminal;
  final ProjectDetectionService detectionService;
  final ConfigurationService configurationService;
  final ValidationService validationService;
  final GitlabAuthService gitlabAuthService;
  final AppFileSystem _fs;
  final Future<GitlabClient> Function()? _clientProvider;
  final Future<void> Function(Duration delay)? _sleeper;

  Future<DeployResult> run(DeployOptions options) async {
    final steps = <String>[];

    terminal.heading('1. Inspect project');
    final project = await detectionService.detectFlutterProject(
      directory: options.directory,
    );
    final root = options.directory ?? project.rootPath;
    steps.add('Detected Flutter project at $root');

    final config = configurationService.tryLoad(directory: root);
    if (config == null) {
      throw const ConfigException(
        'mobile_deploy.yaml not found.',
        details: 'Run: mobile-deploy init && mobile-deploy setup',
      );
    }

    final effectivePlatform = _resolvePlatform(
      requested: options.platform,
      config: config,
      project: project,
    );
    steps.add('Deployment platform: ${effectivePlatform.toCli()}');

    terminal.heading('2. Validate readiness');
    final report = await validationService.validate(
      projectRoot: root,
      project: project,
      config: config,
      gitlabAuthService: gitlabAuthService,
    );
    if (report.hasFailures) {
      terminal.warn('Validation reported failures:');
      for (final check in report.failures) {
        terminal.writeln('- ${check.description}');
      }
      throw const ConfigException(
        'Fix validation failures before deploying.',
        details: 'Run: mobile-deploy validate',
      );
    }
    steps.add('Validation passed');

    if (!_fs.isFile(_fs.join(root, '.gitlab-ci.yml'))) {
      throw const ConfigException(
        '.gitlab-ci.yml not found.',
        details: 'Run: mobile-deploy setup',
      );
    }
    if (!_fs.isFile(_fs.join(root, 'fastlane', 'Fastfile'))) {
      throw const ConfigException(
        'fastlane/Fastfile not found.',
        details: 'Run: mobile-deploy setup',
      );
    }
    steps.add('CI and Fastlane files present');

    final projectId = config.gitlab.projectId;
    if (projectId == null) {
      throw const ConfigException(
        'gitlab.project_id is not set.',
        details: 'Run: mobile-deploy setup',
      );
    }

    final ref = (options.ref ?? config.gitlab.branch).trim();
    if (ref.isEmpty) {
      throw const ConfigException('Deployment branch/ref is empty.');
    }

    terminal.heading('3. GitLab authentication');
    if (!await gitlabAuthService.isLoggedIn()) {
      throw const AuthException(
        'Not authenticated with GitLab.',
        details: 'Run: mobile-deploy auth login',
      );
    }
    final session = await gitlabAuthService.validateStoredSession();
    terminal.success('Authenticated as ${session.user.username}');
    steps.add('GitLab authenticated as ${session.user.username}');

    terminal.warn(
      'Pipeline jobs can read CI variables (Play/keystore/ASC/Match secrets). '
      'Masking alone is not full protection.',
    );

    if (_includesIos(effectivePlatform, config)) {
      terminal.warn(
        'iOS jobs require a compatible macOS GitLab runner with Xcode.',
      );
    }

    final variables = _pipelineVariables(
      platform: effectivePlatform,
      project: project,
      androidTrack: options.androidTrack,
    );

    if (options.dryRun) {
      terminal.heading('4. Dry-run summary');
      terminal.writeln('Would trigger pipeline:');
      terminal.writeln('- project_id: $projectId');
      terminal.writeln('- ref: $ref');
      terminal.writeln('- platform: ${effectivePlatform.toCli()}');
      terminal.writeln(
        '- variables: ${variables.keys.join(', ')} (values not printed)',
      );
      if (options.wait) {
        terminal.writeln(
          '- wait: yes (timeout ${options.waitTimeout.inMinutes}m)',
        );
      }
      steps.add('Dry-run only; pipeline not triggered');
      return DeployResult(
        platform: effectivePlatform,
        ref: ref,
        steps: steps,
        dryRun: true,
      );
    }

    terminal.heading('4. Trigger GitLab pipeline');
    final client = _clientProvider != null
        ? await _clientProvider()
        : await gitlabAuthService.createAuthenticatedClient();
    try {
      final pipelines = GitlabPipelineService(
        client,
        sleeper: _sleeper,
      );
      var pipeline = await pipelines.triggerPipeline(
        projectId: projectId,
        ref: ref,
        variables: variables,
      );
      terminal.success(
        'Pipeline #${pipeline.iid} created (status: ${pipeline.status}).',
      );
      if (pipeline.webUrl != null && pipeline.webUrl!.isNotEmpty) {
        terminal.writeln('URL: ${pipeline.webUrl}');
      }
      steps.add('Triggered pipeline #${pipeline.iid} on $ref');

      var waited = false;
      var timedOut = false;
      if (options.wait) {
        terminal.heading('5. Wait for pipeline');
        terminal.writeln(
          'Polling every ${options.pollInterval.inSeconds}s '
          '(timeout ${options.waitTimeout.inMinutes}m)...',
        );
        final waitResult = await pipelines.waitForPipeline(
          projectId: projectId,
          pipelineId: pipeline.id,
          timeout: options.waitTimeout,
          pollInterval: options.pollInterval,
          onPoll: (current) {
            terminal.writeln(
              'Pipeline #${current.iid}: ${current.status}',
            );
          },
        );
        pipeline = waitResult.pipeline;
        waited = true;
        timedOut = waitResult.timedOut;
        if (timedOut) {
          terminal.warn(
            'Timed out waiting for pipeline #${pipeline.iid} '
            '(last status: ${pipeline.status}).',
          );
          steps.add(
            'Wait timed out (last status: ${pipeline.status})',
          );
        } else if (waitResult.succeeded) {
          terminal.success(
            'Pipeline #${pipeline.iid} succeeded.',
          );
          steps.add('Pipeline #${pipeline.iid} succeeded');
        } else {
          terminal.error(
            'Pipeline #${pipeline.iid} finished with status: ${pipeline.status}.',
          );
          steps.add(
            'Pipeline #${pipeline.iid} finished: ${pipeline.status}',
          );
        }
      }

      return DeployResult(
        platform: effectivePlatform,
        ref: ref,
        steps: steps,
        dryRun: false,
        pipeline: pipeline,
        waited: waited,
        timedOut: timedOut,
      );
    } finally {
      client.close();
    }
  }

  DeployPlatform _resolvePlatform({
    required DeployPlatform requested,
    required MobileDeployConfig config,
    required ProjectInfo project,
  }) {
    switch (requested) {
      case DeployPlatform.android:
        _requireAndroid(config, project);
        return DeployPlatform.android;
      case DeployPlatform.ios:
        _requireIos(config, project);
        return DeployPlatform.ios;
      case DeployPlatform.all:
        final androidOn = config.deployment.android.enabled;
        final iosOn = config.deployment.ios.enabled;
        if (!androidOn && !iosOn) {
          throw const ConfigException(
            'No deployment platforms are enabled in mobile_deploy.yaml.',
          );
        }
        if (androidOn) {
          _requireAndroid(config, project);
        }
        if (iosOn) {
          _requireIos(config, project);
        }
        if (androidOn && iosOn) {
          return DeployPlatform.all;
        }
        return androidOn ? DeployPlatform.android : DeployPlatform.ios;
    }
  }

  void _requireAndroid(MobileDeployConfig config, ProjectInfo project) {
    if (!config.deployment.android.enabled) {
      throw const ConfigException(
        'Android deployment is disabled in mobile_deploy.yaml.',
        details: 'Enable deployment.android.enabled before deploying.',
      );
    }
    if (!project.android.detected) {
      throw const ConfigException(
        'Android module not detected in this Flutter project.',
      );
    }
  }

  void _requireIos(MobileDeployConfig config, ProjectInfo project) {
    if (!config.deployment.ios.enabled) {
      throw const ConfigException(
        'iOS deployment is disabled in mobile_deploy.yaml.',
        details: 'Enable deployment.ios.enabled before deploying.',
      );
    }
    if (!project.ios.detected) {
      throw const ConfigException(
        'iOS module not detected in this Flutter project.',
      );
    }
  }

  bool _includesIos(DeployPlatform platform, MobileDeployConfig config) {
    return platform == DeployPlatform.ios ||
        (platform == DeployPlatform.all && config.deployment.ios.enabled);
  }

  Map<String, String> _pipelineVariables({
    required DeployPlatform platform,
    required ProjectInfo project,
    String? androidTrack,
  }) {
    final variables = <String, String>{
      'MOBILE_DEPLOY_PLATFORM': platform.toCli(),
    };
    if (platform == DeployPlatform.android || platform == DeployPlatform.all) {
      variables['ANDROID_PACKAGE_NAME'] =
          project.android.packageId ?? 'com.example.app';
      final track = androidTrack?.trim();
      if (track != null && track.isNotEmpty) {
        variables['ANDROID_PLAY_TRACK'] =
            AndroidDistribution.parse(track).playTrack;
      }
    }
    if (platform == DeployPlatform.ios || platform == DeployPlatform.all) {
      variables['IOS_BUNDLE_ID'] = project.ios.bundleId ?? 'com.example.app';
    }
    return variables;
  }
}
