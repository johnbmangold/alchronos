import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// The table definition for storing partial timer runs.
class PartialRun extends Table {
  /// The unique identifier for the partial run.
  IntColumn get id => integer().autoIncrement()();

  /// The amount of seconds remaining when the run was recorded.
  IntColumn get secondsRemaining => integer()();

  /// The expected end time of the timer.
  DateTimeColumn get endTime => dateTime()();

  /// Whether the timer is currently paused.
  BoolColumn get isPaused => boolean().withDefault(const Constant(false))();

  /// The timestamp when the timer was paused, if currently paused.
  DateTimeColumn get pausedAt => dateTime().nullable()();

  /// The remaining seconds captured when the timer was paused.
  IntColumn get remainingSecondsWhenPaused => integer().nullable()();

  /// The number of times the timer has been paused.
  IntColumn get pauseCount => integer().withDefault(const Constant(0))();
}

/// The table definition for storing completed or recorded timer sessions.
class TimerSession extends Table {
  /// The unique identifier for the timer session.
  IntColumn get id => integer().autoIncrement()();

  /// The total duration of the timer in minutes.
  IntColumn get durationMinutes => integer()();

  /// The time when the timer started.
  DateTimeColumn get startTime => dateTime()();

  /// The time when the timer ended.
  DateTimeColumn get endTime => dateTime()();

  /// Indicates whether the timer was paused during its run.
  BoolColumn get wasPaused => boolean().withDefault(const Constant(false))();

  /// The number of times the timer was paused.
  IntColumn get pauseCount => integer().withDefault(const Constant(0))();

  /// The timestamp when this record was created.
  DateTimeColumn get createdAt => dateTime()();
}

/// The table definition for storing key-value application settings.
class Settings extends Table {
  /// The unique setting key.
  TextColumn get key => text()();

  /// The stored string value for the setting.
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// The main Drift database class for the Alchronos application.
@DriftDatabase(tables: [PartialRun, TimerSession, Settings])
class AppDatabase extends _$AppDatabase {
  /// Creates the [AppDatabase] instance by opening a local connection.
  new() : super(_openConnection());

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(settings);
      }
      if (from < 3) {
        await m.addColumn(partialRun, partialRun.isPaused);
        await m.addColumn(partialRun, partialRun.pausedAt);
        await m.addColumn(partialRun, partialRun.remainingSecondsWhenPaused);
        await m.addColumn(partialRun, partialRun.pauseCount);
      }
    },
  );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'app_database');
  }

  /// Retrieves a paused partial run or one scheduled to end after [time].
  Future<PartialRunData?> getPartialRunAfterTime({required DateTime time}) {
    final query = select(partialRun)
      ..where(
        (t) => t.isPaused.equals(true) | t.endTime.isBiggerThanValue(time),
      )
      ..limit(1);
    return query.getSingleOrNull();
  }

  /// Inserts a new [run] into the partial run table.
  Future<int> insertPartialRun(Insertable<PartialRunData> run) {
    return into(partialRun).insert(run);
  }

  /// Returns the total count of stored partial runs.
  Future<int> countPartialRuns() async {
    final countExp = partialRun.id.count();
    final query = selectOnly(partialRun)..addColumns([countExp]);
    final result = await query.getSingle();
    final count = result.read(countExp) ?? 0;
    return count;
  }

  /// Deletes all entries in the partial run table.
  Future<int> clearAllPartialRuns() {
    return delete(partialRun).go();
  }

  /// Inserts a new completed [session] into the timer session table.
  Future<int> insertTimerSession(Insertable<TimerSessionData> session) {
    return into(timerSession).insert(session);
  }

  /// Retrieves timer sessions, optionally filtered by [startDate] and
  /// [endDate], and limited to [limit] results, ordered by creation
  /// date descending.
  Future<List<TimerSessionData>> getTimerSessions({
    DateTime? startDate,
    DateTime? endDate,
    int? limit,
  }) {
    final query = select(timerSession);

    if (startDate != null) {
      query.where((t) => t.createdAt.isBiggerOrEqualValue(startDate));
    }

    if (endDate != null) {
      query.where((t) => t.createdAt.isSmallerOrEqualValue(endDate));
    }

    query.orderBy([(t) => OrderingTerm.desc(t.createdAt)]);

    if (limit != null) {
      query.limit(limit);
    }

    return query.get();
  }

  /// Deletes all entries in the timer session table.
  Future<void> clearAllTimerSessions() async {
    await delete(timerSession).go();
  }

  /// Retrieves a stored setting value by its [key], or null if not found.
  Future<String?> getSetting(String key) async {
    final query = select(settings)..where((t) => t.key.equals(key));
    final row = await query.getSingleOrNull();
    return row?.value;
  }

  /// Stores or updates a setting [value] for the given [key].
  Future<void> setSetting(String key, String value) async {
    await into(settings).insertOnConflictUpdate(
      SettingsCompanion(key: Value(key), value: Value(value)),
    );
  }

  /// Deletes the setting associated with [key].
  Future<int> deleteSetting(String key) {
    return (delete(settings)..where((t) => t.key.equals(key))).go();
  }

  /// Deletes all stored settings.
  Future<int> clearAllSettings() {
    return delete(settings).go();
  }
}
