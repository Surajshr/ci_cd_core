import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:test/test.dart';

void main() {
  test('NotImplementedException includes planned phase', () {
    final error = NotImplementedException(
      'init',
      plannedPhase: 'Phase 2',
    );
    expect(error.message, contains('"init" is not implemented yet.'));
    expect(error.message, contains('Phase 2'));
    expect(error.exitCode, ExitCodes.notImplemented);
  });

  test('AppException includes safe details', () {
    const error = ConfigException(
      'Invalid configuration',
      details: 'Missing gitlab.project_id',
    );
    expect(error.toString(), contains('Invalid configuration'));
    expect(error.toString(), contains('Missing gitlab.project_id'));
    expect(error.exitCode, ExitCodes.config);
  });
}
