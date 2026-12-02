import 'dart:io';

/// Abstraction over process execution for Git and tool probes.
abstract class ProcessRunner {
  /// Runs [executable] with [arguments].
  Future<ProcessResult> run(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
  });
}

/// Production runner using [Process.run].
class IoProcessRunner implements ProcessRunner {
  const IoProcessRunner();

  @override
  Future<ProcessResult> run(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
  }) {
    return Process.run(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      runInShell: Platform.isWindows,
      stdoutEncoding: const SystemEncoding(),
      stderrEncoding: const SystemEncoding(),
    );
  }
}

/// Scripted process runner for tests.
class FakeProcessRunner implements ProcessRunner {
  FakeProcessRunner(this._handlers);

  final Map<String, ProcessResult Function(List<String> args, String? cwd)>
      _handlers;

  @override
  Future<ProcessResult> run(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
  }) async {
    final handler = _handlers[executable];
    if (handler == null) {
      return ProcessResult(1, 127, '', 'executable not found: $executable');
    }
    return handler(arguments, workingDirectory);
  }
}
