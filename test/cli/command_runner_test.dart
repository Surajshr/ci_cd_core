import 'package:logging/logging.dart';
import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:test/test.dart';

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
    logger = AppLogger(
      terminal: terminal,
      sink: out,
      level: Level.WARNING,
    );
  });

  tearDown(() async {
    await logger.dispose();
  });

  Future<int> run(List<String> args) {
    return runMobileDeploy(
      args,
      terminal: terminal,
      logger: logger,
      credentialStore: MemoryCredentialStore(),
    );
  }

  test('--help exits successfully and lists commands', () async {
    final code = await run(['--help']);
    expect(code, ExitCodes.success);
    final output = out.toString();
    expect(output, contains('init'));
    expect(output, contains('setup'));
    expect(output, contains('validate'));
    expect(output, contains('status'));
    expect(output, contains('doctor'));
    expect(output, contains('deploy'));
    expect(output, contains('rollback'));
    expect(output, contains('runner'));
    expect(output, contains('auth'));
  });

  test('--version prints package identity', () async {
    final code = await run(['--version']);
    expect(code, ExitCodes.success);
    expect(out.toString(), contains(packageIdentity));
  });

  test('unknown command returns usage exit code', () async {
    final code = await run(['definitely-not-a-command']);
    expect(code, ExitCodes.usage);
    expect(err.toString(), isNot(isEmpty));
  });

  test('init help documents configuration flags', () async {
    final code = await run(['init', '--help']);
    expect(code, ExitCodes.success);
    expect(out.toString(), contains('--force'));
    expect(out.toString(), contains('--dry-run'));
    expect(out.toString(), contains('--directory'));
  });

  test('auth login help documents storage flags', () async {
    final code = await run(['auth', 'login', '--help']);
    expect(code, ExitCodes.success);
    expect(out.toString(), contains('--allow-insecure-storage'));
    expect(out.toString(), contains('--host'));
  });

  test('auth logout succeeds when no credentials exist', () async {
    final code = await run(['auth', 'logout']);
    expect(code, ExitCodes.success);
    expect(out.toString(), contains('No stored GitLab credentials'));
  });

  test('setup help documents generation flags', () async {
    final code = await run(['setup', '--help']);
    expect(code, ExitCodes.success);
    expect(out.toString(), contains('--dry-run'));
    expect(out.toString(), contains('--force'));
  });

  test('help for nested auth command works', () async {
    final code = await run(['auth', '--help']);
    expect(code, ExitCodes.success);
    expect(out.toString(), contains('login'));
    expect(out.toString(), contains('logout'));
  });
}
