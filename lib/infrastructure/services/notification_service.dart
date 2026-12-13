import 'dart:io';
import 'dart:math';

import 'package:alchronos/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_10y.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Provider for the [NotificationService].
final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService(
    flutterLocalNotificationsPlugin: FlutterLocalNotificationsPlugin(),
  );
});

/// Service responsible for managing local notifications.
class NotificationService {
  /// Creates a [NotificationService] using the provided
  /// [flutterLocalNotificationsPlugin].
  const new({required this.flutterLocalNotificationsPlugin});

  /// The notification ID used for scheduled reminder notifications.
  static const int reminderNotificationId = 1;

  /// The notification ID used for scheduled timer completion notifications.
  static const int timerCompleteNotificationId = 2;

  /// The underlying [FlutterLocalNotificationsPlugin] used for notifications.
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin;

  static bool _timeZonesInitialized = false;

  static void _ensureTimeZonesInitialized() {
    if (!_timeZonesInitialized) {
      tz.initializeTimeZones();
      _timeZonesInitialized = true;
    }
  }

  /// Initializes the notification service. Set [headless] if
  /// running in the background.
  Future<void> initialize({required bool headless}) async {
    /// A notification action which triggers a App navigation event
    const navigationActionId = 'id_3';

    // details of app launch
    await _checkAppLaunch();

    // Android notification settings
    final initializationSettingsAndroid = _getAndroidSettings();

    // Darwin notification categories (channels)
    final darwinNotificationCategories = _getDarwinCategories(
      navigationActionId,
    );

    // Darwin notification settings
    final initializationSettingsDarwin = _getDarwinSettings(
      darwinNotificationCategories,
    );

    // Linux Notification Settings
    final initializationSettingsLinux = _getLinuxSettings();

    // Notification settings
    final initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsDarwin,
      macOS: initializationSettingsDarwin,
      linux: initializationSettingsLinux,
    );

    // initialize notifications
    await _initializeFlutterLocalNotificationsPlugin(
      initializationSettings,
      navigationActionId,
    );

    if (!headless) await _requestAndroidNotificationPermission();
  }

  /// Returns the default notification details for when a timer is up.
  NotificationDetails getNotificationDetailsTimesUp() {
    return NotificationDetails(
      android: _getAndroidNotificationDetailsTimesUp(),
      iOS: const DarwinNotificationDetails(),
      macOS: const DarwinNotificationDetails(),
      linux: const LinuxNotificationDetails(),
    );
  }

  /// Generates a random notification ID to be used for local notifications.
  int getNotificationId() {
    final cryptoRandom = Random.secure();
    return cryptoRandom.nextInt(1000000);
  }

  /// Schedules a reminder notification to trigger before the timer completes.
  Future<void> scheduleReminderNotification(
    int reminderMinutes,
    int totalMinutes,
    String title,
    String message, {
    Duration? delayOverride,
  }) async {
    final reminderDelay =
        delayOverride ?? Duration(minutes: totalMinutes - reminderMinutes);
    if (reminderDelay <= Duration.zero) {
      return;
    }

    _ensureTimeZonesInitialized();

    await flutterLocalNotificationsPlugin.zonedSchedule(
      id: reminderNotificationId,
      title: 'Timer Reminder',
      body: 'Your timer will complete in $reminderMinutes minutes',
      scheduledDate: tz.TZDateTime.now(tz.local).add(reminderDelay),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'timer_reminder',
          'Timer Reminders',
          channelDescription: 'Notifications for timer reminders',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
        linux: LinuxNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  /// Cancels any scheduled timer reminder notification.
  Future<void> cancelReminderNotification() async {
    await flutterLocalNotificationsPlugin.cancel(id: reminderNotificationId);
  }

  /// Schedules a one-shot notification to fire when the timer completes.
  Future<void> scheduleTimerCompleteNotification({
    required Duration delay,
    required String title,
    required String message,
  }) async {
    if (delay <= Duration.zero) {
      return;
    }

    _ensureTimeZonesInitialized();

    await flutterLocalNotificationsPlugin.zonedSchedule(
      id: timerCompleteNotificationId,
      title: title,
      body: message,
      scheduledDate: tz.TZDateTime.now(tz.local).add(delay),
      notificationDetails: getNotificationDetailsTimesUp(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: '1',
    );
  }

  /// Cancels any scheduled timer completion notification.
  Future<void> cancelTimerCompleteNotification() async {
    await flutterLocalNotificationsPlugin.cancel(
      id: timerCompleteNotificationId,
    );
  }

  Future<void> _initializeFlutterLocalNotificationsPlugin(
    InitializationSettings initializationSettings,
    String navigationActionId,
  ) async {
    await flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (notificationResponse) {
        switch (notificationResponse.notificationResponseType) {
          case NotificationResponseType.selectedNotification:
          // user selected a notification
          // Handle notification selection
          case NotificationResponseType.selectedNotificationAction:
            // user selected notification action i.e. 'Mark as Read'
            if (notificationResponse.actionId == navigationActionId) {
              // Handle notification action
            }
          case NotificationResponseType.notificationDismissed:
            // user dismissed a notification
            break;
        }
      },
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );
  }

  Future<void> _checkAppLaunch() async {
    final notificationAppLaunchDetails = !kIsWeb && Platform.isLinux
        ? null
        : await flutterLocalNotificationsPlugin
              .getNotificationAppLaunchDetails();

    // determine if action is needed from selected notification
    if (notificationAppLaunchDetails?.didNotificationLaunchApp ?? false) {
      // handle notification selection
      //notificationAppLaunchDetails!.notificationResponse?.payload;
    }
  }

  Future<void> _requestAndroidNotificationPermission() async {
    if (!Platform.isAndroid) return;

    final androidImplementation = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    await androidImplementation?.requestNotificationsPermission();
  }

  AndroidInitializationSettings _getAndroidSettings() {
    return const AndroidInitializationSettings('app_icon');
  }

  List<DarwinNotificationCategory> _getDarwinCategories(
    String navigationActionId,
  ) {
    /// Defines a iOS/MacOS notification category for text input actions.
    const darwinNotificationCategoryText = 'textCategory';

    /// Defines a iOS/MacOS notification category for plain actions.
    const darwinNotificationCategoryPlain = 'plainCategory';

    return <DarwinNotificationCategory>[
      DarwinNotificationCategory(
        darwinNotificationCategoryText,
        actions: <DarwinNotificationAction>[
          DarwinNotificationAction.text(
            'text_1',
            'Action 1',
            buttonTitle: 'Send',
            placeholder: 'Placeholder',
          ),
        ],
      ),
      DarwinNotificationCategory(
        darwinNotificationCategoryPlain,
        actions: <DarwinNotificationAction>[
          DarwinNotificationAction.plain('id_1', 'Action 1'),
          DarwinNotificationAction.plain(
            'id_2',
            'Action 2 (destructive)',
            options: <DarwinNotificationActionOption>{
              DarwinNotificationActionOption.destructive,
            },
          ),
          DarwinNotificationAction.plain(
            navigationActionId,
            'Action 3 (foreground)',
            options: <DarwinNotificationActionOption>{
              DarwinNotificationActionOption.foreground,
            },
          ),
          DarwinNotificationAction.plain(
            'id_4',
            'Action 4 (auth required)',
            options: <DarwinNotificationActionOption>{
              DarwinNotificationActionOption.authenticationRequired,
            },
          ),
        ],
        options: <DarwinNotificationCategoryOption>{
          DarwinNotificationCategoryOption.hiddenPreviewShowTitle,
        },
      ),
    ];
  }

  DarwinInitializationSettings _getDarwinSettings(
    List<DarwinNotificationCategory> darwinNotificationCategories,
  ) {
    return DarwinInitializationSettings(
      notificationCategories: darwinNotificationCategories,
    );
  }

  LinuxInitializationSettings _getLinuxSettings() {
    return LinuxInitializationSettings(
      defaultActionName: 'Open notification',
      defaultIcon: AssetsLinuxIcon('icon/app_icon.png'),
    );
  }

  AndroidNotificationDetails _getAndroidNotificationDetailsTimesUp() {
    return const AndroidNotificationDetails(
      'times_up',
      'Drink Timer Completion',
      channelDescription: 'Notification sent when drink timer has completed',
      importance: Importance.max,
      priority: Priority.max,
      ticker: 'Drink timer has completed.',
    );
  }
}
