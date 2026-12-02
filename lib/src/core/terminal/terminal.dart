import 'dart:io';

import 'ansi.dart';

/// Console interaction helpers with optional ANSI styling.
///
/// Prefer these helpers over raw `print` so output stays consistent and
/// testable via injected sinks.
class Terminal {
  Terminal({
    IOSink? out,
    IOSink? err,
    Stdin? input,
    bool? color,
  })  : _out = out ?? stdout,
        _err = err ?? stderr,
        _stdin = input ?? stdin,
        colorEnabled = color ?? _detectColor(out ?? stdout);

  final IOSink _out;
  final IOSink _err;
  final Stdin _stdin;

  /// Whether ANSI colors are enabled.
  final bool colorEnabled;

  /// Whether stdin looks interactive (TTY). Non-TTY sessions should avoid prompts.
  bool get isInteractive {
    try {
      return _stdin.hasTerminal;
    } catch (_) {
      return false;
    }
  }

  static bool _detectColor(IOSink sink) {
    if (Platform.environment.containsKey('NO_COLOR')) {
      return false;
    }
    if (Platform.environment['TERM'] == 'dumb') {
      return false;
    }
    if (identical(sink, stdout)) {
      return stdout.supportsAnsiEscapes;
    }
    if (identical(sink, stderr)) {
      return stderr.supportsAnsiEscapes;
    }
    return false;
  }

  void write(String message) => _out.write(message);

  void writeln([String message = '']) => _out.writeln(message);

  void info(String message) => writeln(message);

  void success(String message) {
    writeln(Ansi.wrap(message, Ansi.green, enabled: colorEnabled));
  }

  void warn(String message) {
    _err.writeln(Ansi.wrap(message, Ansi.yellow, enabled: colorEnabled));
  }

  void error(String message) {
    _err.writeln(Ansi.wrap(message, Ansi.red, enabled: colorEnabled));
  }

  void muted(String message) {
    writeln(Ansi.wrap(message, Ansi.gray, enabled: colorEnabled));
  }

  void heading(String message) {
    writeln(Ansi.wrap(message, Ansi.bold, enabled: colorEnabled));
  }

  /// Reads a line after printing [prompt]. Returns null on EOF.
  String? prompt(String prompt, {String? defaultValue}) {
    final suffix = defaultValue == null ? '' : ' [$defaultValue]';
    write('$prompt$suffix: ');
    final value = _stdin.readLineSync();
    if (value == null) {
      return null;
    }
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return defaultValue;
    }
    return trimmed;
  }

  /// Prompts for a yes/no confirmation. Defaults to [defaultYes].
  bool confirm(String prompt, {bool defaultYes = false}) {
    final hint = defaultYes ? 'Y/n' : 'y/N';
    write('$prompt [$hint]: ');
    final value = _stdin.readLineSync()?.trim().toLowerCase();
    if (value == null || value.isEmpty) {
      return defaultYes;
    }
    return value == 'y' || value == 'yes';
  }

  /// Numbered selection from [choices]. Returns the selected value.
  ///
  /// [defaultIndex] is 0-based. Returns null when [choices] is empty.
  String? choose(
    String prompt, {
    required List<String> choices,
    int defaultIndex = 0,
  }) {
    if (choices.isEmpty) {
      return null;
    }
    final safeDefault =
        defaultIndex < 0 || defaultIndex >= choices.length ? 0 : defaultIndex;
    writeln(prompt);
    for (var i = 0; i < choices.length; i++) {
      writeln('  [${i + 1}] ${choices[i]}');
    }
    final answer = this.prompt('Enter number', defaultValue: '${safeDefault + 1}');
    final index = int.tryParse(answer ?? '${safeDefault + 1}') ?? (safeDefault + 1);
    if (index < 1 || index > choices.length) {
      return choices[safeDefault];
    }
    return choices[index - 1];
  }

  /// Reads a secret without echoing when the TTY supports it.
  ///
  /// Falls back to a normal line read with a clear warning when echo cannot
  /// be disabled. Never logs the returned value.
  String? promptSecret(String prompt) {
    write('$prompt: ');
    try {
      _stdin.echoMode = false;
      _stdin.lineMode = true;
      final value = _stdin.readLineSync();
      _stdin.echoMode = true;
      writeln();
      return value;
    } on StdinException {
      _err.writeln(
        Ansi.wrap(
          'Warning: unable to disable echo; input may be visible.',
          Ansi.yellow,
          enabled: colorEnabled,
        ),
      );
      return _stdin.readLineSync();
    } finally {
      try {
        _stdin.echoMode = true;
      } on StdinException {
        // Ignore restore failures on non-TTY stdin.
      }
    }
  }
}
