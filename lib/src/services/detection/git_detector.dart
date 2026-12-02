import 'dart:io';

import '../../core/filesystem/app_file_system.dart';
import '../../core/process/process_runner.dart';
import '../../models/project_info.dart';

/// Detects Git repository state and GitLab remotes.
class GitDetector {
  const GitDetector(this._fs, this._process);

  final AppFileSystem _fs;
  final ProcessRunner _process;

  Future<GitProjectInfo> detect(String projectRoot) async {
    final gitDir = _fs.join(projectRoot, '.git');
    final hasGitDir = _fs.exists(gitDir);
    if (!hasGitDir) {
      // Still try git commands in case of worktrees / alternate layouts.
      final probe = await _git(projectRoot, ['rev-parse', '--is-inside-work-tree']);
      if (!_ok(probe) || probe.stdout.toString().trim() != 'true') {
        return GitProjectInfo.absent;
      }
    }

    final root = await _gitStdout(projectRoot, ['rev-parse', '--show-toplevel']);
    final branch = await _gitStdout(projectRoot, ['rev-parse', '--abbrev-ref', 'HEAD']);
    final remote = await _gitStdout(projectRoot, ['remote', 'get-url', 'origin']);
    final status = await _git(projectRoot, ['status', '--porcelain']);
    final isDirty = _ok(status) && status.stdout.toString().trim().isNotEmpty;

    return GitProjectInfo(
      detected: true,
      rootPath: root ?? projectRoot,
      currentBranch: branch,
      remoteUrl: remote,
      host: classifyRemote(remote),
      isDirty: isDirty,
    );
  }

  /// Classifies a Git remote URL into a known host.
  static GitHost classifyRemote(String? remoteUrl) {
    if (remoteUrl == null || remoteUrl.trim().isEmpty) {
      return GitHost.unknown;
    }

    final normalized = remoteUrl.trim().toLowerCase();
    final host = _extractHost(normalized);
    if (host == null) {
      return GitHost.other;
    }

    if (host == 'gitlab.com' ||
        host.startsWith('gitlab.') ||
        host.contains('.gitlab.')) {
      return GitHost.gitlab;
    }
    if (host == 'github.com' || host.startsWith('github.')) {
      return GitHost.github;
    }
    if (host.contains('bitbucket')) {
      return GitHost.bitbucket;
    }

    // Self-hosted GitLab often uses paths like git@gitlab.company.com
    // already handled above. Remaining remotes are "other".
    return GitHost.other;
  }

  static String? _extractHost(String remoteUrl) {
    // SSH: git@host:group/repo.git
    final ssh = RegExp(r'^git@([^:]+):').firstMatch(remoteUrl);
    if (ssh != null) {
      return ssh.group(1);
    }

    // SSH alternate: ssh://git@host/group/repo.git
    final sshUri = RegExp(r'^ssh://(?:git@)?([^/]+)').firstMatch(remoteUrl);
    if (sshUri != null) {
      return sshUri.group(1)?.split(':').first;
    }

    // HTTPS
    final uri = Uri.tryParse(remoteUrl);
    if (uri != null && uri.host.isNotEmpty) {
      return uri.host;
    }
    return null;
  }

  Future<ProcessResult> _git(String cwd, List<String> args) {
    return _process.run('git', args, workingDirectory: cwd);
  }

  Future<String?> _gitStdout(String cwd, List<String> args) async {
    final result = await _git(cwd, args);
    if (!_ok(result)) {
      return null;
    }
    final value = result.stdout.toString().trim();
    return value.isEmpty ? null : value;
  }

  bool _ok(ProcessResult result) => result.exitCode == 0;
}
