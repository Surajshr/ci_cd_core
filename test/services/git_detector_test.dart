import 'dart:io';

import 'package:mobile_deploy/src/core/filesystem/app_file_system.dart';
import 'package:mobile_deploy/src/core/process/process_runner.dart';
import 'package:mobile_deploy/src/models/project_info.dart';
import 'package:mobile_deploy/src/services/detection/git_detector.dart';
import 'package:test/test.dart';

void main() {
  group('classifyRemote', () {
    test('detects GitLab.com HTTPS', () {
      expect(
        GitDetector.classifyRemote('https://gitlab.com/group/repo.git'),
        GitHost.gitlab,
      );
    });

    test('detects self-hosted GitLab SSH', () {
      expect(
        GitDetector.classifyRemote('git@gitlab.example.com:group/repo.git'),
        GitHost.gitlab,
      );
    });

    test('detects GitHub', () {
      expect(
        GitDetector.classifyRemote('git@github.com:org/repo.git'),
        GitHost.github,
      );
    });

    test('returns unknown for empty remote', () {
      expect(GitDetector.classifyRemote(null), GitHost.unknown);
    });
  });

  test('detects repository metadata via git commands', () async {
    final fs = MemoryFileSystem(directories: {'app', 'app/.git'});
    final process = FakeProcessRunner({
      'git': (args, cwd) {
        final key = args.join(' ');
        switch (key) {
          case 'rev-parse --show-toplevel':
            return ProcessResult(0, 0, '/repo/app\n', '');
          case 'rev-parse --abbrev-ref HEAD':
            return ProcessResult(0, 0, 'develop\n', '');
          case 'remote get-url origin':
            return ProcessResult(
              0,
              0,
              'https://gitlab.com/acme/foodapp.git\n',
              '',
            );
          case 'status --porcelain':
            return ProcessResult(0, 0, ' M lib/main.dart\n', '');
          default:
            return ProcessResult(0, 0, '', '');
        }
      },
    });

    final info = await GitDetector(fs, process).detect('app');
    expect(info.detected, isTrue);
    expect(info.currentBranch, 'develop');
    expect(info.host, GitHost.gitlab);
    expect(info.isDirty, isTrue);
    expect(info.remoteUrl, 'https://gitlab.com/acme/foodapp.git');
  });

  test('returns absent when not a git repository', () async {
    final fs = MemoryFileSystem(directories: {'app'});
    final process = FakeProcessRunner({
      'git': (args, cwd) => ProcessResult(1, 128, '', 'not a git repository'),
    });

    final info = await GitDetector(fs, process).detect('app');
    expect(info.detected, isFalse);
  });
}
