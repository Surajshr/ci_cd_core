import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:test/test.dart';

void main() {
  late SecretRedactor redactor;

  setUp(() {
    redactor = SecretRedactor();
  });

  test('redacts GitLab personal access tokens', () {
    const token = 'glpat-abcdefghijklmnopqrstuvwx';
    final result = redactor.redact('token=$token used');
    expect(result, contains(SecretRedactor.replacement));
    expect(result, isNot(contains('abcdefghijklmnopqrstuvwx')));
  });

  test('redacts bearer authorization headers', () {
    final result = redactor.redact('Authorization: Bearer super-secret-value');
    expect(result, contains('Authorization: Bearer ${SecretRedactor.replacement}'));
    expect(result, isNot(contains('super-secret-value')));
  });

  test('redacts labeled secrets', () {
    final result = redactor.redact('private_token=abc123xyz');
    expect(result, contains('private_token=${SecretRedactor.replacement}'));
    expect(result, isNot(contains('abc123xyz')));
  });

  test('leaves ordinary messages unchanged', () {
    const message = 'Flutter project detected at ./apps/foodapp';
    expect(redactor.redact(message), message);
  });
}
