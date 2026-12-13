import 'dart:async';

import 'package:alchronos/app_database.dart';
import 'package:alchronos/core/errors/app_exceptions.dart';
import 'package:alchronos/core/errors/error_handler.dart';
import 'package:alchronos/data/repositories/partial_run_repository_impl.dart';
import 'package:alchronos/data/repositories/settings_repository_impl.dart';
import 'package:alchronos/domain/use_cases/timer_use_cases.dart';
import 'package:alchronos/home/views/views.dart';
import 'package:alchronos/infrastructure/services/performance_service.dart';
import 'package:alchronos/main.dart';
import 'package:alchronos/presentation/home/home_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Notifier Provider responsible for state management on the Home screen.
final homeNotifierProvider = NotifierProvider<HomeNotifier, HomeState>(() {
  return HomeNotifier();
});

/// The `Notifier` managing the business logic for the Home screen.
class HomeNotifier extends Notifier<HomeState> {
  @override
  HomeState build() {
    return HomeInitial();
  }

  /// Initializes the state by reading settings and partial runs.
  Future<void> init() async {
    final performanceService = ref.read(performanceServiceProvider)
      ..startTiming('init');
    try {
      final settingsRepo = ref.read(settingsRepositoryProvider);
      final timerDuration = await settingsRepo.readTimerDurationPreference();
      final minutes = timerDuration.isCustom
          ? await settingsRepo.readCustomDuration()
          : timerDuration.minutes;

      final partialRunRepo = ref.read(partialRunRepositoryProvider);
      final partialRun = await partialRunRepo.getPartialRunAfterTime(
        DateTime.now(),
      );

      if (partialRun == null) {
        performanceService.trackTimerEvent('start_fresh');
        state = HomeStart();
        return;
      }

      final totalDurationInSeconds = partialRun.secondsRemaining > 0
          ? partialRun.secondsRemaining
          : minutes * 60;

      performanceService.trackTimerEvent(
        'resume_existing',
        duration: totalDurationInSeconds ~/ 60,
      );
      state = HomeRunning(
        partialRunData: partialRun,
        totalDurationInSeconds: totalDurationInSeconds,
        isPaused: partialRun.isPaused,
        pausedAt: partialRun.pausedAt,
        remainingSecondsWhenPaused: partialRun.remainingSecondsWhenPaused,
        pauseCount: partialRun.pauseCount,
      );
    } on Exception catch (error) {
      await ErrorHandler.handleError(
        error,
        StackTrace.current,
        context: 'HomeNotifier.init',
      );
      state = HomeError(ErrorHandler.getUserFriendlyMessage(error));
    } finally {
      performanceService.endTiming('init');
    }
  }

  /// Resets the active timer and stops it immediately.
  Future<void> reset({bool completedNaturally = false}) async {
    try {
      final currentState = state;
      PartialRunData? currentRun;
      var totalDuration = 0;
      var isPaused = false;
      var pauseCount = 0;

      if (currentState is HomeRunning) {
        currentRun = currentState.partialRunData;
        totalDuration = currentState.totalDurationInSeconds;
        isPaused = currentState.isPaused;
        pauseCount = currentState.pauseCount;
      }

      final stopTimerUseCase = ref.read(stopTimerUseCaseProvider);
      await stopTimerUseCase.execute(
        currentRun: currentRun,
        totalDurationInSeconds: totalDuration,
        isPaused: isPaused,
        pauseCount: pauseCount,
        completedNaturally: completedNaturally,
      );

      state = HomeStart();
    } on Exception catch (error) {
      await ErrorHandler.handleError(
        error,
        StackTrace.current,
        context: 'HomeNotifier.reset',
      );
      state = HomeError(ErrorHandler.getUserFriendlyMessage(error));
    }
  }

  /// Pauses the currently running timer.
  Future<void> pauseTimer() async {
    final currentState = state;
    if (currentState is HomeRunning && !currentState.isPaused) {
      try {
        final remaining = currentState.partialRunData.endTime
            .difference(DateTime.now())
            .inSeconds
            .clamp(0, currentState.totalDurationInSeconds);
        final nextPauseCount = currentState.pauseCount + 1;
        final pauseTimerUseCase = ref.read(pauseTimerUseCaseProvider);
        final updatedRun = await pauseTimerUseCase.execute(
          currentRun: currentState.partialRunData,
          totalDurationInSeconds: currentState.totalDurationInSeconds,
          remainingSeconds: remaining,
          pauseCount: nextPauseCount,
        );
        state = currentState.copyWith(
          partialRunData: updatedRun,
          isPaused: true,
          pausedAt: updatedRun.pausedAt,
          remainingSecondsWhenPaused: remaining,
          pauseCount: nextPauseCount,
        );
      } on Exception catch (error) {
        await ErrorHandler.handleError(
          error,
          StackTrace.current,
          context: 'HomeNotifier.pauseTimer',
        );
        state = HomeError(ErrorHandler.getUserFriendlyMessage(error));
      }
    }
  }

  /// Resumes the currently paused timer.
  Future<void> resumeTimer() async {
    final currentState = state;
    if (currentState is HomeRunning && currentState.isPaused) {
      try {
        final remaining =
            currentState.remainingSecondsWhenPaused ??
            currentState.partialRunData.endTime
                .difference(DateTime.now())
                .inSeconds;

        if (remaining <= 0) {
          await reset();
          return;
        }

        final resumeTimerUseCase = ref.read(resumeTimerUseCaseProvider);
        final updatedRun = await resumeTimerUseCase.execute(
          remainingSeconds: remaining,
          totalDurationInSeconds: currentState.totalDurationInSeconds,
          drinkTimerComplete: currentState.completionTitle.isNotEmpty
              ? currentState.completionTitle
              : fallbackTitle,
          notificationMessage: currentState.completionMessage.isNotEmpty
              ? currentState.completionMessage
              : fallbackMessage,
          pauseCount: currentState.pauseCount,
        );
        state = currentState.copyWith(
          partialRunData: updatedRun,
          isPaused: false,
          clearPauseState: true,
        );
      } on Exception catch (error) {
        await ErrorHandler.handleError(
          error,
          StackTrace.current,
          context: 'HomeNotifier.resumeTimer',
        );
        state = HomeError(ErrorHandler.getUserFriendlyMessage(error));
      }
    }
  }

  /// Starts the timer using current preferences (or [overrideMinutes] if
  /// provided) and updates the UI state.
  Future<void> start(
    String drinkTimerComplete,
    String notificationMessage, {
    int? overrideMinutes,
  }) async {
    try {
      final int minutes;
      if (overrideMinutes != null) {
        minutes = overrideMinutes;
      } else {
        final settingsRepo = ref.read(settingsRepositoryProvider);
        final timerDuration = await settingsRepo.readTimerDurationPreference();
        minutes = timerDuration.isCustom
            ? await settingsRepo.readCustomDuration()
            : timerDuration.minutes;
      }

      final startTimerUseCase = ref.read(startTimerUseCaseProvider);
      final partialRun = await startTimerUseCase.execute(
        minutes,
        drinkTimerComplete,
        notificationMessage,
      );

      state = HomeRunning(
        partialRunData: partialRun,
        totalDurationInSeconds: minutes * 60,
        completionTitle: drinkTimerComplete,
        completionMessage: notificationMessage,
      );
    } on Exception catch (error) {
      await ErrorHandler.handleError(
        error,
        StackTrace.current,
        context: 'HomeNotifier.start',
      );
      state = HomeError(ErrorHandler.getUserFriendlyMessage(error));
    }
  }

  /// Writes a new preferred timer duration into settings.
  Future<void> writePreferredDuration(TimerDuration timerDuration) async {
    try {
      final settingsRepo = ref.read(settingsRepositoryProvider);
      await settingsRepo.writeTimerDurationPreference(timerDuration);

      // Update duration state provider here
      unawaited(ref.read(currentTimerDurationProvider.notifier).refresh());
    } on Exception catch (error) {
      await ErrorHandler.handleError(
        error,
        StackTrace.current,
        context: 'HomeNotifier.writePreferredDuration',
      );
      state = HomeError(ErrorHandler.getUserFriendlyMessage(error));
    }
  }

  /// Writes a user-defined custom timer duration (in minutes) into settings.
  Future<void> writeCustomDuration(int minutes) async {
    try {
      if (minutes <= 0 || minutes > 1440) {
        throw const ValidationException('Invalid custom duration');
      }
      final settingsRepo = ref.read(settingsRepositoryProvider);
      await settingsRepo.writeCustomDuration(minutes);

      // Update duration state provider here
      unawaited(ref.read(currentTimerDurationProvider.notifier).refresh());
    } on Exception catch (error) {
      await ErrorHandler.handleError(
        error,
        StackTrace.current,
        context: 'HomeNotifier.writeCustomDuration',
      );
      state = HomeError(ErrorHandler.getUserFriendlyMessage(error));
    }
  }
}

/// Provider to get the latest configured timer duration.
final currentTimerDurationProvider =
    AsyncNotifierProvider<CurrentTimerDurationNotifier, int>(() {
      return CurrentTimerDurationNotifier();
    });

/// Async notifier for fetching and refreshing the current timer duration.
class CurrentTimerDurationNotifier extends AsyncNotifier<int> {
  @override
  FutureOr<int> build() {
    return _fetchDuration();
  }

  Future<int> _fetchDuration() async {
    final settingsRepo = ref.read(settingsRepositoryProvider);
    final timerDuration = await settingsRepo.readTimerDurationPreference();
    if (timerDuration.isCustom) {
      return await settingsRepo.readCustomDuration();
    }
    return timerDuration.minutes;
  }

  /// Refreshes the currently cached duration setting.
  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_fetchDuration);
  }
}
