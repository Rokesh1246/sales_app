import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

/// Routes `logger` formatted lines through Flutter's [debugPrint] so logs
/// appear cleanly in both IDE debug consoles and Android Logcat.
class _DebugPrintLogOutput extends LogOutput {
  @override
  void output(OutputEvent event) {
    for (final line in event.lines) {
      debugPrint(line);
    }
  }
}

/// Shared application logger using the `logger` package with `debugPrint`.
abstract final class AppLogger {
  static final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 0,
      errorMethodCount: 5,
      lineLength: 100,
      colors: false,
      printEmojis: true,
      dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
    ),
    output: _DebugPrintLogOutput(),
  );

  static void d(String message) => _logger.d(message);

  static void i(String message) => _logger.i(message);

  static void w(String message, [Object? error]) =>
      _logger.w(message, error: error);

  static void e(String message, [Object? error, StackTrace? stackTrace]) =>
      _logger.e(message, error: error, stackTrace: stackTrace);
}
