import 'dart:developer' as developer;

import 'package:alchronos/core/errors/app_exceptions.dart';

/// Global error handler for the application
class ErrorHandler {
  /// Handle and log errors throughout the application
  static void handleError(
    dynamic error,
    StackTrace? stackTrace, {
    String? context,
  }) {
    final errorMessage = _getErrorMessage(error);
    final contextMessage = context != null ? 'Context: $context' : '';

    // Log error locally
    developer.log(
      'Error occurred: $errorMessage\n$contextMessage',
      name: 'alchronos.error',
      level: 1000,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Get a user-friendly error message
  static String _getErrorMessage(dynamic error) {
    if (error is AppException) {
      return error.message;
    } else if (error is Exception) {
      return error.toString();
    } else {
      return 'An unexpected error occurred';
    }
  }

  /// Get a user-friendly error message for UI display
  static String getUserFriendlyMessage(dynamic error) {
    if (error is DatabaseException) {
      return 'Failed to save data. Please try again.';
    } else if (error is StorageException) {
      return 'Failed to save preferences. Please try again.';
    } else if (error is TimerException) {
      return 'Timer error occurred. Please restart the timer.';
    } else if (error is NotificationException) {
      return 'Notification error occurred. Please check your settings.';
    } else if (error is NetworkException) {
      return 'Network error. Please check your connection.';
    } else if (error is ValidationException) {
      return error.message;
    } else {
      return 'Something went wrong. Please try again.';
    }
  }
}
