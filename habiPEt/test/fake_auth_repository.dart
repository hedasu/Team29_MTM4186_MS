import 'dart:async';
import 'package:habipet/features/auth/models/user_model.dart';
import 'package:habipet/features/auth/repository/auth_repository.dart';

class FakeAuthRepository implements AuthRepository {
  final StreamController<UserModel?> _controller =
      StreamController<UserModel?>.broadcast();

  UserModel? _currentUser;
  AuthException? nextError;
  Duration? actionDelay;
  bool signInCalled = false;
  bool registerCalled = false;
  bool guestSignInCalled = false;
  bool signOutCalled = false;
  bool passwordResetCalled = false;
  bool verificationSent = false;
  bool reloadCalled = false;
  bool passwordChanged = false;
  bool guestLinked = false;
  bool reauthenticated = false;
  bool accountDeleted = false;
  bool nextReloadVerified = true;
  String? lastResetEmail;
  bool? lastRememberMe;
  RegistrationProfileData? lastProfileData;

  FakeAuthRepository({UserModel? initialUser}) : _currentUser = initialUser;

  @override
  UserModel? get currentUser => _currentUser;

  @override
  Stream<UserModel?> authStateChanges() async* {
    yield _currentUser;
    yield* _controller.stream;
  }

  void emitUser(UserModel? user) {
    _currentUser = user;
    _controller.add(user);
  }

  Future<void> _maybeDelayAndThrow() async {
    if (actionDelay != null) {
      await Future<void>.delayed(actionDelay!);
    }
    if (nextError != null) {
      final error = nextError!;
      nextError = null;
      throw error;
    }
  }

  @override
  Future<UserModel> signInWithEmailAndPassword({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    signInCalled = true;
    lastRememberMe = rememberMe;
    await _maybeDelayAndThrow();
    final user = UserModel(
      id: 'uid_${email.trim()}',
      name: email.trim().split('@').first,
      email: email.trim(),
      joinedDate: DateTime.now(),
    );
    emitUser(user);
    return user;
  }

  @override
  Future<UserModel> registerWithEmailAndPassword({
    required String email,
    required String password,
    RegistrationProfileData? profileData,
  }) async {
    registerCalled = true;
    lastProfileData = profileData;
    await _maybeDelayAndThrow();
    final resolvedName = profileData?.fullName.isNotEmpty == true
        ? profileData!.fullName
        : email.trim().split('@').first;
    final user = UserModel(
      id: 'new_${email.trim()}',
      name: resolvedName,
      firstName: profileData?.firstName ?? '',
      lastName: profileData?.lastName ?? '',
      email: email.trim(),
      gender: profileData?.gender,
      birthDate: profileData?.birthDate,
      joinedDate: DateTime.now(),
      kvkkAcceptedAt: profileData?.kvkkAcceptedAt,
    );
    emitUser(user);
    return user;
  }

  @override
  Future<UserModel> signInAnonymously() async {
    guestSignInCalled = true;
    await _maybeDelayAndThrow();
    final user = UserModel(
      id: 'anon_1',
      name: 'Misafir Kullanıcı',
      email: 'Misafir oturumu',
      joinedDate: DateTime.now(),
      isGuest: true,
    );
    emitUser(user);
    return user;
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    passwordResetCalled = true;
    lastResetEmail = email.trim();
    await _maybeDelayAndThrow();
  }

  @override
  Future<void> sendEmailVerification() async {
    verificationSent = true;
    await _maybeDelayAndThrow();
  }

  @override
  Future<UserModel?> reloadUser() async {
    reloadCalled = true;
    await _maybeDelayAndThrow();
    if (_currentUser == null) return null;
    final refreshed = _currentUser!.copyWith(
      isEmailVerified: nextReloadVerified,
    );
    emitUser(refreshed);
    return refreshed;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _maybeDelayAndThrow();
    passwordChanged = true;
  }

  @override
  Future<UserModel> linkGuestWithEmailAndPassword({
    required String email,
    required String password,
    RegistrationProfileData? profileData,
  }) async {
    guestLinked = true;
    await _maybeDelayAndThrow();
    final existing = _currentUser;
    if (existing == null) {
      throw const AuthException('Aktif bir oturum bulunamadı.');
    }
    final upgraded = existing.copyWith(
      name: profileData?.fullName.isNotEmpty == true
          ? profileData!.fullName
          : existing.name,
      firstName: profileData?.firstName ?? existing.firstName,
      lastName: profileData?.lastName ?? existing.lastName,
      email: email.trim(),
      gender: profileData?.gender ?? existing.gender,
      birthDate: profileData?.birthDate ?? existing.birthDate,
      kvkkAcceptedAt: profileData?.kvkkAcceptedAt ?? existing.kvkkAcceptedAt,
      isGuest: false,
      isEmailVerified: false,
    );
    emitUser(upgraded);
    return upgraded;
  }

  @override
  Future<void> reauthenticate({required String currentPassword}) async {
    reauthenticated = true;
    await _maybeDelayAndThrow();
  }

  @override
  Future<void> deleteAccount({String? currentPassword}) async {
    accountDeleted = true;
    await _maybeDelayAndThrow();
    emitUser(null);
  }

  @override
  Future<void> updateDisplayName(String displayName) async {
    await _maybeDelayAndThrow();
    if (_currentUser == null) {
      throw const AuthException('Aktif bir kullanıcı oturumu bulunamadı.');
    }
    emitUser(_currentUser!.copyWith(name: displayName.trim()));
  }

  @override
  Future<void> signOut() async {
    signOutCalled = true;
    await _maybeDelayAndThrow();
    emitUser(null);
  }

  Future<void> dispose() => _controller.close();
}
