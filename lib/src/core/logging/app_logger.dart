import 'dart:async';
import 'dart:io';

import 'package:logging/logging.dart';
import 'package:meta/meta.dart';

import '../terminal/terminal.dart';
import 'secret_redactor.dart';

/// Configures and owns application-wide logging.
class AppLogger {
  AppLogger({
    SecretRedactor? redactor,
    Terminal? terminal,
    Level level = Level.INFO,
    this._sink,
  })  : redactor = redactor ?? SecretRedactor(),
        _terminal = terminal ?? Terminal(),
        _level = level {
    hierarchicalLoggingEnabled = true;
    Logger.root.level = level;
    _subscription = Logger.root.onRecord.listen(_handleRecord);
  }

  final SecretRedactor redactor;
  final Terminal _terminal;
  final IOSink? _sink;
  Level _level;
  late final StreamSubscription<LogRecord> _subscription;

  /// Root logger for the CLI.
  Logger get root => Logger('mobile_deploy');

  /// Child logger under the CLI root.
  Logger child(String name) => Logger('mobile_deploy.$name');

  Level get level => _level;

  set level(Level value) {
    _level = value;
    Logger.root.level = value;
  }

  /// Enables verbose (debug) logging.
  void enableVerbose() {
    level = Level.FINE;
  }

  @visibleForTesting
  Future<void> dispose() => _subscription.cancel();

  void _handleRecord(LogRecord record) {
    final message = redactor.redact(record.message);
    final errorText = record.error == null
        ? null
        : redactor.redact(record.error.toString());
    final time = record.time.toIso8601String();
    final levelName = record.level.name.padRight(7);
    final line =
        StringBuffer('[$time] $levelName ${record.loggerName}: $message');
    if (errorText != null) {
      line.write(' | error=$errorText');
    }

    // Stack traces only in fine/debug logging, and always redacted.
    if (record.stackTrace != null && record.level <= Level.FINE) {
      line
        ..writeln()
        ..write(redactor.redact(record.stackTrace.toString()));
    }

    final formatted = line.toString();
    final target = _sink;
    if (target != null) {
      target.writeln(formatted);
      return;
    }

    if (record.level >= Level.SEVERE) {
      _terminal.error(formatted);
    } else if (record.level >= Level.WARNING) {
      _terminal.warn(formatted);
    } else if (record.level >= Level.INFO) {
      _terminal.info(formatted);
    } else {
      _terminal.muted(formatted);
    }
  }
}
