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

  setUp(() async {
    out = MemorySink();
    err = MemorySink();
    terminal = Terminal(out: out, err: err, color: false);
    logger = AppLogger(terminal: terminal, sink: out, level: Level.WARNING);
    tempDir = await Directory.systemTemp.createTemp('mobile_deploy_init_');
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
      detectionService: ProjectDetectionService(
        processRunner: FakeProcessRunner({
          'git': (args, cwd) {
            final key = args.join(' ');
            if (key.contains('is-inside-work-tree')) {
              return ProcessResult(0, 0, 'true\n', '');
            }
            if (key.contains('show-toplevel')) {
              return ProcessResult(0, 0, '$cwd\n', '');
            }
            if (key.contains('abbrev-ref')) {
              return ProcessResult(0, 0, 'develop\n', '');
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
        }),
      ),
    );
  }

  test('init creates mobile_deploy.yaml from detection', () async {
    final code = await run(['init', '-C', tempDir.path]);
    expect(code, ExitCodes.success);

    final configFile = File(p.join(tempDir.path, 'mobile_deploy.yaml'));
    expect(configFile.existsSync(), isTrue);
    expect(out.toString(), contains('Created'));
    expect(configFile.readAsStringSync(), contains('name: foodapp'));
    expect(configFile.readAsStringSync(), contains('scheme: Runner'));
  });

  test('init --dry-run does not write a file', () async {
    final code = await run(['init', '-C', tempDir.path, '--dry-run']);
    expect(code, ExitCodes.success);
    expect(File(p.join(tempDir.path, 'mobile_deploy.yaml')).existsSync(), isFalse);
    expect(out.toString(), contains('version: 1'));
  });

  test('init fails when config already exists without --force', () async {
    await run(['init', '-C', tempDir.path]);
    out = MemorySink();
    err = MemorySink();
    terminal = Terminal(out: out, err: err, color: false);

    final code = await run(['init', '-C', tempDir.path]);
    expect(code, ExitCodes.config);
    expect(err.toString(), contains('already exists'));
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
