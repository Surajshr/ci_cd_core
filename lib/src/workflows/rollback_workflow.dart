import '../core/errors/app_exception.dart';
import '../core/terminal/terminal.dart';
import '../integrations/gitlab/gitlab_auth_service.dart';
import '../integrations/gitlab/gitlab_client.dart';
import '../integrations/gitlab/gitlab_models/gitlab_pipeline.dart';
import '../integrations/gitlab/gitlab_pipeline_service.dart';
import '../models/rollback_result.dart';
import '../services/configuration_service.dart';
import '../services/project_detection_service.dart';

/// Options for pipeline rollback helpers.
class RollbackOptions {
  const RollbackOptions({
    this.directory,
    this.dryRun = false,
    this.pipelineId,
    this.cancel = false,
    this.ref,
  });

  final String? directory;
  final bool dryRun;

  /// Explicit pipeline id. When null, the latest matching pipeline is used.
  final int? pipelineId;

  /// Cancel a running pipeline instead of retrying a failed one.
  final bool cancel;

  /// Optional ref filter when selecting the latest pipeline.
  final String? ref;
}

/// Pipeline-level rollback helpers (retry / cancel).
///
/// Store-level Play/TestFlight version demotion is **not** automated — those
/// require Console / App Store Connect actions outside this CLI.
class RollbackWorkflow {
  RollbackWorkflow({
    required this.terminal,
    required this.detectionService,
    required this.configurationService,
    required this.gitlabAuthService,
    this._clientProvider,
  });

  final Terminal terminal;
  final ProjectDetectionService detectionService;
  final ConfigurationService configurationService;
  final GitlabAuthService gitlabAuthService;
  final Future<GitlabClient> Function()? _clientProvider;

  Future<RollbackResult> run(RollbackOptions options) async {
    final steps = <String>[];

    terminal.warn(
      'This helper retries or cancels GitLab pipelines. '
      'It does not demote Play tracks or expire TestFlight builds.',
    );

    terminal.heading('1. Load project config');
    final project = await detectionService.detectFlutterProject(
      directory: options.directory,
    );
    final root = options.directory ?? project.rootPath;
    final config = configurationService.tryLoad(directory: root);
    if (config == null) {
      throw const ConfigException(
        'mobile_deploy.yaml not found.',
        details: 'Run: mobile-deploy init && mobile-deploy setup',
      );
    }
    final projectId = config.gitlab.projectId;
    if (projectId == null) {
      throw const ConfigException(
        'gitlab.project_id is not set.',
        details: 'Run: mobile-deploy setup',
      );
    }
    steps.add('Loaded config for project_id $projectId');

    terminal.heading('2. GitLab authentication');
    if (!await gitlabAuthService.isLoggedIn()) {
      throw const AuthException(
        'Not authenticated with GitLab.',
        details: 'Run: mobile-deploy auth login',
      );
    }
    final session = await gitlabAuthService.validateStoredSession();
    terminal.success('Authenticated as ${session.user.username}');
    steps.add('GitLab authenticated as ${session.user.username}');

    final provider = _clientProvider;
    final client = provider != null
        ? await provider()
        : await gitlabAuthService.createAuthenticatedClient();
    try {
      final pipelines = GitlabPipelineService(client);
      final ref = (options.ref ?? config.gitlab.branch).trim();

      terminal.heading('3. Resolve pipeline');
      final target = await _resolvePipeline(
        pipelines: pipelines,
        projectId: projectId,
        pipelineId: options.pipelineId,
        ref: ref,
        preferFailed: !options.cancel,
      );
      terminal.writeln(
        'Pipeline #${target.iid} (id: ${target.id}) '
        'status=${target.status} ref=${target.ref}',
      );
      if (target.webUrl != null && target.webUrl!.isNotEmpty) {
        terminal.writeln('URL: ${target.webUrl}');
      }
      steps.add('Resolved pipeline #${target.iid}');

      final action = options.cancel ? 'cancel' : 'retry';
      if (options.dryRun) {
        terminal.heading('4. Dry-run summary');
        terminal.writeln('Would $action pipeline #${target.iid}');
        steps.add('Dry-run only; pipeline not modified');
        return RollbackResult(
          action: action,
          steps: steps,
          dryRun: true,
          pipeline: target,
        );
      }

      terminal.heading('4. ${options.cancel ? 'Cancel' : 'Retry'} pipeline');
      final GitlabPipeline result;
      if (options.cancel) {
        result = await pipelines.cancelPipeline(
          projectId: projectId,
          pipelineId: target.id,
        );
        terminal.success(
          'Canceled pipeline #${result.iid} (status: ${result.status}).',
        );
        steps.add('Canceled pipeline #${result.iid}');
      } else {
        result = await pipelines.retryPipeline(
          projectId: projectId,
          pipelineId: target.id,
        );
        terminal.success(
          'Retried pipeline #${result.iid} (status: ${result.status}).',
        );
        if (result.webUrl != null && result.webUrl!.isNotEmpty) {
          terminal.writeln('URL: ${result.webUrl}');
        }
        steps.add('Retried pipeline #${result.iid}');
      }

      return RollbackResult(
        action: action,
        steps: steps,
        dryRun: false,
        pipeline: result,
      );
    } finally {
      client.close();
    }
  }

  Future<GitlabPipeline> _resolvePipeline({
    required GitlabPipelineService pipelines,
    required int projectId,
    required int? pipelineId,
    required String ref,
    required bool preferFailed,
  }) async {
    if (pipelineId != null) {
      return pipelines.getPipeline(projectId, pipelineId);
    }

    final listed = await pipelines.listPipelines(
      projectId,
      ref: ref.isEmpty ? null : ref,
      perPage: 20,
    );
    if (listed.isEmpty) {
      throw ConfigException(
        'No pipelines found${ref.isEmpty ? '' : ' for ref "$ref"'}.',
        details: 'Pass --pipeline-id <id> or deploy first.',
      );
    }

    if (preferFailed) {
      final failed = listed.where((p) {
        final status = p.status.trim().toLowerCase();
        return status == 'failed' ||
            status == 'canceled' ||
            status == 'cancelled';
      }).toList(growable: false);
      if (failed.isNotEmpty) {
        return failed.first;
      }
    } else {
      final running = listed.where((p) {
        final status = p.status.trim().toLowerCase();
        return status == 'running' ||
            status == 'pending' ||
            status == 'created' ||
            status == 'waiting_for_resource' ||
            status == 'preparing';
      }).toList(growable: false);
      if (running.isNotEmpty) {
        return running.first;
      }
    }

    return listed.first;
  }
}
