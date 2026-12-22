import 'package:flutter_test/flutter_test.dart';
import 'package:habipet/app.dart';
import 'package:habipet/features/auth/models/user_model.dart';
import 'package:habipet/features/pets/models/pet_model.dart';
import 'package:habipet/features/pets/controller/pet_controller.dart';
import 'package:habipet/features/habits/controller/habit_controller.dart';
import 'package:habipet/features/badges/controller/badge_controller.dart';
import 'package:habipet/features/cupboard/controller/cupboard_controller.dart';
import 'fake_auth_repository.dart';

void main() {
  group('habiPEt App Widget Smoke Test', () {
    testWidgets('App launches and displays habiPEt title and navigation',
        (WidgetTester tester) async {
      final authRepo = FakeAuthRepository(
        initialUser: UserModel(
          id: 'test_uid',
          name: 'Test Kullanıcı',
          email: 'test@habipet.app',
          joinedDate: DateTime.now().subtract(const Duration(days: 15)),
        ),
      );
      await tester.pumpWidget(HabiPetApp(authRepository: authRepo));
      await tester.pump(const Duration(milliseconds: 100));

      // Dismiss welcome dialog if present
      final dismissButton = find.text('Hadi Başlayalım! 🚀');
      if (dismissButton.evaluate().isNotEmpty) {
        await tester.tap(dismissButton);
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Verify app name and home view elements
      expect(find.text('habiPEt'), findsWidgets);
      expect(find.text('Mırnav'), findsOneWidget);
      expect(find.text('Ana Sayfa'), findsOneWidget);
      expect(find.text('Alışkanlık'), findsOneWidget);
      expect(find.text('Takvim'), findsOneWidget);
      expect(find.text('Rozetler'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);

      await authRepo.dispose();
    });
  });

  group('PetController Progress Preservation Test', () {
    test('Changing pet preserves level, currentExp, maxExp, and age', () {
      final controller = PetController();
      final initialLevel = controller.pet.level;
      final initialExp = controller.pet.currentExp;
      final initialAgeDays = controller.pet.ageInDays;

      // Feed to gain exp
      controller.feedPet(satietyBoost: 20, expBoost: 30);
      expect(controller.pet.currentExp, equals(initialExp + 30));

      // Change species to Dog
      controller.changePetType(PetType.dog);
      expect(controller.pet.type, equals(PetType.dog));
      expect(controller.pet.level, equals(initialLevel));
      expect(controller.pet.currentExp, equals(initialExp + 30));
      expect(controller.pet.ageInDays, equals(initialAgeDays));
    });

    test('Renaming pet updates name', () {
      final controller = PetController();
      controller.renamePet('Pofuduk Dost');
      expect(controller.pet.name, equals('Pofuduk Dost'));
    });
  });

  group('Habit & Badge Sync Test', () {
    test('HabitController provides preloaded habits and streaks', () {
      final controller = HabitController();
      expect(controller.habitCount, equals(5));
      expect(controller.maxStreak, equals(16));
    });

    test('BadgeController tracks 21st day progress as 16/21', () {
      final controller = BadgeController();
      final badge21 = controller.allBadges.firstWhere((b) => b.id == 'special_21_days');
      expect(badge21.progressText, equals('16/21'));
      expect(badge21.isUnlocked, isFalse);
    });

    test('BadgeController tracks multi-habit badges from 2 to 10', () {
      final controller = BadgeController();
      for (int i = 2; i <= 10; i++) {
        final badge = controller.allBadges.firstWhere((b) => b.id == 'multi_habit_$i');
        expect(badge.targetDays, equals(i));
        if (i <= 5) {
          expect(badge.isUnlocked, isTrue);
        } else {
          expect(badge.isUnlocked, isFalse);
          expect(badge.progressText, equals('5/$i'));
        }
      }
    });
  });

  group('Cupboard & Feeding Test', () {
    test('Consuming food removes from cupboard and returns food item', () {
      final controller = CupboardController();
      final initialCount = controller.totalFoodCount;
      final food = controller.consumeFood('food_apple');

      expect(food, isNotNull);
      expect(food!.name, equals('Kırmızı Elma'));
      expect(controller.totalFoodCount, equals(initialCount - 1));
    });
  });
}
