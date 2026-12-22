import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habipet/app.dart';
import 'package:habipet/core/widgets/app_scope.dart';
import 'package:habipet/features/auth/controller/auth_controller.dart';
import 'package:habipet/features/auth/models/user_model.dart';
import 'package:habipet/features/auth/repository/auth_repository.dart';
import 'package:habipet/features/home/view/home_view.dart';
import 'fake_auth_repository.dart';

void main() {
  group('AuthController Unit Tests', () {
    test('Starts unauthenticated when repository has no current user', () async {
      final repo = FakeAuthRepository();
      final controller = AuthController(repository: repo);
      await Future<void>.delayed(Duration.zero);

      expect(controller.isInitialized, isTrue);
      expect(controller.isAuthenticated, isFalse);
      expect(controller.currentUser, isNull);

      controller.dispose();
      await repo.dispose();
    });

    test('Sign in, register, guest login, and sign out update state', () async {
      final repo = FakeAuthRepository();
      final events = <(String?, String?)>[];
      final controller = AuthController(
        repository: repo,
        onUserChanged: (prev, next) => events.add((prev, next)),
      );
      await Future<void>.delayed(Duration.zero);

      final registered = await controller.register(
        email: 'ayse@habipet.app',
        password: 'password123',
      );
      expect(registered, isTrue);
      expect(repo.registerCalled, isTrue);
      expect(controller.currentUser?.email, equals('ayse@habipet.app'));

      final signedOut = await controller.signOut();
      expect(signedOut, isTrue);
      expect(repo.signOutCalled, isTrue);
      expect(controller.isAuthenticated, isFalse);

      final signedIn = await controller.signIn(
        email: 'ayse@habipet.app',
        password: 'password123',
      );
      expect(signedIn, isTrue);
      expect(repo.signInCalled, isTrue);
      expect(controller.currentUser?.email, equals('ayse@habipet.app'));

      await controller.signOut();

      final guestOk = await controller.signInAsGuest();
      expect(guestOk, isTrue);
      expect(repo.guestSignInCalled, isTrue);
      expect(controller.currentUser?.isGuest, isTrue);
      expect(controller.currentUser?.name, equals('Misafir Kullanıcı'));

      expect(events, isNotEmpty);

      controller.dispose();
      await repo.dispose();
    });

    test('Exposes Turkish error messages on AuthException', () async {
      final repo = FakeAuthRepository();
      final controller = AuthController(repository: repo);
      await Future<void>.delayed(Duration.zero);

      repo.nextError = AuthException(
        FirebaseAuthRepository.mapFirebaseErrorCode('wrong-password'),
        code: 'wrong-password',
      );

      final result = await controller.signIn(
        email: 'ayse@habipet.app',
        password: 'wrongpassword',
      );

      expect(result, isFalse);
      expect(controller.errorMessage, equals('E-posta adresi veya şifre hatalı.'));
      expect(controller.isLoading, isFalse);

      controller.clearError();
      expect(controller.errorMessage, isNull);

      controller.dispose();
      await repo.dispose();
    });

    test('Firebase error code mapper returns Turkish messages', () {
      expect(
        FirebaseAuthRepository.mapFirebaseErrorCode('invalid-email'),
        equals('Geçerli bir e-posta adresi girin.'),
      );
      expect(
        FirebaseAuthRepository.mapFirebaseErrorCode('email-already-in-use'),
        equals('Bu e-posta adresi zaten başka bir hesapta kullanılıyor.'),
      );
      expect(
        FirebaseAuthRepository.mapFirebaseErrorCode('weak-password'),
        contains('Şifre çok zayıf'),
      );
      expect(
        FirebaseAuthRepository.mapFirebaseErrorCode('network-request-failed'),
        contains('İnternet bağlantınızı'),
      );
    });
  });

  group('AuthGate & Session Isolation Widget Tests', () {
    testWidgets('Shows LoginView with empty fields when signed out',
        (WidgetTester tester) async {
      final repo = FakeAuthRepository();
      await tester.pumpWidget(HabiPetApp(authRepository: repo));
      await tester.pumpAndSettle();

      expect(find.text('Giriş Yap'), findsOneWidget);
      expect(find.text('Misafir Olarak Keşfet'), findsOneWidget);

      final fields = tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();
      expect(fields.length, equals(2));
      expect(fields[0].controller?.text, isEmpty);
      expect(fields[1].controller?.text, isEmpty);

      await repo.dispose();
    });

    testWidgets('Validates email and password before calling repository',
        (WidgetTester tester) async {
      final repo = FakeAuthRepository();
      await tester.pumpWidget(HabiPetApp(authRepository: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Giriş Yap'));
      await tester.pump();
      expect(find.text('E-posta adresi zorunludur.'), findsOneWidget);
      expect(find.text('Şifre zorunludur.'), findsOneWidget);
      expect(repo.signInCalled, isFalse);

      await tester.enterText(find.byType(TextFormField).at(0), 'gecersiz-mail');
      await tester.enterText(find.byType(TextFormField).at(1), '123');
      await tester.tap(find.text('Giriş Yap'));
      await tester.pump();
      expect(find.text('Geçerli bir e-posta adresi girin.'), findsOneWidget);
      expect(find.text('Şifre en az 6 karakter olmalıdır.'), findsOneWidget);
      expect(repo.signInCalled, isFalse);

      await repo.dispose();
    });

    testWidgets('Profile shows real user info and switching user resets in-memory data',
        (WidgetTester tester) async {
      final userA = UserModel(
        id: 'user_a',
        name: 'Ayşe Kaya',
        email: 'ayse@habipet.app',
        joinedDate: DateTime.now().subtract(const Duration(days: 4)),
      );
      final userB = UserModel(
        id: 'user_b',
        name: 'Mehmet Demir',
        email: 'mehmet@habipet.app',
        joinedDate: DateTime.now(),
      );
      final repo = FakeAuthRepository(initialUser: userA);

      await tester.pumpWidget(HabiPetApp(authRepository: repo));
      await tester.pump(const Duration(milliseconds: 200));

      // Mutate User A's in-memory personal data
      final scope = AppScope.of(tester.element(find.byType(HomeView)));
      scope.petController.renamePet('ÖzelKedi');
      scope.habitController.addHabit(
        title: 'Ayşe Özel Alışkanlık',
        target: '10 dk',
        category: 'Özel',
        icon: Icons.star_rounded,
        color: Colors.amber,
      );
      expect(scope.petController.pet.name, equals('ÖzelKedi'));
      expect(scope.habitController.habitCount, equals(1));

      // Verify User A profile info
      await tester.tap(find.text('Profil'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Ayşe Kaya'), findsOneWidget);
      expect(find.text('ayse@habipet.app'), findsOneWidget);
      expect(find.text('5 gündür birlikteyiz'), findsOneWidget);

      // Switch to User B directly and verify memory reset to fresh Day-1 state
      repo.emitUser(userB);
      await tester.pump(const Duration(milliseconds: 200));

      expect(scope.petController.pet.name, isNot(equals('ÖzelKedi')));
      expect(scope.habitController.habitCount, equals(0));

      await tester.tap(find.text('Profil'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Mehmet Demir'), findsOneWidget);
      expect(find.text('mehmet@habipet.app'), findsOneWidget);
      expect(find.text('1 gündür birlikteyiz'), findsOneWidget);

      await repo.dispose();
    });

    testWidgets('Guest login navigates to home and shows guest profile info',
        (WidgetTester tester) async {
      final repo = FakeAuthRepository();
      await tester.pumpWidget(HabiPetApp(authRepository: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Misafir Olarak Keşfet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(repo.guestSignInCalled, isTrue);
      expect(find.text('Mırnav'), findsOneWidget);

      await tester.tap(find.text('Profil'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Misafir Kullanıcı'), findsOneWidget);
      expect(find.text('Misafir oturumu'), findsOneWidget);
      expect(find.text('Misafir hesap • 1. gün'), findsOneWidget);

      await tester.ensureVisible(find.text('Çıkış Yap'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Çıkış Yap'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(repo.signOutCalled, isTrue);
      expect(find.text('Giriş Yap'), findsOneWidget);

      await repo.dispose();
    });
  });
}
