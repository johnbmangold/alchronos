import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provider for the [HapticService].
final hapticServiceProvider = Provider<HapticService>((ref) {
  return HapticService();
});

/// Service for handling haptic feedback across the application.
class HapticService {
  /// Light haptic feedback for button taps.
  Future<void> lightImpact() async {
    await HapticFeedback.lightImpact();
  }

  /// Medium haptic feedback for important actions.
  Future<void> mediumImpact() async {
    await HapticFeedback.mediumImpact();
  }

  /// Heavy haptic feedback for significant events.
  Future<void> heavyImpact() async {
    await HapticFeedback.heavyImpact();
  }

  /// Selection haptic feedback for UI selections.
  Future<void> selectionClick() async {
    await HapticFeedback.selectionClick();
  }

  /// Vibrate for timer completion.
  Future<void> timerComplete() async {
    await HapticFeedback.heavyImpact();
    // Add a slight delay and another impact for emphasis
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await HapticFeedback.heavyImpact();
  }

  /// Vibrate for timer pause/resume.
  Future<void> timerToggle() async {
    await HapticFeedback.mediumImpact();
  }

  /// Vibrate for timer start.
  Future<void> timerStart() async {
    await HapticFeedback.lightImpact();
  }

  /// Vibrate for timer stop.
  Future<void> timerStop() async {
    await HapticFeedback.heavyImpact();
  }
}
