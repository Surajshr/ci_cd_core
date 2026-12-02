import 'package:mobile_deploy/mobile_deploy.dart';
import 'package:test/test.dart';

import '../helpers/memory_io.dart';

void main() {
  test('writes success messages to stdout sink', () {
    final out = MemorySink();
    final err = MemorySink();
    final terminal = Terminal(out: out, err: err, color: false);

    terminal.success('ok');
    terminal.error('boom');

    expect(out.toString(), contains('ok'));
    expect(err.toString(), contains('boom'));
  });

  test('confirm defaults when input is empty', () {
    final out = MemorySink();
    final input = FakeStdin(['', '']);
    final terminal = Terminal(
      out: out,
      err: MemorySink(),
      input: input,
      color: false,
    );

    expect(terminal.confirm('Continue?', defaultYes: true), isTrue);
    expect(terminal.confirm('Continue?', defaultYes: false), isFalse);
  });

  test('prompt returns default for blank input', () {
    final terminal = Terminal(
      out: MemorySink(),
      err: MemorySink(),
      input: FakeStdin(['']),
      color: false,
    );

    expect(terminal.prompt('Name', defaultValue: 'foodapp'), 'foodapp');
  });
}
