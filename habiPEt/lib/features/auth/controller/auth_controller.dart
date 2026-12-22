import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/user_model.dart';
import '../repository/auth_repository.dart';

enum AuthAction {
  none,
  email,
  guest,
  signOut,
  passwordReset,
  profileUpdate,
  emailVerification,
  passwordChange,
  guestUpgrade,
  deleteAccount,
}

class AuthController extends ChangeNotifier {
  final AuthRepository _repository;
  final void Function(String? previousUserId, String? nextUserId)? onUserChanged;

  StreamSubscription<UserModel?>? _authSubscription;
  UserModel? _currentUser;
  RegistrationProfileData? _pendingRegistrationData;
  bool _isInitialized = false;
  AuthAction _activeAction = AuthAction.none;
  String? _errorMessage;
  bool _isDisposed = false;

  AuthController({
    AuthRepository? repository,
    this.onUserChanged,
  }) : _repository = repository ?? FirebaseAuthRepository() {
    _listenToAuthState();
  }

  UserModel? get currentUser => _currentUser;
  bool get isInitialized => _isInitialized;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading => _activeAction != AuthAction.none;
  AuthAction get activeAction => _activeAction;
  String? get errorMessage => _errorMessage;

  /// Kayıt akışından gelen profil verisini tek seferlik okur ve temizler.
  RegistrationProfileData? consumePendingRegistrationData() {
    final data = _pendingRegistrationData;
    _pendingRegistrationData = null;
    return data;
  }

  void _listenToAuthState() {
    try {
      _currentUser = _repository.currentUser;
    } catch (_) {
      _currentUser = null;
    }

    _authSubscription = _repository.authStateChanges().listen(
      (user) {
        final previousId = _currentUser?.id;
        _currentUser = _mergeUserData(_currentUser, user);
        _isInitialized = true;
        if (previousId != user?.id) {
          onUserChanged?.call(previousId, user?.id);
        }
        _safeNotify();
      },
      onError: (Object error) {
        _isInitialized = true;
        _errorMessage = error is AuthException
            ? error.message
            : 'Oturum durumu kontrol edilirken bir hata oluştu.';
        _safeNotify();
      },
    );
  }

  UserModel? _mergeUserData(UserModel? existing, UserModel? incoming) {
    if (incoming == null) return null;
    if (existing == null || existing.id != incoming.id) return incoming;
    return incoming.copyWith(
      name: existing.displayName.isNotEmpty ? existing.displayName : incoming.name,
      firstName: existing.firstName.isNotEmpty ? existing.firstName : incoming.firstName,
      lastName: existing.lastName.isNotEmpty ? existing.lastName : incoming.lastName,
      gender: existing.gender ?? incoming.gender,
      birthDate: existing.birthDate ?? incoming.birthDate,
      joinedDate: existing.joinedDate,
      kvkkAcceptedAt: existing.kvkkAcceptedAt ?? incoming.kvkkAcceptedAt,
      isEmailVerified: incoming.isEmailVerified || existing.isEmailVerified,
    );
  }

  Future<bool> signIn({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    return _runAuthAction(AuthAction.email, () async {
      final user = await _repository.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
        rememberMe: rememberMe,
      );
      _applyUserUpdate(user);
    });
  }

  Future<bool> register({
    required String email,
    required String password,
    RegistrationProfileData? profileData,
  }) async {
    return _runAuthAction(AuthAction.email, () async {
      _pendingRegistrationData = profileData;
      try {
        final user = await _repository.registerWithEmailAndPassword(
          email: email.trim(),
          password: password,
          profileData: profileData,
        );
        _applyUserUpdate(user);
      } catch (_) {
        _pendingRegistrationData = null;
        rethrow;
      }
    });
  }

  Future<bool> signInAsGuest() async {
    return _runAuthAction(AuthAction.guest, () async {
      final user = await _repository.signInAnonymously();
      _applyUserUpdate(user);
    });
  }

  Future<bool> sendPasswordResetEmail({required String email}) async {
    return _runAuthAction(AuthAction.passwordReset, () async {
      await _repository.sendPasswordResetEmail(email: email.trim());
    });
  }

  Future<bool> sendEmailVerification() async {
    return _runAuthAction(AuthAction.emailVerification, () async {
      await _repository.sendEmailVerification();
    });
  }

  Future<bool> reloadUser() async {
    return _runAuthAction(AuthAction.emailVerification, () async {
      final refreshed = await _repository.reloadUser();
      if (refreshed != null) {
        _currentUser = _mergeUserData(_currentUser, refreshed)?.copyWith(
          isEmailVerified: refreshed.isEmailVerified,
          isGuest: refreshed.isGuest,
        );
      }
    });
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    return _runAuthAction(AuthAction.passwordChange, () async {
      await _repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
    });
  }

  Future<UserModel?> linkGuestWithEmailAndPassword({
    required String email,
    required String password,
    RegistrationProfileData? profileData,
  }) async {
    UserModel? upgraded;
    final ok = await _runAuthAction(AuthAction.guestUpgrade, () async {
      upgraded = await _repository.linkGuestWithEmailAndPassword(
        email: email.trim(),
        password: password,
        profileData: profileData,
      );
      final current = _currentUser;
      _currentUser = current == null
          ? upgraded
          : current.copyWith(
              name: upgraded!.name,
              firstName: upgraded!.firstName,
              lastName: upgraded!.lastName,
              email: upgraded!.email,
              gender: upgraded!.gender ?? current.gender,
              birthDate: upgraded!.birthDate ?? current.birthDate,
              isGuest: false,
              isEmailVerified: upgraded!.isEmailVerified,
            );
    });
    return ok ? _currentUser : null;
  }

  Future<bool> reauthenticate({required String currentPassword}) async {
    return _runAuthAction(AuthAction.deleteAccount, () async {
      await _repository.reauthenticate(currentPassword: currentPassword);
    });
  }

  Future<bool> deleteAccount({String? currentPassword}) async {
    return _runAuthAction(AuthAction.deleteAccount, () async {
      await _repository.deleteAccount(currentPassword: currentPassword);
      _pendingRegistrationData = null;
      _applyUserUpdate(null);
    });
  }

  Future<bool> signOut() async {
    return _runAuthAction(AuthAction.signOut, () async {
      _pendingRegistrationData = null;
      await _repository.signOut();
      _applyUserUpdate(null);
    });
  }

  Future<bool> updateName(String newName) async {
    final trimmed = newName.trim();
    if (_currentUser == null || trimmed.isEmpty) return false;

    return _runAuthAction(AuthAction.profileUpdate, () async {
      await _repository.updateDisplayName(trimmed);
      _currentUser = _currentUser!.copyWith(name: trimmed);
    });
  }

  /// Firestore'dan yüklenen veya düzenlenen profil bilgisini bellekte günceller.
  void applyProfile(UserModel profile, {bool syncAuthDisplayName = false}) {
    if (_currentUser != null && _currentUser!.id != profile.id) return;
    _currentUser = profile.copyWith(
      isEmailVerified: _currentUser?.isEmailVerified ?? profile.isEmailVerified,
    );
    _safeNotify();
    if (syncAuthDisplayName && profile.displayName.isNotEmpty) {
      unawaited(_safeSyncDisplayName(profile.displayName));
    }
  }

  Future<void> _safeSyncDisplayName(String displayName) async {
    try {
      await _repository.updateDisplayName(displayName);
    } catch (_) {
      // Firestore kaydı başarılıysa auth displayName senkronizasyon hatası akışı bozmaz.
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _safeNotify();
  }

  Future<bool> _runAuthAction(
    AuthAction action,
    Future<void> Function() task,
  ) async {
    if (isLoading) return false;

    _activeAction = action;
    _errorMessage = null;
    _safeNotify();

    try {
      await task();
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage =
          'Kimlik doğrulama sırasında beklenmeyen bir hata oluştu. Lütfen tekrar deneyin.';
      return false;
    } finally {
      _activeAction = AuthAction.none;
      _safeNotify();
    }
  }

  void _applyUserUpdate(UserModel? user) {
    final previousId = _currentUser?.id;
    _currentUser = user;
    _isInitialized = true;
    if (previousId != user?.id) {
      onUserChanged?.call(previousId, user?.id);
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
    _authSubscription?.cancel();
    super.dispose();
  }
}
