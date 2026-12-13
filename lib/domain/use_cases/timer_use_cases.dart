import 'package:alchronos/app_database.dart';
import 'package:alchronos/data/repositories/history_repository_impl.dart';
import 'package:alchronos/data/repositories/partial_run_repository_impl.dart';
import 'package:alchronos/data/repositories/settings_repository_impl.dart';
import 'package:alchronos/domain/repositories/history_repository.dart';
import 'package:alchronos/domain/repositories/partial_run_repository.dart';
import 'package:alchronos/domain/repositories/settings_repository.dart';
import 'package:alchronos/infrastructure/services/audio_service.dart';
import 'package:alchronos/infrastructure/services/haptic_service.dart';
import 'package:alchronos/infrastructure/services/notification_service.dart';
import 'package:alchronos/infrastructure/services/performance_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provider for [StartTimerUseCase].
final startTimerUseCaseProvider = Provider<StartTimerUseCase>((ref) {
  return StartTimerUseCase(
    settingsRepository: ref.watch(settingsRepositoryProvider),
    partialRunRepository: ref.watch(partialRunRepositoryProvider),
    notificationService: ref.watch(notificationServiceProvider),
    hapticService: ref.watch(hapticServiceProvider),
    audioService: ref.watch(audioServiceProvider),
    performanceService: ref.watch(performanceServiceProvider),
  );
});

/// Use case that handles starting the timer.
class StartTimerUseCase {
  /// Creates a [StartTimerUseCase].
  new({
    required this.settingsRepository,
    required this.partialRunRepository,
    required this.notificationService,
    required this.hapticService,
    required this.audioService,
    required this.performanceService,
  });

  /// The settings repository to check reminder preferences.
  final SettingsRepository settingsRepository;

  /// The repository for storing the ongoing partial run.
  final PartialRunRepository partialRunRepository;

  /// The service for scheduling local notifications.
  final NotificationService notificationService;

  /// The service for haptic feedback.
  final HapticService hapticService;

  /// The service for audio feedback.
  final AudioService audioService;

  /// The service for tracking performance and analytics.
  final PerformanceService performanceService;

  /// Executes the start timer logic for the given [minutes], with completion
  /// text [drinkTimerComplete] and [notificationMessage].
  Future<PartialRunData> execute(
    int minutes,
    String drinkTimerComplete,
    String notificationMessage,
  ) async {
    if (minutes <= 0 || minutes > 1440) {
      throw Exception('Invalid timer duration');
    }

    // Schedule timer completion notification
    await notificationService.scheduleTimerCompleteNotification(
      delay: Duration(minutes: minutes),
      title: drinkTimerComplete,
      message: notificationMessage,
    );

    // Schedule reminder notification if enabled
    final isReminderEnabled = await settingsRepository.isReminderEnabled();
    final reminderMinutes = await settingsRepository.getReminderMinutes();

    if (isReminderEnabled && reminderMinutes > 0 && reminderMinutes < minutes) {
      await notificationService.scheduleReminderNotification(
        reminderMinutes,
        minutes,
        drinkTimerComplete,
        notificationMessage,
      );
    }

    final durationInSeconds = minutes * 60;
    final now = DateTime.now();
    final endTime = now.add(Duration(seconds: durationInSeconds));

    await partialRunRepository.clearRunsAndPutPartialRun(
      endTime,
      durationInSeconds,
    );

    final partialRunData = PartialRunData(
      id: -1,
      secondsRemaining: durationInSeconds,
      endTime: endTime,
      isPaused: false,
      pauseCount: 0,
    );

    await hapticService.timerStart();
    await audioService.playTimerStartSound();
    performanceService.trackTimerEvent('start', duration: minutes);

    return partialRunData;
  }
}

/// Provider for [PauseTimerUseCase].
final pauseTimerUseCaseProvider = Provider<PauseTimerUseCase>((ref) {
  return PauseTimerUseCase(
    partialRunRepository: ref.watch(partialRunRepositoryProvider),
    notificationService: ref.watch(notificationServiceProvider),
    performanceService: ref.watch(performanceServiceProvider),
    hapticService: ref.watch(hapticServiceProvider),
  );
});

/// Use case that handles pausing the timer.
class PauseTimerUseCase {
  /// Creates a [PauseTimerUseCase].
  new({
    required this.partialRunRepository,
    required this.notificationService,
    required this.performanceService,
    required this.hapticService,
  });

  /// The repository for persisting the paused partial run.
  final PartialRunRepository partialRunRepository;

  /// The service to cancel pending timer notifications.
  final NotificationService notificationService;

  /// The service for tracking performance and analytics.
  final PerformanceService performanceService;

  /// The service for haptic feedback.
  final HapticService hapticService;

  /// Executes the pause timer logic, persisting the paused state and
  /// returning the updated [PartialRunData].
  Future<PartialRunData> execute({
    required PartialRunData currentRun,
    required int totalDurationInSeconds,
    required int remainingSeconds,
    required int pauseCount,
  }) async {
    final pausedAt = DateTime.now();

    await partialRunRepository.clearRunsAndPutPartialRun(
      currentRun.endTime,
      totalDurationInSeconds,
      isPaused: true,
      pausedAt: pausedAt,
      remainingSecondsWhenPaused: remainingSeconds,
      pauseCount: pauseCount,
    );

    await notificationService.cancelTimerCompleteNotification();
    await notificationService.cancelReminderNotification();
    performanceService.trackTimerEvent(
      'pause',
      duration: totalDurationInSeconds ~/ 60,
    );
    await hapticService.timerToggle();

    return PartialRunData(
      id: currentRun.id,
      secondsRemaining: totalDurationInSeconds,
      endTime: currentRun.endTime,
      isPaused: true,
      pausedAt: pausedAt,
      remainingSecondsWhenPaused: remainingSeconds,
      pauseCount: pauseCount,
    );
  }
}

/// Provider for [ResumeTimerUseCase].
final resumeTimerUseCaseProvider = Provider<ResumeTimerUseCase>((ref) {
  return ResumeTimerUseCase(
    settingsRepository: ref.watch(settingsRepositoryProvider),
    partialRunRepository: ref.watch(partialRunRepositoryProvider),
    notificationService: ref.watch(notificationServiceProvider),
    performanceService: ref.watch(performanceServiceProvider),
    hapticService: ref.watch(hapticServiceProvider),
  );
});

/// Use case that handles resuming the timer.
class ResumeTimerUseCase {
  /// Creates a [ResumeTimerUseCase].
  new({
    required this.settingsRepository,
    required this.partialRunRepository,
    required this.notificationService,
    required this.performanceService,
    required this.hapticService,
  });

  /// The settings repository to check reminder preferences.
  final SettingsRepository settingsRepository;

  /// The repository for storing the updated partial run.
  final PartialRunRepository partialRunRepository;

  /// The service for rescheduling timer notifications.
  final NotificationService notificationService;

  /// The service for tracking performance and analytics.
  final PerformanceService performanceService;

  /// The service for haptic feedback.
  final HapticService hapticService;

  /// Executes the resume timer logic for the given [remainingSeconds] and
  /// [totalDurationInSeconds], returning the updated [PartialRunData].
  Future<PartialRunData> execute({
    required int remainingSeconds,
    required int totalDurationInSeconds,
    required String drinkTimerComplete,
    required String notificationMessage,
    int pauseCount = 0,
  }) async {
    final endTime = DateTime.now().add(Duration(seconds: remainingSeconds));

    await partialRunRepository.clearRunsAndPutPartialRun(
      endTime,
      totalDurationInSeconds,
      pauseCount: pauseCount,
    );

    await notificationService.scheduleTimerCompleteNotification(
      delay: Duration(seconds: remainingSeconds),
      title: drinkTimerComplete,
      message: notificationMessage,
    );

    final isReminderEnabled = await settingsRepository.isReminderEnabled();
    final reminderMinutes = await settingsRepository.getReminderMinutes();
    final reminderOffsetSeconds = reminderMinutes * 60;

    if (isReminderEnabled &&
        reminderMinutes > 0 &&
        remainingSeconds > reminderOffsetSeconds) {
      await notificationService.scheduleReminderNotification(
        reminderMinutes,
        totalDurationInSeconds ~/ 60,
        drinkTimerComplete,
        notificationMessage,
        delayOverride: Duration(
          seconds: remainingSeconds - reminderOffsetSeconds,
        ),
      );
    }

    performanceService.trackTimerEvent(
      'resume',
      duration: totalDurationInSeconds ~/ 60,
    );
    await hapticService.timerToggle();

    return PartialRunData(
      id: -1,
      secondsRemaining: totalDurationInSeconds,
      endTime: endTime,
      isPaused: false,
      pauseCount: pauseCount,
    );
  }
}

/// Provider for [StopTimerUseCase].
final stopTimerUseCaseProvider = Provider<StopTimerUseCase>((ref) {
  return StopTimerUseCase(
    partialRunRepository: ref.watch(partialRunRepositoryProvider),
    historyRepository: ref.watch(historyRepositoryProvider),
    hapticService: ref.watch(hapticServiceProvider),
    audioService: ref.watch(audioServiceProvider),
    performanceService: ref.watch(performanceServiceProvider),
    notificationService: ref.watch(notificationServiceProvider),
  );
});

/// Use case that handles stopping the timer and saving the session history.
class StopTimerUseCase {
  /// Creates a [StopTimerUseCase].
  new({
    required this.partialRunRepository,
    required this.historyRepository,
    required this.hapticService,
    required this.audioService,
    required this.performanceService,
    required this.notificationService,
  });

  /// The repository to clear the current partial run.
  final PartialRunRepository partialRunRepository;

  /// The repository to save the completed session to history.
  final HistoryRepository historyRepository;

  /// The service for haptic feedback.
  final HapticService hapticService;

  /// The service for audio feedback.
  final AudioService audioService;

  /// The service for tracking performance and analytics.
  final PerformanceService performanceService;

  /// The service to cancel any pending timer notifications.
  final NotificationService notificationService;

  /// Executes the stop timer logic. Takes the [currentRun], the
  /// [totalDurationInSeconds], whether the timer [isPaused],
  /// [pauseCount], and whether it [completedNaturally].
  Future<void> execute({
    required PartialRunData? currentRun,
    required int totalDurationInSeconds,
    required bool isPaused,
    int pauseCount = 0,
    bool completedNaturally = false,
  }) async {
    if (currentRun != null) {
      final durationMinutes = totalDurationInSeconds ~/ 60;
      final startTime = currentRun.endTime.subtract(
        Duration(minutes: durationMinutes),
      );
      final endTime = DateTime.now();

      await historyRepository.saveCompletedSession(
        durationMinutes: durationMinutes,
        startTime: startTime,
        endTime: endTime,
        wasPaused: isPaused || pauseCount > 0,
        pauseCount: pauseCount,
      );
    }

    await partialRunRepository.clearAllPartialRuns();
    await notificationService.cancelTimerCompleteNotification();
    await notificationService.cancelReminderNotification();
    if (completedNaturally) {
      await hapticService.timerComplete();
    } else {
      await hapticService.timerStop();
    }
    await audioService.playButtonClickSound();
    performanceService.trackTimerEvent('stop');
  }
}
