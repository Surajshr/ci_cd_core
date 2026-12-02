import 'dart:io';

import 'package:logging/logging.dart';
import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:test/test.dart';

import '../helpers/fixture_path.dart';
import '../helpers/memory_io.dart';

void main() {
  late MemorySink out;
  late MemorySink err;
  late Terminal terminal;
  late AppLogger logger;

  setUp(() {
    out = MemorySink();
    err = MemorySink();
    terminal = Terminal(out: out, err: err, color: false);
    logger = AppLogger(terminal: terminal, sink: out, level: Level.WARNING);
  });

  tearDown(() async {
    await logger.dispose();
  });

  test('status prints inspection summary for a Flutter fixture', () async {
    final root = fixturePath('flutter_basic');
    final detection = ProjectDetectionService(
      processRunner: FakeProcessRunner({
        'git': (args, cwd) {
          final key = args.join(' ');
          if (key.startsWith('rev-parse --is-inside-work-tree')) {
            return ProcessResult(0, 0, 'true\n', '');
          }
          if (key.startsWith('rev-parse --show-toplevel')) {
            return ProcessResult(0, 0, '$cwd\n', '');
          }
          if (key.startsWith('rev-parse --abbrev-ref')) {
            return ProcessResult(0, 0, 'main\n', '');
          }
          if (key.startsWith('remote get-url')) {
            return ProcessResult(
              0,
              0,
              'https://gitlab.com/acme/foodapp.git\n',
              '',
            );
          }
          return ProcessResult(0, 0, '', '');
        },
      }),
    );

    final code = await runMobileDeploy(
      ['status', '--directory', root],
      terminal: terminal,
      logger: logger,
      detectionService: detection,
    );

    expect(code, ExitCodes.success);
    expect(out.toString(), contains('Name: foodapp'));
    expect(out.toString(), contains('Package: com.example.foodapp'));
    expect(out.toString(), contains('Deploy readiness:'));
    expect(out.toString(), contains('Ready:'));
  });

  test('status fails for non-Flutter directory', () async {
    final root = fixturePath('not_flutter');
    final code = await runMobileDeploy(
      ['status', '-C', root],
      terminal: terminal,
      logger: logger,
      detectionService: ProjectDetectionService(
        processRunner: FakeProcessRunner({
          'git': (args, cwd) => ProcessResult(1, 128, '', 'missing'),
        }),
      ),
    );

    expect(code, ExitCodes.config);
    expect(err.toString(), contains('No Flutter project detected'));
  });
}
