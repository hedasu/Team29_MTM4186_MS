import 'package:flutter/material.dart';

class ProfileController extends ChangeNotifier {
  bool _soundEnabled = true;
  bool _dailyReminders = true;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 20, minute: 0);
  bool _petReminders = true;
  TimeOfDay _petReminderTime = const TimeOfDay(hour: 19, minute: 0);

  bool get soundEnabled => _soundEnabled;
  bool get dailyReminders => _dailyReminders;
  TimeOfDay get reminderTime => _reminderTime;
  bool get petReminders => _petReminders;
  TimeOfDay get petReminderTime => _petReminderTime;

  void toggleSound(bool value) {
    _soundEnabled = value;
    notifyListeners();
  }

  void toggleDailyReminders(bool value) {
    _dailyReminders = value;
    notifyListeners();
  }

  void setReminderTime(TimeOfDay time) {
    _reminderTime = time;
    notifyListeners();
  }

  void togglePetReminders(bool value) {
    _petReminders = value;
    notifyListeners();
  }

  void setPetReminderTime(TimeOfDay time) {
    _petReminderTime = time;
    notifyListeners();
  }

  /// Oturum değiştiğinde profil tercihlerini varsayılan değerlere döndürür.
  void reset() {
    _soundEnabled = true;
    _dailyReminders = true;
    _reminderTime = const TimeOfDay(hour: 20, minute: 0);
    _petReminders = true;
    _petReminderTime = const TimeOfDay(hour: 19, minute: 0);
    notifyListeners();
  }

  /// Firestore'dan yüklenen tercih ayarlarını uygular.
  void loadSettings({
    required bool soundEnabled,
    required bool dailyReminders,
    required int reminderHour,
    required int reminderMinute,
    bool petReminders = true,
    int petReminderHour = 19,
    int petReminderMinute = 0,
  }) {
    _soundEnabled = soundEnabled;
    _dailyReminders = dailyReminders;
    _reminderTime = TimeOfDay(
      hour: reminderHour.clamp(0, 23),
      minute: reminderMinute.clamp(0, 59),
    );
    _petReminders = petReminders;
    _petReminderTime = TimeOfDay(
      hour: petReminderHour.clamp(0, 23),
      minute: petReminderMinute.clamp(0, 59),
    );
    notifyListeners();
  }
}
