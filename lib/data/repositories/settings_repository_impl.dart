import 'package:alchronos/app_database.dart';
import 'package:alchronos/data/sources/database_provider.dart';
import 'package:alchronos/domain/repositories/settings_repository.dart';
import 'package:alchronos/home/views/views.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provider for the [SettingsRepositoryImpl].
final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepositoryImpl(appDatabase: ref.watch(databaseProvider));
});

/// Implementation of [SettingsRepository] utilizing the local Drift database.
class SettingsRepositoryImpl implements SettingsRepository {
  /// Creates a [SettingsRepositoryImpl] with the given [appDatabase].
  const new({required this.appDatabase});

  /// The Drift database instance used for persisting settings.
  final AppDatabase appDatabase;

  /// Key used for storing the timer duration preference.
  String get timerDurationKey => 'timer_duration_key';

  /// Key used for storing the custom duration.
  String get customDurationKey => 'custom_duration_key';

  String get _reminderEnabledKey => 'reminder_enabled_key';
  String get _reminderMinutesKey => 'reminder_minutes_key';

  @override
  Future<void> writeTimerDurationPreference(TimerDuration timerDuration) async {
    await appDatabase.setSetting(timerDurationKey, timerDuration.name);
  }

  @override
  Future<TimerDuration> readTimerDurationPreference() async {
    final name = await appDatabase.getSetting(timerDurationKey);
    if (name == null || name.isEmpty) {
      await appDatabase.setSetting(
        timerDurationKey,
        TimerDuration.standard.name,
      );
      return TimerDuration.standard;
    }
    return TimerDuration.fromString(name);
  }

  @override
  Future<void> writeCustomDuration(int minutes) async {
    await appDatabase.setSetting(customDurationKey, minutes.toString());
  }

  @override
  Future<int> readCustomDuration() async {
    final value = await appDatabase.getSetting(customDurationKey);
    return int.tryParse(value ?? '60') ?? 60;
  }

  @override
  Future<bool?> readBool(String key) async {
    final value = await appDatabase.getSetting(key);
    if (value == null) return null;
    return value == 'true';
  }

  @override
  Future<void> writeBool(String key, {required bool value}) async {
    await appDatabase.setSetting(key, value.toString());
  }

  @override
  Future<int?> readInt(String key) async {
    final value = await appDatabase.getSetting(key);
    return int.tryParse(value ?? '');
  }

  @override
  Future<void> writeInt(String key, {required int value}) async {
    await appDatabase.setSetting(key, value.toString());
  }

  @override
  Future<bool> isReminderEnabled() async {
    return await readBool(_reminderEnabledKey) ?? true; // Default true
  }

  @override
  Future<void> setReminderEnabled({required bool enabled}) async {
    await writeBool(_reminderEnabledKey, value: enabled);
  }

  @override
  Future<int> getReminderMinutes() async {
    return await readInt(_reminderMinutesKey) ?? 5; // Default 5 mins
  }

  @override
  Future<void> setReminderMinutes(int minutes) async {
    await writeInt(_reminderMinutesKey, value: minutes);
  }
}
