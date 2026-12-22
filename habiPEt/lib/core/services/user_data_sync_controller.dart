import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../features/auth/controller/auth_controller.dart';
import '../../features/auth/models/user_model.dart';
import '../../features/badges/controller/badge_controller.dart';
import '../../features/calendar/controller/calendar_controller.dart';
import '../../features/cupboard/controller/cupboard_controller.dart';
import '../../features/habits/controller/habit_controller.dart';
import '../../features/habits/models/habit_model.dart';
import '../../features/home/controller/home_controller.dart';
import '../../features/market/controller/market_controller.dart';
import '../../features/market/models/food_model.dart';
import '../../features/notifications/controller/notification_controller.dart';
import '../../features/pets/controller/pet_controller.dart';
import '../../features/profile/controller/profile_controller.dart';
import 'local_notification_service.dart';
import 'user_data_repository.dart';

class PurchaseActionOutcome {
  final bool success;
  final String? errorMessage;

  const PurchaseActionOutcome({required this.success, this.errorMessage});
}

class FeedActionOutcome {
  final bool success;
  final FeedResult? result;
  final String? errorMessage;

  const FeedActionOutcome({
    required this.success,
    this.result,
    this.errorMessage,
  });
}

/// Oturum açan kullanıcının Firestore verilerini, yerel bildirimlerini ve atomik işlemlerini koordine eder.
class UserDataSyncController extends ChangeNotifier {
  final UserDataRepository? repository;
  final LocalNotificationService notificationService;
  final AuthController authController;
  final PetController petController;
  final HabitController habitController;
  final BadgeController badgeController;
  final MarketController marketController;
  final CupboardController cupboardController;
  final CalendarController calendarController;
  final NotificationController notificationController;
  final ProfileController profileController;
  final HomeController homeController;

  String? _activeUid;
  String? _hydratedUid;
  bool _isHydrating = false;
  bool _isMutating = false;
  String? _syncError;
  bool _isDisposed = false;

  UserDataSyncController({
    required this.repository,
    this.notificationService = const NoOpLocalNotificationService(),
    required this.authController,
    required this.petController,
    required this.habitController,
    required this.badgeController,
    required this.marketController,
    required this.cupboardController,
    required this.calendarController,
    required this.notificationController,
    required this.profileController,
    required this.homeController,
  });

  UserDataRepository? get _repository => repository;

  bool get isRemoteEnabled => _repository != null;
  bool get isHydrating => _isHydrating;
  bool get isMutating => _isMutating;
  String? get syncError => _syncError;
  String? get hydratedUid => _hydratedUid;

  void prepareFreshSession() {
    petController.resetForNewUser();
    habitController.resetForNewUser();
    badgeController.resetForNewUser();
    cupboardController.resetForNewUser();
    calendarController.reset();
    notificationController.resetForNewUser();
    profileController.reset();
    homeController.reset();
  }

  void handleUserChanged(String? previousUserId, String? nextUserId) {
    if (previousUserId == nextUserId && _hydratedUid == nextUserId) return;

    // Hesap değişimi veya çıkışta önceki kullanıcının tüm zamanlanmış bildirimlerini iptal et.
    if (previousUserId != null && previousUserId != nextUserId) {
      unawaited(notificationService.cancelAll());
    }

    _activeUid = nextUserId;
    _hydratedUid = null;
    _syncError = null;
    prepareFreshSession();

    if (nextUserId == null) {
      _isHydrating = false;
      _safeNotify();
      return;
    }

    final user = authController.currentUser;
    if (user == null || user.id != nextUserId) {
      _isHydrating = false;
      _safeNotify();
      return;
    }

    if (_repository == null) {
      _hydratedUid = nextUserId;
      _isHydrating = false;
      _safeNotify();
      return;
    }

    unawaited(_hydrate(user));
  }

  Future<void> retryHydration() async {
    final user = authController.currentUser;
    if (user == null || _repository == null) return;
    _activeUid = user.id;
    await _hydrate(user);
  }

  Future<void> _hydrate(UserModel authUser) async {
    final repo = _repository;
    if (repo == null) return;

    _isHydrating = true;
    _syncError = null;
    _safeNotify();

    try {
      final regData = authController.consumePendingRegistrationData();
      final snapshot = await repo.loadOrCreateUserSession(
        authUser: authUser,
        registrationData: regData,
      );

      if (_activeUid != authUser.id || _isDisposed) return;

      authController.applyProfile(snapshot.profile);
      petController.loadPet(snapshot.pet);
      habitController.loadHabits(snapshot.habits);
      badgeController.loadState(
        badges: snapshot.badges,
        coins: snapshot.coins,
        habits: snapshot.habits,
        selectedHabitId: snapshot.selectedHabitId,
      );
      cupboardController.loadItems(snapshot.cupboardItems);
      profileController.loadSettings(
        soundEnabled: snapshot.soundEnabled,
        dailyReminders: snapshot.dailyReminders,
        reminderHour: snapshot.reminderHour,
        reminderMinute: snapshot.reminderMinute,
        petReminders: snapshot.petReminders,
        petReminderHour: snapshot.petReminderHour,
        petReminderMinute: snapshot.petReminderMinute,
      );

      if (snapshot.isNewUser) {
        notificationController.resetForNewUser();
      } else {
        final days = snapshot.profile.daysSinceJoined;
        if (days <= 1 && snapshot.habits.isEmpty) {
          notificationController.resetForNewUser();
        }
      }

      _hydratedUid = authUser.id;
      unawaited(syncScheduledNotifications());
    } on DataException catch (e) {
      if (_activeUid == authUser.id) {
        _syncError = e.message;
      }
    } catch (e, st) {
      debugPrint('[UserDataSyncController] _hydrate failed: $e\n$st');
      if (_activeUid == authUser.id) {
        _syncError = kDebugMode
            ? 'Kullanıcı verileri yüklenirken bir hata oluştu: $e'
            : 'Kullanıcı verileri yüklenirken bir hata oluştu.';
      }
    } finally {
      if (_activeUid == authUser.id) {
        _isHydrating = false;
        _safeNotify();
      }
    }
  }

  /// Aktif kullanıcının günlük, evcil hayvan besleme ve alışkanlık bildirimlerini senkronize eder.
  Future<void> syncScheduledNotifications() async {
    if (_activeUid == null && authController.currentUser == null) {
      await notificationService.cancelAll();
      return;
    }

    await notificationService.cancelAll();
    await notificationService.initialize();

    if (profileController.dailyReminders) {
      await notificationService.scheduleDailyReminder(
        hour: profileController.reminderTime.hour,
        minute: profileController.reminderTime.minute,
        soundEnabled: profileController.soundEnabled,
      );
    }

    if (profileController.petReminders) {
      await notificationService.schedulePetFeedingReminder(
        petName: petController.pet.name,
        hour: profileController.petReminderTime.hour,
        minute: profileController.petReminderTime.minute,
        soundEnabled: profileController.soundEnabled,
      );
    }

    if (profileController.dailyReminders) {
      for (final habit in habitController.habits) {
        if (habit.hasReminder) {
          await notificationService.scheduleHabitReminder(
            habitId: habit.id,
            title: habit.title,
            hour: habit.reminderHour!,
            minute: habit.reminderMinute!,
            startTomorrow: habit.isCompletedToday,
            soundEnabled: profileController.soundEnabled,
          );
        }
      }
    }
  }

  Future<bool> requestNotificationPermission() async {
    return notificationService.requestPermissions();
  }

  Future<void> syncHabitNotification(HabitModel? habit) async {
    if (habit == null) return;
    if (habit.isArchived || !habit.hasReminder || !profileController.dailyReminders) {
      await notificationService.cancelHabitReminder(habit.id);
      return;
    }
    await notificationService.scheduleHabitReminder(
      habitId: habit.id,
      title: habit.title,
      hour: habit.reminderHour!,
      minute: habit.reminderMinute!,
      startTomorrow: habit.isCompletedToday,
      soundEnabled: profileController.soundEnabled,
    );
  }

  Future<PurchaseActionOutcome> buyFood(FoodModel food) async {
    if (_isMutating) {
      return const PurchaseActionOutcome(
        success: false,
        errorMessage: 'İşleminiz devam ediyor, lütfen bekleyin.',
      );
    }

    final repo = _repository;
    final uid = _activeUid ?? authController.currentUser?.id;

    if (repo == null || uid == null) {
      final success = marketController.buyFood(
        food: food,
        badgeController: badgeController,
        cupboardController: cupboardController,
      );
      return PurchaseActionOutcome(
        success: success,
        errorMessage: success ? null : 'Yeterli jetonun yok!',
      );
    }

    _isMutating = true;
    _safeNotify();
    try {
      final result = await repo.purchaseFoodAtomic(uid: uid, food: food);
      if (_activeUid == uid) {
        badgeController.setCoins(result.newCoins);
        cupboardController.applyItemUpdate(food.id, result.updatedItem);
      }
      return const PurchaseActionOutcome(success: true);
    } on DataException catch (e) {
      return PurchaseActionOutcome(success: false, errorMessage: e.message);
    } catch (_) {
      return const PurchaseActionOutcome(
        success: false,
        errorMessage: 'Satın alma işlemi tamamlanamadı. Lütfen tekrar deneyin.',
      );
    } finally {
      _isMutating = false;
      _safeNotify();
    }
  }

  Future<FeedActionOutcome> feedPet(String foodId) async {
    if (_isMutating) {
      return const FeedActionOutcome(
        success: false,
        errorMessage: 'İşleminiz devam ediyor, lütfen bekleyin.',
      );
    }

    final repo = _repository;
    final uid = _activeUid ?? authController.currentUser?.id;

    if (repo == null || uid == null) {
      final food = cupboardController.consumeFood(foodId);
      if (food == null) {
        return const FeedActionOutcome(
          success: false,
          errorMessage: 'Bu yiyecek dolabında kalmadı.',
        );
      }
      final levelResult = petController.feedPet(
        satietyBoost: food.satietyBoost,
        expBoost: food.expBoost,
      );
      return FeedActionOutcome(
        success: true,
        result: FeedResult(
          updatedPet: petController.pet,
          consumedFood: food,
          remainingItem: null,
          levelUpResult: levelResult,
        ),
      );
    }

    _isMutating = true;
    _safeNotify();
    try {
      final result = await repo.feedPetAtomic(uid: uid, foodId: foodId);
      if (_activeUid == uid) {
        cupboardController.applyItemUpdate(foodId, result.remainingItem);
        petController.loadPet(result.updatedPet);
      }
      return FeedActionOutcome(success: true, result: result);
    } on DataException catch (e) {
      return FeedActionOutcome(success: false, errorMessage: e.message);
    } catch (_) {
      return const FeedActionOutcome(
        success: false,
        errorMessage: 'Besleme işlemi tamamlanamadı. Lütfen tekrar deneyin.',
      );
    } finally {
      _isMutating = false;
      _safeNotify();
    }
  }

  Future<String?> saveProfile(UserModel updatedProfile) async {
    final repo = _repository;
    final uid = _activeUid ?? authController.currentUser?.id;
    if (uid == null) {
      return 'Aktif bir kullanıcı oturumu bulunamadı.';
    }

    _isMutating = true;
    _safeNotify();
    try {
      if (repo != null) {
        await repo.saveProfile(uid, updatedProfile);
      }
      authController.applyProfile(updatedProfile, syncAuthDisplayName: true);
      return null;
    } on DataException catch (e) {
      return e.message;
    } catch (_) {
      return 'Profil bilgileri kaydedilemedi. Lütfen tekrar deneyin.';
    } finally {
      _isMutating = false;
      _safeNotify();
    }
  }

  /// Misafir hesabını UID ve tüm ilerlemeyi koruyarak kalıcı e-posta hesabına dönüştürür.
  Future<String?> upgradeGuestAccount({
    required String email,
    required String password,
    required RegistrationProfileData profileData,
  }) async {
    final upgraded = await authController.linkGuestWithEmailAndPassword(
      email: email,
      password: password,
      profileData: profileData,
    );
    if (upgraded == null) {
      return authController.errorMessage ?? 'Hesap dönüştürülemedi.';
    }

    final repo = _repository;
    if (repo != null) {
      try {
        await repo.saveProfile(upgraded.id, upgraded);
      } on DataException catch (e) {
        return e.message;
      } catch (_) {
        return 'Hesap bağlandı ancak profil bilgileri Firestore\'a kaydedilemedi.';
      }
    }
    return null;
  }

  /// Önce doğrulama yapar, ardından Firestore verilerini, bildirimleri ve Firebase Auth hesabını siler.
  Future<String?> deleteAccountSecurely({String? currentPassword}) async {
    final user = authController.currentUser;
    if (user == null) {
      return 'Aktif bir kullanıcı oturumu bulunamadı.';
    }

    if (!user.isGuest) {
      final pw = currentPassword ?? '';
      if (pw.isEmpty) {
        return 'Hesabınızı silmek için mevcut şifrenizi girin.';
      }
      final reauthOk = await authController.reauthenticate(currentPassword: pw);
      if (!reauthOk) {
        return authController.errorMessage ?? 'Şifre doğrulanamadı.';
      }
    }

    _isMutating = true;
    _safeNotify();
    try {
      final repo = _repository;
      if (repo != null) {
        await repo.deleteAllUserData(user.id);
      }
      await notificationService.cancelAll();
    } on DataException catch (e) {
      return e.message;
    } catch (_) {
      return 'Kullanıcı verileri silinirken bir hata oluştu.';
    } finally {
      _isMutating = false;
      _safeNotify();
    }

    final deleted = await authController.deleteAccount();
    if (!deleted) {
      return authController.errorMessage ?? 'Hesap silinemedi.';
    }
    return null;
  }

  void persistHabit(HabitModel? habit) {
    final repo = _repository;
    final uid = _activeUid ?? authController.currentUser?.id;
    if (habit != null) {
      unawaited(syncHabitNotification(habit));
    }
    if (repo == null || uid == null || habit == null) return;
    unawaited(_safePersist(() => repo.saveHabit(uid, habit)));
  }

  void persistPet() {
    final repo = _repository;
    final uid = _activeUid ?? authController.currentUser?.id;
    if (profileController.petReminders) {
      unawaited(
        notificationService.schedulePetFeedingReminder(
          petName: petController.pet.name,
          hour: profileController.petReminderTime.hour,
          minute: profileController.petReminderTime.minute,
          soundEnabled: profileController.soundEnabled,
        ),
      );
    }
    if (repo == null || uid == null) return;
    unawaited(_safePersist(() => repo.savePet(uid, petController.pet)));
  }

  void persistBadgesAndCoins() {
    final repo = _repository;
    final uid = _activeUid ?? authController.currentUser?.id;
    if (repo == null || uid == null) return;
    unawaited(
      _safePersist(
        () => repo.saveBadgesAndCoins(
          uid,
          badges: badgeController.allBadges,
          coins: badgeController.totalBadgeCoins,
          selectedHabitId: badgeController.selectedHabitId,
        ),
      ),
    );
  }

  void persistSelectedHabitFilter(String? habitId) {
    final repo = _repository;
    final uid = _activeUid ?? authController.currentUser?.id;
    if (repo == null || uid == null) return;
    unawaited(_safePersist(() => repo.saveSelectedHabitFilter(uid, habitId)));
  }

  void persistSettings() {
    unawaited(syncScheduledNotifications());
    final repo = _repository;
    final uid = _activeUid ?? authController.currentUser?.id;
    if (repo == null || uid == null) return;
    unawaited(
      _safePersist(
        () => repo.saveSettings(
          uid,
          soundEnabled: profileController.soundEnabled,
          dailyReminders: profileController.dailyReminders,
          reminderHour: profileController.reminderTime.hour,
          reminderMinute: profileController.reminderTime.minute,
          petReminders: profileController.petReminders,
          petReminderHour: profileController.petReminderTime.hour,
          petReminderMinute: profileController.petReminderTime.minute,
        ),
      ),
    );
  }

  Future<void> _safePersist(Future<void> Function() task) async {
    try {
      await task();
      if (_syncError != null) {
        _syncError = null;
        _safeNotify();
      }
    } on DataException catch (e) {
      _syncError = e.message;
      _safeNotify();
    } catch (_) {
      _syncError = 'Değişiklikler buluta kaydedilemedi.';
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
