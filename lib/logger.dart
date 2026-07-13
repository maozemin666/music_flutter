import 'dart:developer' as developer;

/// 应用统一日志工具，Flutter 端所有异常和关键信息均通过此类输出.
class AppLogger {
  AppLogger._();

  static void error(String message, [Object? error, StackTrace? stack]) {
    developer.log (
      message,
      name: 'APP',
      level: 1000,
      error: error,
      stackTrace: stack,
    );
  }

  static void warn(String message) {
    developer.log(message, name: 'APP', level: 900);
  }

  static void info(String message) {
    developer.log(message, name: 'APP', level: 800);
  }
}
