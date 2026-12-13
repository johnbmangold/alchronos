import 'package:alchronos/app_database.dart';
import 'package:alchronos/data/repositories/settings_repository_impl.dart';
import 'package:alchronos/home/views/views.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAppDatabase implements AppDatabase {
  final Map<String, String> _storage = {};

  @override
  Future<String?> getSetting(String key) async {
    return _storage[key];
  }

  @override
  Future<void> setSetting(String key, String value) async {
    _storage[key] = value;
  }

  @override
  Future<int> deleteSetting(String key) async {
    return _storage.remove(key) != null ? 1 : 0;
  }

  @override
  Future<int> clearAllSettings() async {
    final count = _storage.length;
    _storage.clear();
    return count;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late SettingsRepositoryImpl repository;
  late FakeAppDatabase fakeDatabase;

  setUp(() {
    fakeDatabase = FakeAppDatabase();
    repository = SettingsRepositoryImpl(appDatabase: fakeDatabase);
  });

  group('TimerDuration Preference', () {
    test(
      'readTimerDurationPreference returns standard when no data exists',
      () async {
        // Act
        final result = await repository.readTimerDurationPreference();

        // Assert
        expect(result, TimerDuration.standard);
        // Verify standard is written if missing
        final storedValue = await fakeDatabase.getSetting(
          repository.timerDurationKey,
        );
        expect(storedValue, TimerDuration.standard.name);
      },
    );

    test('writeTimerDurationPreference saves correct value', () async {
      // Act
      await repository.writeTimerDurationPreference(TimerDuration.custom);

      // Assert
      final result = await repository.readTimerDurationPreference();
      expect(result, TimerDuration.custom);
    });
  });

  group('Custom Duration', () {
    test('readCustomDuration returns 60 when no data exists', () async {
      // Act
      final result = await repository.readCustomDuration();

      // Assert
      expect(result, 60);
    });

    test('writeCustomDuration saves correct value', () async {
      // Act
      await repository.writeCustomDuration(45);

      // Assert
      final result = await repository.readCustomDuration();
      expect(result, 45);
    });
  });

  group('Reminder Settings', () {
    test('isReminderEnabled returns true by default', () async {
      // Act
      final result = await repository.isReminderEnabled();

      // Assert
      expect(result, isTrue);
    });

    test('setReminderEnabled updates the value', () async {
      // Act
      await repository.setReminderEnabled(enabled: false);

      // Assert
      final result = await repository.isReminderEnabled();
      expect(result, isFalse);
    });

    test('getReminderMinutes returns 5 by default', () async {
      // Act
      final result = await repository.getReminderMinutes();

      // Assert
      expect(result, 5);
    });

    test('setReminderMinutes updates the value', () async {
      // Act
      await repository.setReminderMinutes(10);

      // Assert
      final result = await repository.getReminderMinutes();
      expect(result, 10);
    });
  });
}
