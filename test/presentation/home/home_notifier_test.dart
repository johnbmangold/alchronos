import 'package:alchronos/app_database.dart';
import 'package:alchronos/data/repositories/history_repository_impl.dart';
import 'package:alchronos/data/repositories/partial_run_repository_impl.dart';
import 'package:alchronos/data/repositories/settings_repository_impl.dart';
import 'package:alchronos/domain/repositories/history_repository.dart';
import 'package:alchronos/domain/repositories/partial_run_repository.dart';
import 'package:alchronos/domain/repositories/settings_repository.dart';
import 'package:alchronos/home/views/views.dart';
import 'package:alchronos/infrastructure/services/audio_service.dart';
import 'package:alchronos/infrastructure/services/haptic_service.dart';
import 'package:alchronos/infrastructure/services/notification_service.dart';
import 'package:alchronos/infrastructure/services/performance_service.dart';
import 'package:alchronos/presentation/home/home_notifier.dart';
import 'package:alchronos/presentation/home/home_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSettingsRepository implements SettingsRepository {
  TimerDuration preference = TimerDuration.standard;
  int customMinutes = 45;
  bool reminderEnabled = false;
  int reminderMinutes = 5;

  @override
  Future<TimerDuration> readTimerDurationPreference() async => preference;

  @override
  Future<void> writeTimerDurationPreference(TimerDuration timerDuration) async {
    preference = timerDuration;
  }

  @override
  Future<int> readCustomDuration() async => customMinutes;

  @override
  Future<void> writeCustomDuration(int minutes) async {
    customMinutes = minutes;
  }

  @override
  Future<bool> isReminderEnabled() async => reminderEnabled;

  @override
  Future<int> getReminderMinutes() async => reminderMinutes;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePartialRunRepository implements PartialRunRepository {
  PartialRunData? storedRun;
  bool throwOnWrite = false;

  @override
  Future<PartialRunData?> getPartialRunAfterTime(DateTime time) async {
    final run = storedRun;
    if (run == null) return null;
    if (run.isPaused || run.endTime.isAfter(time)) return run;
    return null;
  }

  @override
  Future<int> clearRunsAndPutPartialRun(
    DateTime endTime,
    int secondsRemaining, {
    bool isPaused = false,
    DateTime? pausedAt,
    int? remainingSecondsWhenPaused,
    int pauseCount = 0,
  }) async {
    if (throwOnWrite) throw Exception('DB write failed');
    storedRun = PartialRunData(
      id: 1,
      secondsRemaining: secondsRemaining,
      endTime: endTime,
      isPaused: isPaused,
      pausedAt: pausedAt,
      remainingSecondsWhenPaused: remainingSecondsWhenPaused,
      pauseCount: pauseCount,
    );
    return 1;
  }

  @override
  Future<int> clearAllPartialRuns() async {
    storedRun = null;
    return 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHistoryRepository implements HistoryRepository {
  int savedCount = 0;

  @override
  Future<void> saveCompletedSession({
    required int durationMinutes,
    required DateTime startTime,
    required DateTime endTime,
    required bool wasPaused,
    int? pauseCount,
  }) async {
    savedCount++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNotificationService implements NotificationService {
  @override
  Future<void> scheduleTimerCompleteNotification({
    required Duration delay,
    required String title,
    required String message,
  }) async {}

  @override
  Future<void> cancelTimerCompleteNotification() async {}

  @override
  Future<void> scheduleReminderNotification(
    int reminderMinutes,
    int totalMinutes,
    String title,
    String message, {
    Duration? delayOverride,
  }) async {}

  @override
  Future<void> cancelReminderNotification() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHapticService implements HapticService {
  int completeCount = 0;

  @override
  Future<void> timerStart() async {}

  @override
  Future<void> timerToggle() async {}

  @override
  Future<void> timerStop() async {}

  @override
  Future<void> timerComplete() async {
    completeCount++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAudioService implements AudioService {
  @override
  Future<void> playTimerStartSound() async {}

  @override
  Future<void> playButtonClickSound() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePerformanceService implements PerformanceService {
  @override
  void startTiming(String operation) {}

  @override
  void endTiming(String operation) {}

  @override
  void trackTimerEvent(String event, {int? duration, bool? isPaused}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeSettingsRepository settingsRepo;
  late _FakePartialRunRepository partialRunRepo;
  late _FakeHistoryRepository historyRepo;
  late _FakeHapticService hapticService;
  late ProviderContainer container;

  setUp(() {
    settingsRepo = _FakeSettingsRepository();
    partialRunRepo = _FakePartialRunRepository();
    historyRepo = _FakeHistoryRepository();
    hapticService = _FakeHapticService();

    container = ProviderContainer(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        partialRunRepositoryProvider.overrideWithValue(partialRunRepo),
        historyRepositoryProvider.overrideWithValue(historyRepo),
        notificationServiceProvider.overrideWithValue(
          _FakeNotificationService(),
        ),
        hapticServiceProvider.overrideWithValue(hapticService),
        audioServiceProvider.overrideWithValue(_FakeAudioService()),
        performanceServiceProvider.overrideWithValue(_FakePerformanceService()),
      ],
    );
  });

  tearDown(() => container.dispose());

  test('init transitions to HomeStart when no partial run exists', () async {
    await container.read(homeNotifierProvider.notifier).init();
    expect(container.read(homeNotifierProvider), isA<HomeStart>());
  });

  test('init restores persisted paused run across restart', () async {
    partialRunRepo.storedRun = PartialRunData(
      id: 1,
      secondsRemaining: 3600,
      endTime: DateTime.now().subtract(const Duration(minutes: 10)),
      isPaused: true,
      pausedAt: DateTime.now().subtract(const Duration(minutes: 30)),
      remainingSecondsWhenPaused: 1800,
      pauseCount: 2,
    );

    await container.read(homeNotifierProvider.notifier).init();

    final state = container.read(homeNotifierProvider);
    expect(state, isA<HomeRunning>());
    final running = state as HomeRunning;
    expect(running.isPaused, isTrue);
    expect(running.remainingSecondsWhenPaused, 1800);
    expect(running.pauseCount, 2);
    expect(running.totalDurationInSeconds, 3600);
  });

  test('start with overrideMinutes starts quick preset directly', () async {
    await container
        .read(homeNotifierProvider.notifier)
        .start('Done', 'Message', overrideMinutes: 15);

    final state = container.read(homeNotifierProvider) as HomeRunning;
    expect(state.totalDurationInSeconds, 900);
    expect(settingsRepo.preference, TimerDuration.standard);
  });

  test('pauseTimer and resumeTimer persist and restore state', () async {
    final notifier = container.read(homeNotifierProvider.notifier);
    await notifier.start('Done', 'Message', overrideMinutes: 30);

    await notifier.pauseTimer();
    final pausedState = container.read(homeNotifierProvider) as HomeRunning;
    expect(pausedState.isPaused, isTrue);
    expect(pausedState.pauseCount, 1);
    expect(partialRunRepo.storedRun?.isPaused, isTrue);

    await notifier.resumeTimer();
    final resumedState = container.read(homeNotifierProvider) as HomeRunning;
    expect(resumedState.isPaused, isFalse);
    expect(resumedState.pausedAt, isNull);
    expect(resumedState.pauseCount, 1);
    expect(partialRunRepo.storedRun?.isPaused, isFalse);
  });

  test('pauseTimer transitions to HomeError when persistence fails', () async {
    final notifier = container.read(homeNotifierProvider.notifier);
    await notifier.start('Done', 'Message', overrideMinutes: 30);

    partialRunRepo.throwOnWrite = true;
    await notifier.pauseTimer();

    expect(container.read(homeNotifierProvider), isA<HomeError>());
  });

  test('reset with completedNaturally triggers completion haptic', () async {
    final notifier = container.read(homeNotifierProvider.notifier);
    await notifier.start('Done', 'Message', overrideMinutes: 30);

    await notifier.reset(completedNaturally: true);

    expect(container.read(homeNotifierProvider), isA<HomeStart>());
    expect(hapticService.completeCount, 1);
  });
}
