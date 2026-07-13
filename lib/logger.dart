import 'dart:developer' as developer;

import 'constants.dart';

class AppLogger {
  AppLogger._();

  static void error(String message, [Object? error, StackTrace? stack]) {
    developer.log(
      message,
      name: AppConstants.logTag,
      level: AppConstants.logLevelError,
      error: error,
      stackTrace: stack,
    );
  }

  static void warn(String message) {
    developer.log(
      message,
      name: AppConstants.logTag,
      level: AppConstants.logLevelWarning,
    );
  }

  static void info(String message) {
    developer.log(
      message,
      name: AppConstants.logTag,
      level: AppConstants.logLevelInfo,
    );
  }
}
