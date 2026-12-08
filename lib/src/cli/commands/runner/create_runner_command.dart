import '../../../core/errors/app_exception.dart';
import '../../../core/errors/exit_codes.dart';
import '../../../integrations/gitlab/gitlab_exceptions.dart';
import '../../../integrations/gitlab/gitlab_runner_service.dart';
import '../base_command.dart';

/// Creates a GitLab runner config via API and prints Mac register steps.
class CreateRunnerCommand extends MobileDeployCommand {
  CreateRunnerCommand(super.context) {
    argParser
      ..addOption(
        'directory',
        abbr: 'C',
        help: 'Project directory (defaults to current directory).',
      )
      ..addOption(
        'project-id',
        help: 'GitLab project id (defaults to mobile_deploy.yaml).',
      )
      ..addOption(
        'group-id',
        help: 'Create a group runner instead of a project runner.',
      )
      ..addOption(
        'platform',
        allowed: ['ios', 'android', 'both'],
        defaultsTo: 'ios',
        help: 'Default tags: ios→macos, android→linux, both→macos+linux.',
      )
      ..addOption(
        'tags',
        help: 'Comma-separated runner tags (overrides --platform defaults).',
      )
      ..addOption(
        'description',
        help: 'Runner description in GitLab.',
      )
      ..addFlag(
        'dry-run',
        negatable: false,
        help: 'Show what would be created without calling GitLab.',
      );
  }

  @override
  final String name = 'create';

  @override
  final String description =
      'Create a GitLab runner config and print register commands for the Mac.';

  @override
  Future<int> run() async {
    final platform = argResults?['platform'] as String? ?? 'ios';
    final tagsRaw = argResults?['tags'] as String?;
    final tags = _resolveTags(platform: platform, tagsRaw: tagsRaw);

    final groupIdRaw = argResults?['group-id'] as String?;
    final groupId = groupIdRaw == null ? null : int.tryParse(groupIdRaw);
    if (groupIdRaw != null && groupId == null) {
      terminal.error('--group-id must be an integer.');
      return ExitCodes.usage;
    }

    final projectIdRaw = argResults?['project-id'] as String?;
    var projectId =
        projectIdRaw == null ? null : int.tryParse(projectIdRaw);
    if (projectIdRaw != null && projectId == null) {
      terminal.error('--project-id must be an integer.');
      return ExitCodes.usage;
    }

    final directory = argResults?['directory'] as String?;
    if (groupId == null && projectId == null) {
      final config =
          context.configurationService.tryLoad(directory: directory);
      projectId = config?.gitlab.projectId;
      if (projectId == null) {
        throw const ConfigException(
          'gitlab.project_id is not set.',
          details:
              'Run setup first, or pass --project-id / --group-id.',
        );
      }
    }

    final descriptionFlag = (argResults?['description'] as String?)?.trim();
    final description = (descriptionFlag != null && descriptionFlag.isNotEmpty)
        ? descriptionFlag
        : 'mobile-deploy-${tags.join('-')}';

    final dryRun = argResults?['dry-run'] as bool? ?? false;

    terminal.heading('GitLab runner create');
    terminal.writeln(
      groupId != null
          ? 'Type: group_type (group_id: $groupId)'
          : 'Type: project_type (project_id: $projectId)',
    );
    terminal.writeln('Description: $description');
    terminal.writeln('Tags: ${tags.join(', ')}');
    terminal.writeln();
    terminal.warn(
      'Your PAT needs the create_runner scope '
      '(User Settings → Personal access tokens).',
    );
    terminal.warn(
      'This only creates the runner in GitLab. '
      'You still install/register gitlab-runner on the Mac manually.',
    );

    if (dryRun) {
      terminal.success('Dry-run only; runner not created.');
      return ExitCodes.success;
    }

    if (!await context.gitlabAuthService.isLoggedIn()) {
      throw const AuthException(
        'Not authenticated with GitLab.',
        details: 'Run: mobile-deploy auth login --host <your-gitlab>',
      );
    }

    final session = await context.gitlabAuthService.validateStoredSession();
    final baseUrl = session.baseUrl;
    terminal.success('Authenticated as ${session.user.username}');

    final client = await context.gitlabAuthService.createAuthenticatedClient();
    try {
      final runners = GitlabRunnerService(client);
      final created = groupId != null
          ? await runners.createGroupRunner(
              groupId: groupId,
              description: description,
              tags: tags,
            )
          : await runners.createProjectRunner(
              projectId: projectId!,
              description: description,
              tags: tags,
            );

      terminal.writeln();
      terminal.success('Created runner #${created.id}');
      terminal.writeln();
      terminal.heading('One-time runner token (save now — not shown again)');
      // Intentionally printed once for the operator; do not log this value.
      terminal.writeln(created.token);
      terminal.writeln();
      terminal.heading('On the Mac (after installing gitlab-runner + Xcode/Flutter/Fastlane)');
      final url = baseUrl.replaceAll(RegExp(r'/+$'), '');
      terminal.writeln('gitlab-runner register \\');
      terminal.writeln('  --non-interactive \\');
      terminal.writeln('  --url "$url/" \\');
      terminal.writeln('  --token "${created.token}" \\');
      terminal.writeln('  --executor "shell" \\');
      terminal.writeln('  --description "$description"');
      terminal.writeln();
      terminal.writeln('Then start the service, for example:');
      terminal.writeln('  brew services start gitlab-runner');
      terminal.writeln('  # or: gitlab-runner start');
      terminal.writeln();
      terminal.muted(
        'mobile-deploy iOS jobs use tag "macos"; Android jobs use "linux".',
      );
      return ExitCodes.success;
    } on GitlabForbiddenException {
      throw const AuthException(
        'GitLab forbade creating a runner.',
        details:
            'Use a PAT with create_runner scope and Maintainer+ on the project '
            '(Owner for group runners).',
      );
    } finally {
      client.close();
    }
  }

  List<String> _resolveTags({
    required String platform,
    required String? tagsRaw,
  }) {
    if (tagsRaw != null && tagsRaw.trim().isNotEmpty) {
      return tagsRaw
          .split(',')
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList(growable: false);
    }
    switch (platform) {
      case 'android':
        return const ['linux'];
      case 'both':
        return const ['macos', 'linux'];
      case 'ios':
      default:
        return const ['macos', 'ios'];
    }
  }
}
