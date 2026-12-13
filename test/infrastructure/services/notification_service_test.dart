import 'package:alchronos/infrastructure/services/notification_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_10y.dart' as tz;

class FakeFlutterLocalNotificationsPlugin
    implements FlutterLocalNotificationsPlugin {
  int initializeCalledCount = 0;
  int zonedScheduleCalledCount = 0;
  int cancelCalledCount = 0;
  int? lastCancelledId;
  Map<Symbol, dynamic>? lastZonedScheduleNamedArgs;
  InitializationSettings? lastInitializationSettings;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #initialize) {
      initializeCalledCount++;
      if (invocation.positionalArguments.isNotEmpty) {
        lastInitializationSettings =
            invocation.positionalArguments.first as InitializationSettings?;
      } else if (invocation.namedArguments.containsKey(#settings)) {
        lastInitializationSettings =
            invocation.namedArguments[#settings] as InitializationSettings?;
      }
      return Future<bool?>.syncValue(true);
    }
    if (invocation.memberName == #zonedSchedule) {
      zonedScheduleCalledCount++;
      lastZonedScheduleNamedArgs = invocation.namedArguments;
      return Future<void>.syncValue(null);
    }
    if (invocation.memberName == #cancel) {
      cancelCalledCount++;
      if (invocation.namedArguments.containsKey(#id)) {
        lastCancelledId = invocation.namedArguments[#id] as int?;
      } else if (invocation.positionalArguments.isNotEmpty) {
        lastCancelledId = invocation.positionalArguments.first as int?;
      }
      return Future<void>.syncValue(null);
    }
    if (invocation.memberName == #getNotificationAppLaunchDetails) {
      return Future<NotificationAppLaunchDetails?>.syncValue(null);
    }
    if (invocation.memberName == #resolvePlatformSpecificImplementation) {
      return null;
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  late NotificationService service;
  late FakeFlutterLocalNotificationsPlugin fakePlugin;

  setUpAll(tz.initializeTimeZones);

  setUp(() {
    fakePlugin = FakeFlutterLocalNotificationsPlugin();
    service = NotificationService(flutterLocalNotificationsPlugin: fakePlugin);
  });

  group('initialize', () {
    test(
      'initializes flutterLocalNotificationsPlugin with correct settings',
      () async {
        await service.initialize(headless: true);

        expect(fakePlugin.initializeCalledCount, 1);

        final settings = fakePlugin.lastInitializationSettings;
        expect(settings, isNotNull);
        expect(settings?.android, isNotNull);
        expect(settings?.iOS, isNotNull);
        expect(settings?.macOS, isNotNull);
        expect(settings?.linux, isNotNull);
      },
    );
  });

  group('getNotificationId', () {
    test('returns a number', () {
      final id = service.getNotificationId();
      expect(id, isA<int>());
    });
  });

  group('getNotificationDetailsTimesUp', () {
    test('returns notification details for all platforms', () {
      final details = service.getNotificationDetailsTimesUp();
      expect(details.android?.channelId, 'times_up');
      expect(details.android?.importance, Importance.max);
      expect(details.android?.priority, Priority.max);
      expect(details.iOS, isNotNull);
      expect(details.macOS, isNotNull);
      expect(details.linux, isNotNull);
    });
  });

  group('scheduleReminderNotification', () {
    test(
      'schedules one-shot notification with cross-platform details',
      () async {
        await service.scheduleReminderNotification(5, 30, 'Title', 'Message');

        expect(fakePlugin.zonedScheduleCalledCount, 1);
        final args = fakePlugin.lastZonedScheduleNamedArgs!;
        expect(args[#matchDateTimeComponents], isNull);
        final details = args[#notificationDetails] as NotificationDetails?;
        expect(details?.android, isNotNull);
        expect(details?.iOS, isNotNull);
        expect(details?.macOS, isNotNull);
        expect(details?.linux, isNotNull);
      },
    );

    test('skips scheduling when delay is zero or negative', () async {
      await service.scheduleReminderNotification(30, 30, 'Title', 'Message');

      expect(fakePlugin.zonedScheduleCalledCount, 0);
    });
  });

  group('cancelReminderNotification', () {
    test('cancels the reminder notification by ID', () async {
      await service.cancelReminderNotification();

      expect(fakePlugin.cancelCalledCount, 1);
      expect(
        fakePlugin.lastCancelledId,
        NotificationService.reminderNotificationId,
      );
    });
  });

  group('scheduleTimerCompleteNotification', () {
    test('schedules one-shot completion notification', () async {
      await service.scheduleTimerCompleteNotification(
        delay: const Duration(minutes: 30),
        title: 'Done',
        message: 'Timer complete',
      );

      expect(fakePlugin.zonedScheduleCalledCount, 1);
      final args = fakePlugin.lastZonedScheduleNamedArgs!;
      expect(args[#id], NotificationService.timerCompleteNotificationId);
      expect(args[#matchDateTimeComponents], isNull);
    });

    test('skips scheduling when delay is zero or negative', () async {
      await service.scheduleTimerCompleteNotification(
        delay: Duration.zero,
        title: 'Done',
        message: 'Timer complete',
      );

      expect(fakePlugin.zonedScheduleCalledCount, 0);
    });
  });

  group('cancelTimerCompleteNotification', () {
    test('cancels the completion notification by ID', () async {
      await service.cancelTimerCompleteNotification();

      expect(fakePlugin.cancelCalledCount, 1);
      expect(
        fakePlugin.lastCancelledId,
        NotificationService.timerCompleteNotificationId,
      );
    });
  });
}
