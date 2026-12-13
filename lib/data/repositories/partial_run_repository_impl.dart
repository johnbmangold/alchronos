import 'package:alchronos/app_database.dart';
import 'package:alchronos/data/sources/database_provider.dart';
import 'package:alchronos/domain/repositories/partial_run_repository.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provider for the [PartialRunRepositoryImpl].
final partialRunRepositoryProvider = Provider<PartialRunRepository>((ref) {
  return PartialRunRepositoryImpl(appDatabase: ref.watch(databaseProvider));
});

/// Implementation of [PartialRunRepository] utilizing a Drift database.
class PartialRunRepositoryImpl implements PartialRunRepository {
  /// Creates a [PartialRunRepositoryImpl] with the given [appDatabase].
  new({required this.appDatabase});

  /// The Drift database instance.
  final AppDatabase appDatabase;

  @override
  Future<PartialRunData?> getPartialRunAfterTime(DateTime time) {
    return appDatabase.getPartialRunAfterTime(time: time);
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
    await clearAllPartialRuns();
    return await _putPartialRun(
      endTime,
      secondsRemaining,
      isPaused: isPaused,
      pausedAt: pausedAt,
      remainingSecondsWhenPaused: remainingSecondsWhenPaused,
      pauseCount: pauseCount,
    );
  }

  Future<int> _putPartialRun(
    DateTime endTime,
    int secondsRemaining, {
    required bool isPaused,
    required DateTime? pausedAt,
    required int? remainingSecondsWhenPaused,
    required int pauseCount,
  }) {
    final entity = PartialRunCompanion(
      endTime: Value(endTime),
      secondsRemaining: Value(secondsRemaining),
      isPaused: Value(isPaused),
      pausedAt: Value(pausedAt),
      remainingSecondsWhenPaused: Value(remainingSecondsWhenPaused),
      pauseCount: Value(pauseCount),
    );
    return appDatabase.insertPartialRun(entity);
  }

  @override
  Future<int> count() {
    return appDatabase.countPartialRuns();
  }

  @override
  Future<int> clearAllPartialRuns() {
    return appDatabase.clearAllPartialRuns();
  }
}
