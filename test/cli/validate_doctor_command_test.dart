import 'dart:io';

import 'package:logging/logging.dart';
import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../helpers/fixture_path.dart';
import '../helpers/memory_io.dart';

void main() {
  late MemorySink out;
  late MemorySink err;
  late Terminal terminal;
  late AppLogger logger;
  late Directory tempDir;
  late MemoryCredentialStore store;
  late FakeProcessRunner process;

  setUp(() async {
    out = MemorySink();
    err = MemorySink();
    terminal = Terminal(out: out, err: err, color: false);
    logger = AppLogger(terminal: terminal, sink: out, level: Level.WARNING);
    store = MemoryCredentialStore();
    process = FakeProcessRunner({
      'flutter': (args, cwd) => ProcessResult(0, 0, 'Flutter 3.47.0\n', ''),
      'dart': (args, cwd) => ProcessResult(0, 0, 'Dart 3.13.7\n', ''),
      'git': (args, cwd) {
        final key = args.join(' ');
        if (key.contains('--version')) {
          return ProcessResult(0, 0, 'git version 2.45.0\n', '');
        }
        if (key.contains('is-inside-work-tree')) {
          return ProcessResult(0, 0, 'true\n', '');
        }
        if (key.contains('abbrev-ref')) {
          return ProcessResult(0, 0, 'main\n', '');
        }
        if (key.contains('remote get-url')) {
          return ProcessResult(
            0,
            0,
            'https://gitlab.com/acme/foodapp.git\n',
            '',
          );
        }
        return ProcessResult(0, 0, '', '');
      },
      'fastlane': (args, cwd) => ProcessResult(1, 1, '', 'missing'),
    });
    tempDir = await Directory.systemTemp.createTemp('mobile_deploy_validate_');
    await _copyFixture(fixturePath('flutter_basic'), tempDir.path);
  });

  tearDown(() async {
    await logger.dispose();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<int> run(List<String> args) {
    return runMobileDeploy(
      args,
      terminal: terminal,
      logger: logger,
      credentialStore: store,
      detectionService: ProjectDetectionService(processRunner: process),
      validationService: ValidationService(processRunner: process),
      diagnosticService: DiagnosticService(processRunner: process),
    );
  }

  test('validate prints results after init', () async {
    expect(await run(['init', '-C', tempDir.path]), ExitCodes.success);
    out = MemorySink();
    err = MemorySink();
    terminal = Terminal(out: out, err: err, color: false);

    final code = await run(['validate', '-C', tempDir.path]);
    expect(out.toString(), contains('Validation Results'));
    expect(out.toString(), contains('Flutter'));
    expect(code == ExitCodes.success || code == ExitCodes.config, isTrue);
  });

  test('doctor is read-only and exits successfully', () async {
    final code = await run(['doctor', '-C', tempDir.path]);
    expect(code, ExitCodes.success);
    expect(out.toString(), contains('Doctor'));
    expect(out.toString(), contains('read-only'));
    expect(out.toString(), contains('Summary:'));
    expect(
      File(p.join(tempDir.path, 'mobile_deploy.yaml')).existsSync(),
      isFalse,
    );
  });

  test('doctor --strict fails when diagnostics have failures', () async {
    final code = await run(['doctor', '--strict', '-C', tempDir.path]);
    expect(code, ExitCodes.config);
    expect(out.toString(), contains('Summary:'));
  });
}

Future<void> _copyFixture(String source, String destination) async {
  final root = Directory(source);
  await for (final entity in root.list(recursive: true, followLinks: false)) {
    final relative = p.relative(entity.path, from: source);
    final target = p.join(destination, relative);
    if (entity is Directory) {
      await Directory(target).create(recursive: true);
    } else if (entity is File) {
      await File(target).parent.create(recursive: true);
      await entity.copy(target);
    }
  }
}
