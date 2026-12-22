import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

abstract class LocalNotificationService {
  Future<void> initialize();

  Future<bool> requestPermissions();

  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
    bool soundEnabled = true,
  });

  Future<void> cancelDailyReminder();

  Future<void> schedulePetFeedingReminder({
    required String petName,
    required int hour,
    required int minute,
    bool soundEnabled = true,
  });

  Future<void> cancelPetFeedingReminder();

  Future<void> scheduleHabitReminder({
    required String habitId,
    required String title,
    required int hour,
    required int minute,
    bool startTomorrow = false,
    bool soundEnabled = true,
  });

  Future<void> cancelHabitReminder(String habitId);

  Future<void> cancelAll();

  /// Deterministik pozitif bildirim kimliği üretir.
  static int habitNotificationId(String habitId) {
    int hash = 5381;
    for (final unit in habitId.codeUnits) {
      hash = ((hash << 5) + hash + unit) & 0x3fffffff;
    }
    return 10000 + (hash % 900000000);
  }
}

class NoOpLocalNotificationService implements LocalNotificationService {
  const NoOpLocalNotificationService();

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
    bool soundEnabled = true,
  }) async {}

  @override
  Future<void> cancelDailyReminder() async {}

  @override
  Future<void> schedulePetFeedingReminder({
    required String petName,
    required int hour,
    required int minute,
    bool soundEnabled = true,
  }) async {}

  @override
  Future<void> cancelPetFeedingReminder() async {}

  @override
  Future<void> scheduleHabitReminder({
    required String habitId,
    required String title,
    required int hour,
    required int minute,
    bool startTomorrow = false,
    bool soundEnabled = true,
  }) async {}

  @override
  Future<void> cancelHabitReminder(String habitId) async {}

  @override
  Future<void> cancelAll() async {}
}

class FlutterLocalNotificationService implements LocalNotificationService {
  static const int dailyReminderId = 1001;
  static const int petFeedingReminderId = 1002;

  static const String _dailyChannelId = 'habipet_daily_reminders';
  static const String _habitChannelId = 'habipet_habit_reminders';
  static const String _petChannelId = 'habipet_pet_reminders';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _isInitialized = false;

  FlutterLocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  bool get _isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<void> initialize() async {
    if (_isInitialized || !_isSupportedPlatform) return;

    try {
      tz_data.initializeTimeZones();
      await _configureLocalTimeZone();

      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await _plugin.initialize(settings: settings);
      _isInitialized = true;
    } catch (e, st) {
      debugPrint('[LocalNotificationService] initialize failed: $e\n$st');
    }
  }

  Future<void> _configureLocalTimeZone() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      try {
        tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
      } catch (_) {
        tz.setLocalLocation(tz.UTC);
      }
    }
  }

  @override
  Future<bool> requestPermissions() async {
    if (!_isSupportedPlatform) return true;
    await initialize();

    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final granted = await androidPlugin?.requestNotificationsPermission();
        return granted ?? true;
      }

      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        final granted = await iosPlugin?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
    } catch (e, st) {
      debugPrint('[LocalNotificationService] requestPermissions failed: $e\n$st');
    }
    return false;
  }

  @override
  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
    bool soundEnabled = true,
  }) async {
    if (!_isSupportedPlatform) return;
    await initialize();

    try {
      await _plugin.zonedSchedule(
        id: dailyReminderId,
        title: 'Bugünün alışkanlıklarını tamamla 🌿',
        body: 'Günlük hedeflerine bir adım daha yaklaş ve serini koru!',
        scheduledDate: _nextInstanceOfTime(hour, minute),
        notificationDetails: _details(
          channelId: _dailyChannelId,
          channelName: 'Günlük Hatırlatmalar',
          channelDescription: 'Günlük alışkanlık takip hatırlatıcıları',
          soundEnabled: soundEnabled,
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e, st) {
      debugPrint('[LocalNotificationService] scheduleDailyReminder failed: $e\n$st');
    }
  }

  @override
  Future<void> cancelDailyReminder() async {
    if (!_isSupportedPlatform) return;
    try {
      await _plugin.cancel(id: dailyReminderId);
    } catch (e, st) {
      debugPrint('[LocalNotificationService] cancelDailyReminder failed: $e\n$st');
    }
  }

  @override
  Future<void> schedulePetFeedingReminder({
    required String petName,
    required int hour,
    required int minute,
    bool soundEnabled = true,
  }) async {
    if (!_isSupportedPlatform) return;
    await initialize();

    try {
      final safeName = petName.trim().isEmpty ? 'Evcil dostun' : petName.trim();
      await _plugin.zonedSchedule(
        id: petFeedingReminderId,
        title: '$safeName acıkmış olabilir 🐾',
        body: 'Dolabındaki yiyeceklerle onu besleyip XP kazandırmayı unutma!',
        scheduledDate: _nextInstanceOfTime(hour, minute),
        notificationDetails: _details(
          channelId: _petChannelId,
          channelName: 'Evcil Hayvan Besleme',
          channelDescription: 'Evcil hayvan besleme hatırlatıcıları',
          soundEnabled: soundEnabled,
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e, st) {
      debugPrint('[LocalNotificationService] schedulePetFeedingReminder failed: $e\n$st');
    }
  }

  @override
  Future<void> cancelPetFeedingReminder() async {
    if (!_isSupportedPlatform) return;
    try {
      await _plugin.cancel(id: petFeedingReminderId);
    } catch (e, st) {
      debugPrint('[LocalNotificationService] cancelPetFeedingReminder failed: $e\n$st');
    }
  }

  @override
  Future<void> scheduleHabitReminder({
    required String habitId,
    required String title,
    required int hour,
    required int minute,
    bool startTomorrow = false,
    bool soundEnabled = true,
  }) async {
    if (!_isSupportedPlatform) return;
    await initialize();

    try {
      final id = LocalNotificationService.habitNotificationId(habitId);
      await _plugin.zonedSchedule(
        id: id,
        title: '$title zamanı! ✨',
        body: 'Bugünkü hedefini tamamlayıp zincirini güçlendir.',
        scheduledDate: _nextInstanceOfTime(
          hour,
          minute,
          forceTomorrow: startTomorrow,
        ),
        notificationDetails: _details(
          channelId: _habitChannelId,
          channelName: 'Alışkanlık Hatırlatıcıları',
          channelDescription: 'Seçtiğin saatlerde alışkanlık bildirimleri',
          soundEnabled: soundEnabled,
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e, st) {
      debugPrint('[LocalNotificationService] scheduleHabitReminder failed: $e\n$st');
    }
  }

  @override
  Future<void> cancelHabitReminder(String habitId) async {
    if (!_isSupportedPlatform) return;
    try {
      final id = LocalNotificationService.habitNotificationId(habitId);
      await _plugin.cancel(id: id);
    } catch (e, st) {
      debugPrint('[LocalNotificationService] cancelHabitReminder failed: $e\n$st');
    }
  }

  @override
  Future<void> cancelAll() async {
    if (!_isSupportedPlatform) return;
    try {
      await _plugin.cancelAll();
    } catch (e, st) {
      debugPrint('[LocalNotificationService] cancelAll failed: $e\n$st');
    }
  }

  NotificationDetails _details({
    required String channelId,
    required String channelName,
    required String channelDescription,
    required bool soundEnabled,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        playSound: soundEnabled,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: soundEnabled,
      ),
    );
  }

  tz.TZDateTime _nextInstanceOfTime(
    int hour,
    int minute, {
    bool forceTomorrow = false,
  }) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour.clamp(0, 23),
      minute.clamp(0, 59),
    );
    if (forceTomorrow || !scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
