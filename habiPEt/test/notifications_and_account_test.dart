import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habipet/app.dart';
import 'package:habipet/core/services/local_notification_service.dart';
import 'package:habipet/core/services/user_data_sync_controller.dart';
import 'package:habipet/features/auth/controller/auth_controller.dart';
import 'package:habipet/features/auth/models/user_model.dart';
import 'package:habipet/features/auth/repository/auth_repository.dart';
import 'package:habipet/features/badges/controller/badge_controller.dart';
import 'package:habipet/features/calendar/controller/calendar_controller.dart';
import 'package:habipet/features/cupboard/controller/cupboard_controller.dart';
import 'package:habipet/features/habits/controller/habit_controller.dart';
import 'package:habipet/features/home/controller/home_controller.dart';
import 'package:habipet/features/market/controller/market_controller.dart';
import 'package:habipet/features/notifications/controller/notification_controller.dart';
import 'package:habipet/features/pets/controller/pet_controller.dart';
import 'package:habipet/features/profile/controller/profile_controller.dart';
import 'fake_auth_repository.dart';
import 'in_memory_user_data_repository.dart';

class FakeLocalNotificationService implements LocalNotificationService {
  int cancelAllCalls = 0;
  int dailyScheduledCount = 0;
  int petScheduledCount = 0;
  final Map<String, bool> habitStartTomorrow = {};
  final List<String> canceledHabitIds = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
    bool soundEnabled = true,
  }) async {
    dailyScheduledCount += 1;
  }

  @override
  Future<void> cancelDailyReminder() async {}

  @override
  Future<void> schedulePetFeedingReminder({
    required String petName,
    required int hour,
    required int minute,
    bool soundEnabled = true,
  }) async {
    petScheduledCount += 1;
  }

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
  }) async {
    habitStartTomorrow[habitId] = startTomorrow;
  }

  @override
  Future<void> cancelHabitReminder(String habitId) async {
    canceledHabitIds.add(habitId);
    habitStartTomorrow.remove(habitId);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls += 1;
    habitStartTomorrow.clear();
  }
}

void main() {
  UserDataSyncController buildSync({
    required FakeAuthRepository authRepo,
    required InMemoryUserDataRepository dataRepo,
    required FakeLocalNotificationService notifService,
  }) {
    final authCtrl = AuthController(repository: authRepo);
    final petCtrl = PetController();
    final habitCtrl = HabitController();
    final badgeCtrl = BadgeController();
    final marketCtrl = MarketController();
    final cupboardCtrl = CupboardController();
    final calendarCtrl = CalendarController();
    final notifCtrl = NotificationController();
    final profileCtrl = ProfileController();
    final homeCtrl = HomeController();

    return UserDataSyncController(
      repository: dataRepo,
      notificationService: notifService,
      authController: authCtrl,
      petController: petCtrl,
      habitController: habitCtrl,
      badgeController: badgeCtrl,
      marketController: marketCtrl,
      cupboardController: cupboardCtrl,
      calendarController: calendarCtrl,
      notificationController: notifCtrl,
      profileController: profileCtrl,
      homeController: homeCtrl,
    );
  }

  group('Local Notification Scheduling & Isolation Tests', () {
    test('Habit notification IDs are stable and positive', () {
      final id1 = LocalNotificationService.habitNotificationId('habit_water');
      final id2 = LocalNotificationService.habitNotificationId('habit_water');
      final id3 = LocalNotificationService.habitNotificationId('habit_sport');
      expect(id1, greaterThan(0));
      expect(id1, equals(id2));
      expect(id1, isNot(equals(id3)));
    });

    test('Completing/deleting habits and switching accounts manage notifications',
        () async {
      final guestUser = UserModel(
        id: 'user_1',
        name: 'Ali',
        email: 'ali@habipet.app',
        joinedDate: DateTime.now(),
      );
      final authRepo = FakeAuthRepository(initialUser: guestUser);
      final dataRepo = InMemoryUserDataRepository();
      final notifService = FakeLocalNotificationService();
      final sync = buildSync(
        authRepo: authRepo,
        dataRepo: dataRepo,
        notifService: notifService,
      );

      sync.handleUserChanged(null, guestUser.id);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(notifService.dailyScheduledCount, greaterThanOrEqualTo(1));
      expect(notifService.petScheduledCount, greaterThanOrEqualTo(1));

      final habit = sync.habitController.addHabit(
        title: 'Su İçme',
        target: '8 bardak',
        category: 'Sağlık',
        icon: Icons.water_drop_rounded,
        color: Colors.blue,
        reminderHour: 10,
        reminderMinute: 30,
      );
      sync.persistHabit(habit);
      await Future<void>.delayed(Duration.zero);
      expect(notifService.habitStartTomorrow[habit.id], isFalse);

      // Completing habit today pushes reminder to tomorrow
      final toggled =
          sync.habitController.toggleHabitCompletion(habit.id, DateTime.now());
      sync.persistHabit(toggled);
      await Future<void>.delayed(Duration.zero);
      expect(notifService.habitStartTomorrow[habit.id], isTrue);

      // Deleting habit cancels its reminder
      final archived = sync.habitController.deleteHabit(habit.id);
      sync.persistHabit(archived);
      await Future<void>.delayed(Duration.zero);
      expect(notifService.canceledHabitIds, contains(habit.id));

      // Account switch cancels ALL previous user's notifications
      final cancelsBefore = notifService.cancelAllCalls;
      sync.handleUserChanged(guestUser.id, null);
      await Future<void>.delayed(Duration.zero);
      expect(notifService.cancelAllCalls, greaterThan(cancelsBefore));

      sync.dispose();
      sync.authController.dispose();
      await authRepo.dispose();
    });
  });

  group('Account Security, Verification, Guest Upgrade & Deletion Tests', () {
    test('Guest upgrade preserves UID and existing Firestore progress', () async {
      final guest = UserModel(
        id: 'guest_keep_uid',
        name: 'Misafir Kullanıcı',
        email: 'Misafir oturumu',
        joinedDate: DateTime.now(),
        isGuest: true,
      );
      final authRepo = FakeAuthRepository(initialUser: guest);
      final dataRepo = InMemoryUserDataRepository();
      final notifService = FakeLocalNotificationService();
      final sync = buildSync(
        authRepo: authRepo,
        dataRepo: dataRepo,
        notifService: notifService,
      );

      sync.handleUserChanged(null, guest.id);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final habit = sync.habitController.addHabit(
        title: 'Kitap',
        target: '20 sayfa',
        category: 'Gelişim',
        icon: Icons.menu_book_rounded,
        color: Colors.amber,
      );
      sync.persistHabit(habit);
      sync.petController.renamePet('Zeytin');
      sync.persistPet();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final err = await sync.upgradeGuestAccount(
        email: 'kalici@habipet.app',
        password: 'password123',
        profileData: const RegistrationProfileData(
          firstName: 'Deniz',
          lastName: 'Kaya',
        ),
      );

      expect(err, isNull);
      expect(authRepo.guestLinked, isTrue);
      expect(sync.authController.currentUser?.id, equals('guest_keep_uid'));
      expect(sync.authController.currentUser?.isGuest, isFalse);
      expect(sync.authController.currentUser?.email, equals('kalici@habipet.app'));
      expect(dataRepo.sessions['guest_keep_uid']!.habits.length, equals(1));
      expect(dataRepo.sessions['guest_keep_uid']!.pet.name, equals('Zeytin'));

      sync.dispose();
      sync.authController.dispose();
      await authRepo.dispose();
    });

    test('Email verification, password change, and secure deletion work', () async {
      final user = UserModel(
        id: 'sec_uid',
        name: 'Ece',
        email: 'ece@habipet.app',
        joinedDate: DateTime.now(),
        isEmailVerified: false,
      );
      final authRepo = FakeAuthRepository(initialUser: user);
      final dataRepo = InMemoryUserDataRepository();
      final notifService = FakeLocalNotificationService();
      final sync = buildSync(
        authRepo: authRepo,
        dataRepo: dataRepo,
        notifService: notifService,
      );

      sync.handleUserChanged(null, user.id);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(await sync.authController.sendEmailVerification(), isTrue);
      expect(authRepo.verificationSent, isTrue);

      expect(await sync.authController.reloadUser(), isTrue);
      expect(sync.authController.currentUser?.isEmailVerified, isTrue);

      expect(
        await sync.authController.changePassword(
          currentPassword: 'oldpassword',
          newPassword: 'newpassword123',
        ),
        isTrue,
      );
      expect(authRepo.passwordChanged, isTrue);

      // Missing password blocks deletion for email user
      final missingErr = await sync.deleteAccountSecurely(currentPassword: '');
      expect(missingErr, isNotNull);
      expect(authRepo.accountDeleted, isFalse);

      // Wrong password blocks Firestore data deletion
      authRepo.nextError = AuthException(
        FirebaseAuthRepository.mapFirebaseErrorCode('wrong-password'),
        code: 'wrong-password',
      );
      final wrongErr = await sync.deleteAccountSecurely(currentPassword: 'bad');
      expect(wrongErr, equals('E-posta adresi veya şifre hatalı.'));
      expect(dataRepo.deletedUids, isEmpty);

      // Valid password deletes Firestore data, cancels notifications, deletes Auth
      final okErr = await sync.deleteAccountSecurely(currentPassword: 'newpassword123');
      expect(okErr, isNull);
      expect(dataRepo.deletedUids, contains('sec_uid'));
      expect(authRepo.accountDeleted, isTrue);
      expect(notifService.cancelAllCalls, greaterThan(0));

      sync.dispose();
      sync.authController.dispose();
      await authRepo.dispose();
    });

    testWidgets('First-use empty home screen shows Day-1 CTA card',
        (WidgetTester tester) async {
      final user = UserModel(
        id: 'fresh_uid',
        name: 'Yeni Kullanıcı',
        email: 'yeni@habipet.app',
        joinedDate: DateTime.now(),
      );
      final authRepo = FakeAuthRepository(initialUser: user);
      final dataRepo = InMemoryUserDataRepository();
      final notifService = FakeLocalNotificationService();

      await tester.pumpWidget(
        HabiPetApp(
          authRepository: authRepo,
          userDataRepository: dataRepo,
          notificationService: notifService,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.drag(find.byType(ListView).first, const Offset(0, -450));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('İlk Alışkanlığına Başla 🌱'), findsOneWidget);
      expect(find.text('İlk Alışkanlığını Ekle'), findsOneWidget);

      await authRepo.dispose();
    });
  });
}
