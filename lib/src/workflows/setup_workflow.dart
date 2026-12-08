import 'dart:convert';

import '../core/errors/app_exception.dart';
import '../core/filesystem/app_file_system.dart';
import '../core/process/process_runner.dart';
import '../core/terminal/terminal.dart';
import '../generators/generator.dart';
import '../integrations/gitlab/gitlab_auth_service.dart';
import '../integrations/gitlab/gitlab_client.dart';
import '../integrations/gitlab/gitlab_models/gitlab_project.dart';
import '../integrations/gitlab/gitlab_models/gitlab_variable.dart';
import '../integrations/gitlab/gitlab_project_service.dart';
import '../integrations/gitlab/gitlab_variable_service.dart';
import '../models/project_config.dart';
import '../models/project_info.dart';
import '../models/setup_result.dart';
import '../services/configuration_service.dart';
import '../services/generation_service.dart';
import '../services/project_detection_service.dart';
import '../services/validation_service.dart';

/// Options for the setup workflow.
class SetupOptions {
  const SetupOptions({
    this.directory,
    this.dryRun = false,
    this.force = false,
    this.interactive = true,
    this.projectId,
    this.branch,
    this.skipVariables = false,
    this.commit = false,
    this.androidFlavor,
    this.androidDistribution,
    this.iosScheme,
    this.testflightGroups,
    this.androidKeyPath,
    this.androidKeystorePath,
    this.androidKeystorePassword,
    this.androidKeyAlias,
    this.androidKeyPassword,
    this.iosKeyId,
    this.iosIssuerId,
    this.iosKeyPath,
    this.matchGitUrl,
    this.matchPassword,
  });

  final String? directory;
  final bool dryRun;
  final bool force;
  final bool interactive;
  final int? projectId;
  final String? branch;
  final bool skipVariables;
  final bool commit;
  final String? androidFlavor;
  final String? androidDistribution;
  final String? iosScheme;
  final List<String>? testflightGroups;
  final String? androidKeyPath;
  final String? androidKeystorePath;
  final String? androidKeystorePassword;
  final String? androidKeyAlias;
  final String? androidKeyPassword;
  final String? iosKeyId;
  final String? iosIssuerId;
  final String? iosKeyPath;
  final String? matchGitUrl;
  final String? matchPassword;
}

/// Orchestrates end-to-end Mobile Deploy setup.
///
/// Stages are idempotent where practical. Secrets are never written to
/// `mobile_deploy.yaml`.
class SetupWorkflow {
  SetupWorkflow({
    required this.terminal,
    required this.detectionService,
    required this.configurationService,
    required this.generationService,
    required this.validationService,
    required this.gitlabAuthService,
    AppFileSystem? fileSystem,
    ProcessRunner? processRunner,
    this._clientProvider,
  })  : _fs = fileSystem ?? const IoFileSystem(),
        _process = processRunner ?? const IoProcessRunner();

  final Terminal terminal;
  final ProjectDetectionService detectionService;
  final ConfigurationService configurationService;
  final GenerationService generationService;
  final ValidationService validationService;
  final GitlabAuthService gitlabAuthService;
  final AppFileSystem _fs;
  final ProcessRunner _process;
  final Future<GitlabClient> Function()? _clientProvider;

  Future<SetupResult> run(SetupOptions options) async {
    final steps = <String>[];

    terminal.heading('1. Inspect Flutter project');
    final project = await detectionService.detectFlutterProject(
      directory: options.directory,
    );
    final root = options.directory ?? project.rootPath;
    steps.add('Detected Flutter project at $root');
    terminal.success('Detected ${project.flutter.name ?? 'Flutter app'}');

    terminal.heading('2. Validate Git repository');
    if (!project.git.detected) {
      terminal.warn('Git repository not detected.');
      steps.add('Git repository missing (warning)');
    } else {
      terminal.success(
        'Git OK (${project.git.currentBranch ?? 'unknown branch'})',
      );
      steps.add('Git repository validated');
    }

    var config = configurationService.tryLoad(directory: root);
    if (config == null) {
      throw const ConfigException(
        'mobile_deploy.yaml not found.',
        details: 'Run: mobile-deploy init',
      );
    }

    terminal.heading('3. GitLab authentication');
    final loggedIn = await gitlabAuthService.isLoggedIn();
    if (!loggedIn) {
      throw const AuthException(
        'Not authenticated with GitLab.',
        details: 'Run: mobile-deploy auth login',
      );
    }
    final session = await gitlabAuthService.validateStoredSession();
    terminal.success('Authenticated as ${session.user.username}');
    steps.add('GitLab authenticated as ${session.user.username}');

    final gitlabClient = _clientProvider != null
        ? await _clientProvider()
        : await gitlabAuthService.createAuthenticatedClient();

    try {
      final projectService = GitlabProjectService(gitlabClient);
      final variableService = GitlabVariableService(gitlabClient);

      terminal.heading('4. Select GitLab project');
      final selected = await _selectProject(
        options: options,
        config: config,
        projectService: projectService,
        projectInfo: project,
      );
      config = config.copyWith(
        gitlab: config.gitlab.copyWith(projectId: selected.id),
      );
      terminal.success(
        'Using ${selected.pathWithNamespace} (id: ${selected.id})',
      );
      steps.add('Selected GitLab project ${selected.pathWithNamespace}');

      terminal.heading('5. Configure deployment branch');
      final branch = await _resolveBranch(options, config);
      config = config.copyWith(
        gitlab: config.gitlab.copyWith(branch: branch),
      );
      terminal.success('Deployment branch: $branch');
      steps.add('Deployment branch set to $branch');

      terminal.heading('6. Platform deployment settings');
      config = await _configureDeploymentSettings(
        options: options,
        config: config,
        project: project,
      );
      terminal.writeln(
        'Android: ${config.deployment.android.enabled ? 'enabled' : 'disabled'}'
        '${config.deployment.android.flavor == null ? '' : ' (flavor: ${config.deployment.android.flavor})'}'
        ' [${config.deployment.android.distribution.toYaml()}]',
      );
      terminal.writeln(
        'iOS: ${config.deployment.ios.enabled ? 'enabled' : 'disabled'}'
        ' (scheme: ${config.deployment.ios.scheme})'
        '${config.deployment.ios.testflightGroups.isEmpty ? '' : ' groups: ${config.deployment.ios.testflightGroups.join(', ')}'}',
      );
      steps.add('Configured platform deployment settings');

      if (!options.dryRun) {
        configurationService.save(config, directory: root, backup: true);
        steps.add('Updated mobile_deploy.yaml');
      } else {
        steps.add('Skipped writing mobile_deploy.yaml (dry-run)');
      }

      terminal.heading('7. Validate configuration');
      final report = await validationService.validate(
        projectRoot: root,
        project: project,
        config: config,
        gitlabAuthService: gitlabAuthService,
      );
      if (report.hasFailures) {
        terminal.warn(
          'Validation reported failures; continuing setup where safe.',
        );
      } else {
        terminal.success('Configuration validation completed.');
      }
      steps.add('Ran configuration validation');

      terminal.heading('8. Generate CI/CD files');
      final generation = await generationService.generateAll(
        project: project,
        config: config,
        directory: root,
        options: GenerationOptions(
          dryRun: options.dryRun,
          overwrite: options.force,
          backup: true,
        ),
      );
      terminal.writeln(generationService.summarize(generation));
      steps.add(
        options.dryRun
            ? 'Previewed generated CI/Fastlane files'
            : 'Generated CI/Fastlane files',
      );

      terminal.heading('9. Provision GitLab CI variables');
      terminal.warn(
        'CI variables are readable by pipeline jobs. '
        'Masking alone is not full protection.',
      );
      final variableResults = await _provisionVariables(
        options: options,
        config: config,
        projectId: selected.id,
        variableService: variableService,
      );
      for (final item in variableResults) {
        terminal.writeln('- ${item.key}: ${item.action.name}');
      }
      steps.add(
        options.skipVariables
            ? 'Skipped variable provisioning'
            : 'Processed ${variableResults.length} GitLab CI variables',
      );

      var committed = false;
      if (options.commit && !options.dryRun) {
        terminal.heading('10. Commit generated files');
        final shouldCommit = !options.interactive ||
            terminal.confirm(
              'Commit generated CI/Fastlane files?',
              defaultYes: false,
            );
        if (shouldCommit) {
          committed = await _commitGeneratedFiles(root);
          steps.add(
            committed ? 'Committed generated files' : 'Commit skipped or failed',
          );
        } else {
          steps.add('Commit declined');
        }
      } else {
        steps.add('Commit skipped');
      }

      terminal.heading('Setup complete');
      if (options.dryRun) {
        terminal.muted(
          'Dry-run only. No remote variables or local files were changed.',
        );
      } else {
        terminal.success('Setup finished for ${selected.pathWithNamespace}.');
      }

      return SetupResult(
        config: config,
        generation: generation,
        variableResults: variableResults,
        steps: steps,
        dryRun: options.dryRun,
        committed: committed,
        projectPath: selected.pathWithNamespace,
      );
    } finally {
      gitlabClient.close();
    }
  }

  Future<GitlabProject> _selectProject({
    required SetupOptions options,
    required MobileDeployConfig config,
    required GitlabProjectService projectService,
    required ProjectInfo projectInfo,
  }) async {
    final explicitId = options.projectId ?? config.gitlab.projectId;
    if (explicitId != null) {
      return projectService.getProjectById(explicitId);
    }

    if (!options.interactive) {
      throw const ConfigException(
        'GitLab project_id is required in non-interactive mode.',
        details:
            'Pass --project-id <id> or set gitlab.project_id in mobile_deploy.yaml.',
      );
    }

    final search = projectInfo.flutter.name;
    terminal.writeln('Fetching GitLab projects...');
    var projects = await projectService.listProjects(search: search);
    if (projects.isEmpty) {
      projects = await projectService.listProjects();
    }
    if (projects.isEmpty) {
      throw const ConfigException(
        'No GitLab projects visible to this token.',
      );
    }
    return _promptProjectChoice(projects);
  }

  Future<GitlabProject> _promptProjectChoice(
    List<GitlabProject> projects,
  ) async {
    final limit = projects.length > 15 ? 15 : projects.length;
    terminal.writeln('Select a GitLab project:');
    for (var i = 0; i < limit; i++) {
      final project = projects[i];
      terminal.writeln(
        '  [${i + 1}] ${project.pathWithNamespace} (id: ${project.id})',
      );
    }
    final answer = terminal.prompt('Enter number', defaultValue: '1');
    final index = int.tryParse(answer ?? '1') ?? 1;
    if (index < 1 || index > limit) {
      throw const ConfigException('Invalid project selection.');
    }
    return projects[index - 1];
  }

  Future<String> _resolveBranch(
    SetupOptions options,
    MobileDeployConfig config,
  ) async {
    if (options.branch != null && options.branch!.trim().isNotEmpty) {
      return options.branch!.trim();
    }
    if (!options.interactive) {
      return config.gitlab.branch;
    }
    final value = terminal.prompt(
      'Deployment branch',
      defaultValue: config.gitlab.branch,
    );
    return (value == null || value.trim().isEmpty)
        ? config.gitlab.branch
        : value.trim();
  }

  Future<MobileDeployConfig> _configureDeploymentSettings({
    required SetupOptions options,
    required MobileDeployConfig config,
    required ProjectInfo project,
  }) async {
    var android = config.deployment.android;
    var ios = config.deployment.ios;

    if (android.enabled) {
      android = _resolveAndroidSettings(
        options: options,
        android: android,
        flavors: project.android.flavors,
      );
    }

    if (ios.enabled) {
      ios = _resolveIosSettings(
        options: options,
        ios: ios,
        schemes: project.ios.schemes,
      );
    }

    return config.copyWith(
      deployment: config.deployment.copyWith(android: android, ios: ios),
    );
  }

  AndroidDeploymentConfig _resolveAndroidSettings({
    required SetupOptions options,
    required AndroidDeploymentConfig android,
    required List<String> flavors,
  }) {
    var next = android;

    final flavorFlag = options.androidFlavor?.trim();
    if (flavorFlag != null && flavorFlag.isNotEmpty) {
      next = next.copyWith(flavor: flavorFlag);
    } else if (options.interactive && flavors.length > 1) {
      final current = next.flavor;
      final found = current == null ? -1 : flavors.indexOf(current);
      final defaultIndex = found < 0 ? 0 : found;
      final chosen = terminal.choose(
        'Select Android product flavor:',
        choices: flavors,
        defaultIndex: defaultIndex,
      );
      if (chosen != null) {
        next = next.copyWith(flavor: chosen);
      }
    }

    AndroidDistribution? distribution;
    final distFlag = options.androidDistribution?.trim();
    if (distFlag != null && distFlag.isNotEmpty) {
      distribution = AndroidDistribution.parse(distFlag);
    } else if (options.interactive) {
      final tracks = AndroidDistribution.values.map((e) => e.toYaml()).toList();
      final found = tracks.indexOf(next.distribution.toYaml());
      final defaultIndex = found < 0 ? 0 : found;
      final chosen = terminal.choose(
        'Select Google Play track:',
        choices: tracks,
        defaultIndex: defaultIndex,
      );
      if (chosen != null) {
        distribution = AndroidDistribution.parse(chosen);
      }
    }

    if (distribution != null) {
      next = next.copyWith(
        distribution: distribution,
        lane: distribution.defaultLane,
      );
    }

    return next;
  }

  IosDeploymentConfig _resolveIosSettings({
    required SetupOptions options,
    required IosDeploymentConfig ios,
    required List<String> schemes,
  }) {
    var next = ios;

    final schemeFlag = options.iosScheme?.trim();
    if (schemeFlag != null && schemeFlag.isNotEmpty) {
      next = next.copyWith(scheme: schemeFlag);
    } else if (options.interactive && schemes.length > 1) {
      final found = schemes.indexOf(next.scheme);
      final defaultIndex = found < 0 ? 0 : found;
      final chosen = terminal.choose(
        'Select iOS Xcode scheme:',
        choices: schemes,
        defaultIndex: defaultIndex,
      );
      if (chosen != null) {
        next = next.copyWith(scheme: chosen);
      }
    }

    if (options.testflightGroups != null) {
      next = next.copyWith(testflightGroups: options.testflightGroups!);
    } else if (options.interactive) {
      final current = next.testflightGroups.join(', ');
      final answer = terminal.prompt(
        'TestFlight groups (comma-separated, optional)',
        defaultValue: current.isEmpty ? null : current,
      );
      if (answer != null && answer.trim().isNotEmpty) {
        next = next.copyWith(
          testflightGroups: answer
              .split(',')
              .map((part) => part.trim())
              .where((part) => part.isNotEmpty)
              .toList(growable: false),
        );
      }
    }

    return next;
  }

  Future<List<VariableProvisionResult>> _provisionVariables({
    required SetupOptions options,
    required MobileDeployConfig config,
    required int projectId,
    required GitlabVariableService variableService,
  }) async {
    if (options.skipVariables) {
      terminal.muted('Skipping variable provisioning (--skip-variables).');
      return const [];
    }

    final desired = <GitlabVariable>[];

    if (config.deployment.android.enabled) {
      final androidValue = await _resolveSecretValue(
        options: options,
        key: 'GOOGLE_PLAY_JSON_KEY',
        filePath: options.androidKeyPath,
        promptLabel: 'Path to Google Play JSON key file (leave empty to skip)',
        isFile: true,
      );
      if (androidValue != null) {
        desired.add(
          GitlabVariable(
            key: 'GOOGLE_PLAY_JSON_KEY',
            value: androidValue,
            variableType: 'file',
            protected: true,
            masked: false,
            description: 'Google Play service account JSON (file variable)',
          ),
        );
      }

      final keystore = await _resolveSecretValue(
        options: options,
        key: 'ANDROID_KEYSTORE',
        filePath: options.androidKeystorePath,
        promptLabel:
            'Path to Android upload keystore (.jks/.keystore, leave empty to skip)',
        isFile: true,
        // .jks/.keystore are binary; GitLab file vars store text, so we
        // base64-encode and decode in the generated CI job.
        binaryBase64: true,
      );
      if (keystore != null) {
        desired.add(
          GitlabVariable(
            key: 'ANDROID_KEYSTORE',
            value: keystore,
            variableType: 'file',
            protected: true,
            masked: false,
            description:
                'Android upload keystore (base64 file variable; CI decodes it)',
          ),
        );
      }

      final storePassword = await _resolveSecretValue(
        options: options,
        key: 'ANDROID_KEYSTORE_PASSWORD',
        directValue: options.androidKeystorePassword,
        promptLabel: 'Android keystore password (leave empty to skip)',
      );
      if (storePassword != null) {
        desired.add(
          GitlabVariable(
            key: 'ANDROID_KEYSTORE_PASSWORD',
            value: storePassword,
            protected: true,
            masked: true,
          ),
        );
      }

      final keyAlias = await _resolveSecretValue(
        options: options,
        key: 'ANDROID_KEY_ALIAS',
        directValue: options.androidKeyAlias,
        promptLabel: 'Android key alias (leave empty to skip)',
      );
      if (keyAlias != null) {
        desired.add(
          GitlabVariable(
            key: 'ANDROID_KEY_ALIAS',
            value: keyAlias,
            protected: true,
            masked: true,
          ),
        );
      }

      final keyPassword = await _resolveSecretValue(
        options: options,
        key: 'ANDROID_KEY_PASSWORD',
        directValue: options.androidKeyPassword,
        promptLabel: 'Android key password (leave empty to skip)',
      );
      if (keyPassword != null) {
        desired.add(
          GitlabVariable(
            key: 'ANDROID_KEY_PASSWORD',
            value: keyPassword,
            protected: true,
            masked: true,
          ),
        );
      }
    }

    if (config.deployment.ios.enabled) {
      final keyId = await _resolveSecretValue(
        options: options,
        key: 'APP_STORE_CONNECT_API_KEY_ID',
        directValue: options.iosKeyId,
        promptLabel: 'App Store Connect API Key ID (leave empty to skip)',
      );
      if (keyId != null) {
        desired.add(
          GitlabVariable(
            key: 'APP_STORE_CONNECT_API_KEY_ID',
            value: keyId,
            protected: true,
            masked: true,
          ),
        );
      }

      final issuerId = await _resolveSecretValue(
        options: options,
        key: 'APP_STORE_CONNECT_API_ISSUER_ID',
        directValue: options.iosIssuerId,
        promptLabel: 'App Store Connect Issuer ID (leave empty to skip)',
      );
      if (issuerId != null) {
        desired.add(
          GitlabVariable(
            key: 'APP_STORE_CONNECT_API_ISSUER_ID',
            value: issuerId,
            protected: true,
            masked: true,
          ),
        );
      }

      final iosKey = await _resolveSecretValue(
        options: options,
        key: 'APP_STORE_CONNECT_API_KEY',
        filePath: options.iosKeyPath,
        promptLabel:
            'Path to App Store Connect .p8 key file (leave empty to skip)',
        isFile: true,
      );
      if (iosKey != null) {
        desired.add(
          GitlabVariable(
            key: 'APP_STORE_CONNECT_API_KEY',
            value: iosKey,
            variableType: 'file',
            protected: true,
            masked: false,
            description: 'App Store Connect API private key (.p8)',
          ),
        );
      }

      final matchUrl = await _resolveSecretValue(
        options: options,
        key: 'MATCH_GIT_URL',
        directValue: options.matchGitUrl,
        promptLabel:
            'Fastlane Match git URL (certs repo, leave empty to skip)',
        obscure: false,
      );
      if (matchUrl != null) {
        desired.add(
          GitlabVariable(
            key: 'MATCH_GIT_URL',
            value: matchUrl,
            protected: true,
            masked: false,
            description: 'Fastlane Match certificates git repository URL',
          ),
        );
      }

      final matchPassword = await _resolveSecretValue(
        options: options,
        key: 'MATCH_PASSWORD',
        directValue: options.matchPassword,
        promptLabel: 'Fastlane Match encryption password (leave empty to skip)',
      );
      if (matchPassword != null) {
        desired.add(
          GitlabVariable(
            key: 'MATCH_PASSWORD',
            value: matchPassword,
            protected: true,
            masked: true,
          ),
        );
      }
    }

    if (desired.isEmpty) {
      terminal.muted('No CI variables provided to provision.');
      return const [];
    }

    if (options.dryRun) {
      return [
        for (final variable in desired)
          VariableProvisionResult(
            key: variable.key,
            action: VariableProvisionAction.skipped,
          ),
      ];
    }

    final results = <VariableProvisionResult>[];
    for (final variable in desired) {
      results.add(
        await variableService.ensureVariable(
          projectId,
          variable,
          forceValueUpdate: true,
        ),
      );
    }
    return results;
  }

  Future<String?> _resolveSecretValue({
    required SetupOptions options,
    required String key,
    required String promptLabel,
    String? filePath,
    String? directValue,
    bool isFile = false,
    bool binaryBase64 = false,
    bool obscure = true,
  }) async {
    if (directValue != null && directValue.trim().isNotEmpty) {
      return directValue.trim();
    }
    if (filePath != null && filePath.trim().isNotEmpty) {
      return _readSecretFile(
        key: key,
        path: filePath.trim(),
        binaryBase64: binaryBase64,
      );
    }
    if (!options.interactive || options.dryRun) {
      return null;
    }

    if (isFile) {
      final path = terminal.prompt(promptLabel);
      if (path == null || path.trim().isEmpty) {
        return null;
      }
      return _readSecretFile(
        key: key,
        path: path.trim(),
        binaryBase64: binaryBase64,
      );
    }

    final value = obscure
        ? terminal.promptSecret(promptLabel)
        : terminal.prompt(promptLabel);
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return value.trim();
  }

  String _readSecretFile({
    required String key,
    required String path,
    required bool binaryBase64,
  }) {
    if (!_fs.isFile(path)) {
      throw IoException(
        'Unable to read secret file for $key.',
        details: 'File not found: $path',
      );
    }

    if (binaryBase64) {
      final bytes = _fs.readAsBytes(path);
      if (bytes == null) {
        throw IoException(
          'Unable to read secret file for $key.',
          details: 'Could not read binary file: $path',
        );
      }
      return base64Encode(bytes);
    }

    final contents = _fs.readAsString(path);
    if (contents == null) {
      throw IoException(
        'Unable to read secret file for $key.',
        details:
            'Could not read as text: $path. For binary files such as '
            '.jks/.keystore the CLI base64-encodes them automatically.',
      );
    }
    return contents;
  }

  Future<bool> _commitGeneratedFiles(String root) async {
    final add = await _process.run(
      'git',
      ['add', '.gitlab-ci.yml', 'fastlane', 'mobile_deploy.yaml'],
      workingDirectory: root,
    );
    if (add.exitCode != 0) {
      terminal.warn('git add failed; commit skipped.');
      return false;
    }
    final commit = await _process.run(
      'git',
      ['commit', '-m', 'chore: configure mobile-deploy CI/CD'],
      workingDirectory: root,
    );
    if (commit.exitCode != 0) {
      terminal.warn('git commit failed (maybe nothing to commit).');
      return false;
    }
    terminal.success('Created git commit for generated files.');
    return true;
  }
}
