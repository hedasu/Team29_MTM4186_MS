import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habipet/app.dart';
import 'package:habipet/core/services/user_data_repository.dart';
import 'package:habipet/core/widgets/app_scope.dart';
import 'package:habipet/features/auth/models/user_model.dart';
import 'package:habipet/features/badges/repository/badge_repository.dart';
import 'package:habipet/features/cupboard/models/cupboard_item_model.dart';
import 'package:habipet/features/habits/models/habit_icon_helper.dart';
import 'package:habipet/features/habits/models/habit_model.dart';
import 'package:habipet/features/home/view/home_view.dart';
import 'package:habipet/features/market/repository/market_repository.dart';
import 'package:habipet/features/pets/models/pet_model.dart';
import 'fake_auth_repository.dart';
import 'in_memory_user_data_repository.dart';

void main() {
  group('New User Day-1 Start & Existing User Preservation', () {
    test('New user starts at Day 1 with 0 progress and no demo data', () async {
      final dataRepo = InMemoryUserDataRepository();
      final user = UserModel(
        id: 'new_uid',
        name: 'Zeynep Ak',
        firstName: 'Zeynep',
        lastName: 'Ak',
        email: 'zeynep@habipet.app',
        joinedDate: DateTime.now().subtract(const Duration(days: 15)),
      );

      final snapshot = await dataRepo.loadOrCreateUserSession(authUser: user);

      expect(snapshot.isNewUser, isTrue);
      expect(snapshot.profile.daysSinceJoined, equals(1));
      expect(snapshot.coins, equals(0));
      expect(snapshot.habits, isEmpty);
      expect(snapshot.cupboardItems, isEmpty);
      expect(snapshot.pet.level, equals(1));
      expect(snapshot.pet.currentExp, equals(0));
      expect(snapshot.pet.ageInDays, equals(1));
      expect(snapshot.badges.every((b) => !b.isUnlocked && b.currentDays == 0), isTrue);
    });

    test('Existing user keeps progress and original start date without reset', () async {
      final dataRepo = InMemoryUserDataRepository();
      final startedAt = DateTime.now().subtract(const Duration(days: 20));
      final existingUser = UserModel(
        id: 'existing_uid',
        name: 'Can Yılmaz',
        firstName: 'Can',
        lastName: 'Yılmaz',
        email: 'can@habipet.app',
        joinedDate: startedAt,
      );
      dataRepo.sessions[existingUser.id] = UserSessionSnapshot(
        profile: existingUser,
        coins: 120,
        pet: PetModel(
          id: 'active_pet',
          name: 'Pamuk',
          type: PetType.dog,
          level: 5,
          currentExp: 40,
          maxExp: 125,
          satiety: 90,
          appStartDate: startedAt,
        ),
        habits: [
          HabitModel(
            id: 'h1',
            title: 'Su İçme',
            target: '2L',
            category: 'Sağlık',
            icon: Icons.water_drop_rounded,
            color: Colors.blue,
            startDate: startedAt,
            currentStreak: 21,
            bestStreak: 21,
          ),
        ],
        badges: BadgeRepository().getFreshBadges(),
        cupboardItems: const [],
      );

      final loaded = await dataRepo.loadOrCreateUserSession(authUser: existingUser);
      expect(loaded.isNewUser, isFalse);
      expect(loaded.profile.daysSinceJoined, equals(21));
      expect(loaded.coins, equals(120));
      expect(loaded.pet.name, equals('Pamuk'));
      expect(loaded.pet.level, equals(5));
      expect(loaded.habits.length, equals(1));
    });
  });

  group('Atomic Market Purchase & Feeding Tests', () {
    test('Purchase uses authoritative catalog price and rejects insufficient funds', () async {
      final dataRepo = InMemoryUserDataRepository();
      final apple = MarketRepository().getAvailableFoods().firstWhere((f) => f.id == 'food_apple');
      final user = UserModel(
        id: 'buyer_uid',
        name: 'Ece',
        email: 'ece@habipet.app',
        joinedDate: DateTime.now(),
      );
      await dataRepo.loadOrCreateUserSession(authUser: user);

      // 0 coins -> fails atomically
      await expectLater(
        () => dataRepo.purchaseFoodAtomic(uid: user.id, food: apple),
        throwsA(isA<DataException>()),
      );
      expect(dataRepo.sessions[user.id]!.cupboardItems, isEmpty);

      // Give 15 coins -> buy apple (10 coins) -> 5 left, 1 apple in cupboard
      await dataRepo.saveBadgesAndCoins(user.id, badges: const [], coins: 15);
      final result = await dataRepo.purchaseFoodAtomic(uid: user.id, food: apple);
      expect(result.newCoins, equals(5));
      expect(result.updatedItem.quantity, equals(1));
      expect(dataRepo.sessions[user.id]!.coins, equals(5));

      // Try buying second apple with 5 coins -> fails without changing inventory
      await expectLater(
        () => dataRepo.purchaseFoodAtomic(uid: user.id, food: apple),
        throwsA(isA<DataException>()),
      );
      expect(dataRepo.sessions[user.id]!.coins, equals(5));
      expect(dataRepo.sessions[user.id]!.cupboardItems.first.quantity, equals(1));
    });

    test('Atomic feeding decrements cupboard and increases pet XP/level', () async {
      final dataRepo = InMemoryUserDataRepository();
      final berry = MarketRepository().getAvailableFoods().firstWhere((f) => f.id == 'food_magic_berry');
      final user = UserModel(
        id: 'feeder_uid',
        name: 'Ali',
        email: 'ali@habipet.app',
        joinedDate: DateTime.now(),
      );
      final session = await dataRepo.loadOrCreateUserSession(authUser: user);
      dataRepo.sessions[user.id] = UserSessionSnapshot(
        profile: session.profile,
        coins: 0,
        pet: session.pet.copyWith(currentExp: 50, maxExp: 100),
        habits: const [],
        badges: session.badges,
        cupboardItems: [CupboardItemModel(food: berry, quantity: 1)],
      );

      final fed = await dataRepo.feedPetAtomic(uid: user.id, foodId: berry.id);
      expect(fed.remainingItem, isNull);
      expect(fed.levelUpResult.leveledUp, isTrue);
      expect(fed.updatedPet.level, equals(2));
      expect(dataRepo.sessions[user.id]!.cupboardItems, isEmpty);
    });
  });

  group('HabitIconHelper & Registration / Forgot Password / Legal Views', () {
    test('HabitIconHelper maps and restores known icons safely', () {
      final key = HabitIconHelper.keyForIcon(Icons.water_drop_rounded);
      expect(key, equals('water'));
      expect(HabitIconHelper.iconForKey(key), equals(Icons.water_drop_rounded));
      expect(HabitIconHelper.iconForKey('unknown'), equals(Icons.star_rounded));
    });

    testWidgets('Registration form collects profile fields and validates confirm password',
        (WidgetTester tester) async {
      final authRepo = FakeAuthRepository();
      final dataRepo = InMemoryUserDataRepository();
      await tester.pumpWidget(
        HabiPetApp(authRepository: authRepo, userDataRepository: dataRepo),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hesabın yok mu? Hemen Kayıt Ol'));
      await tester.pumpAndSettle();

      expect(find.text('Ad'), findsOneWidget);
      expect(find.text('Soyad'), findsOneWidget);
      expect(find.text('Şifre Tekrar'), findsOneWidget);
      expect(find.text('Cinsiyet (İsteğe bağlı)'), findsOneWidget);
      expect(find.text('Doğum Tarihi (İsteğe bağlı)'), findsOneWidget);

      // Boş kayıt formunda tüm zorunlu alanlar için uyarı verilmeli
      await tester.ensureVisible(find.text('Kayıt Ol'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Kayıt Ol'));
      await tester.pump();
      expect(find.text('Ad zorunludur.'), findsOneWidget);
      expect(find.text('Soyad zorunludur.'), findsOneWidget);
      expect(find.text('E-posta adresi zorunludur.'), findsOneWidget);
      expect(find.text('Şifre zorunludur.'), findsOneWidget);
      expect(find.text('Şifre tekrarı zorunludur.'), findsOneWidget);
      expect(
        find.text('Devam etmek için KVKK ve Gizlilik Politikası taslağını onaylayın.'),
        findsOneWidget,
      );
      expect(find.textContaining('Lütfen zorunlu alanları'), findsOneWidget);
      expect(authRepo.registerCalled, isFalse);

      await tester.enterText(find.widgetWithText(TextFormField, 'Ad'), 'Selin');
      await tester.enterText(find.widgetWithText(TextFormField, 'Soyad'), 'Arslan');
      await tester.enterText(find.widgetWithText(TextFormField, 'E-posta'), 'selin@habipet.app');
      await tester.enterText(find.widgetWithText(TextFormField, 'Şifre'), 'secret123');
      await tester.enterText(find.widgetWithText(TextFormField, 'Şifre Tekrar'), 'different');

      await tester.ensureVisible(find.text('Kayıt Ol'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Kayıt Ol'));
      await tester.pump();
      expect(find.text('Şifreler birbiriyle eşleşmiyor.'), findsOneWidget);
      expect(authRepo.registerCalled, isFalse);

      await tester.enterText(find.widgetWithText(TextFormField, 'Şifre Tekrar'), 'secret123');
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.ensureVisible(find.text('Kayıt Ol'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Kayıt Ol'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(authRepo.registerCalled, isTrue);
      expect(authRepo.lastProfileData?.firstName, equals('Selin'));
      expect(authRepo.lastProfileData?.lastName, equals('Arslan'));

      await authRepo.dispose();
    });

    testWidgets('Forgot password calls Firebase reset email and legal drafts open',
        (WidgetTester tester) async {
      final authRepo = FakeAuthRepository();
      final dataRepo = InMemoryUserDataRepository();
      await tester.pumpWidget(
        HabiPetApp(authRepository: authRepo, userDataRepository: dataRepo),
      );
      await tester.pumpAndSettle();

      expect(find.text('Beni Hatırla'), findsOneWidget);
      await tester.tap(find.text('Şifremi Unuttum?'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        ),
        'reset@habipet.app',
      );
      await tester.tap(find.text('Gönder'));
      await tester.pumpAndSettle();

      expect(authRepo.passwordResetCalled, isTrue);
      expect(authRepo.lastResetEmail, equals('reset@habipet.app'));

      // SnackBar'ın kapanmasını bekle ve KVKK taslak ekranını aç
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('KVKK Aydınlatma'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('KVKK Aydınlatma'));
      await tester.pumpAndSettle();
      expect(find.text('KVKK Aydınlatma Metni'), findsOneWidget);
      expect(find.textContaining('Akademik Proje Taslağı'), findsOneWidget);

      await authRepo.dispose();
    });

    testWidgets('Profile editing persists changes to repository',
        (WidgetTester tester) async {
      final user = UserModel(
        id: 'edit_uid',
        name: 'Eski Kullanıcı',
        firstName: 'Eski',
        lastName: 'Kullanıcı',
        email: 'edit@habipet.app',
        joinedDate: DateTime.now(),
      );
      final authRepo = FakeAuthRepository(initialUser: user);
      final dataRepo = InMemoryUserDataRepository();

      await tester.pumpWidget(
        HabiPetApp(authRepository: authRepo, userDataRepository: dataRepo),
      );
      await tester.pump(const Duration(milliseconds: 300));

      final scope = AppScope.of(tester.element(find.byType(HomeView)));
      await tester.tap(find.text('Profil'));
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Profili Düzenle'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.enterText(find.widgetWithText(TextFormField, 'Ad'), 'Yeni');
      await tester.enterText(find.widgetWithText(TextFormField, 'Soyad'), 'İsim');
      await tester.tap(find.text('Değişiklikleri Kaydet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(dataRepo.savedProfileUids, contains('edit_uid'));
      expect(scope.authController.currentUser?.displayName, equals('Yeni İsim'));
      expect(find.text('Yeni İsim'), findsOneWidget);

      await authRepo.dispose();
    });
  });
}
