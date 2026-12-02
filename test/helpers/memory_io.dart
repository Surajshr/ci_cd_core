import 'dart:convert';
import 'dart:io';

/// In-memory [IOSink] for capturing CLI output in tests.
class MemorySink implements IOSink {
  final StringBuffer _buffer = StringBuffer();

  @override
  Encoding encoding = utf8;

  @override
  void add(List<int> data) => _buffer.write(utf8.decode(data));

  @override
  void write(Object? object) => _buffer.write(object);

  @override
  void writeAll(Iterable<dynamic> objects, [String separator = '']) {
    _buffer.writeAll(objects, separator);
  }

  @override
  void writeln([Object? object = '']) {
    _buffer.writeln(object);
  }

  @override
  void writeCharCode(int charCode) => _buffer.writeCharCode(charCode);

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      add(chunk);
    }
  }

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {}

  @override
  Future<void> get done => Future<void>.value();

  @override
  String toString() => _buffer.toString();
}

/// Minimal [Stdin] stub that yields scripted lines.
class FakeStdin implements Stdin {
  FakeStdin(List<String> lines) : _lines = List.of(lines);

  final List<String> _lines;

  @override
  bool echoMode = true;

  @override
  bool lineMode = true;

  @override
  bool get hasTerminal => false;

  @override
  bool get supportsAnsiEscapes => false;

  @override
  String? readLineSync({
    Encoding encoding = systemEncoding,
    bool retainNewlines = false,
  }) {
    if (_lines.isEmpty) {
      return null;
    }
    return _lines.removeAt(0);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
