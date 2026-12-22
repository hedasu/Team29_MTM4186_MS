import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/user_model.dart';

/// Uygulama genelinde kullanılan, Türkçe mesaj içeren kimlik doğrulama hatası.
class AuthException implements Exception {
  final String message;
  final String? code;

  const AuthException(this.message, {this.code});

  @override
  String toString() => message;
}

/// Kimlik doğrulama işlemlerini Firebase bağımlılığından soyutlayan depo arayüzü.
abstract class AuthRepository {
  UserModel? get currentUser;

  Stream<UserModel?> authStateChanges();

  Future<UserModel> signInWithEmailAndPassword({
    required String email,
    required String password,
    bool rememberMe = true,
  });

  Future<UserModel> registerWithEmailAndPassword({
    required String email,
    required String password,
    RegistrationProfileData? profileData,
  });

  Future<UserModel> signInAnonymously();

  Future<void> sendPasswordResetEmail({required String email});

  Future<void> sendEmailVerification();

  Future<UserModel?> reloadUser();

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<UserModel> linkGuestWithEmailAndPassword({
    required String email,
    required String password,
    RegistrationProfileData? profileData,
  });

  Future<void> reauthenticate({required String currentPassword});

  Future<void> deleteAccount({String? currentPassword});

  Future<void> updateDisplayName(String displayName);

  Future<void> signOut();
}

/// Firebase Authentication kullanan gerçek [AuthRepository] uygulaması.
class FirebaseAuthRepository implements AuthRepository {
  final FirebaseAuth? _injectedAuth;

  FirebaseAuthRepository({FirebaseAuth? firebaseAuth})
      : _injectedAuth = firebaseAuth;

  FirebaseAuth get _firebaseAuth => _injectedAuth ?? FirebaseAuth.instance;

  @override
  UserModel? get currentUser {
    final user = _firebaseAuth.currentUser;
    return user == null ? null : _mapFirebaseUser(user);
  }

  @override
  Stream<UserModel?> authStateChanges() {
    return _firebaseAuth.authStateChanges().map(
          (user) => user == null ? null : _mapFirebaseUser(user),
        );
  }

  @override
  Future<UserModel> signInWithEmailAndPassword({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    try {
      if (kIsWeb) {
        await _firebaseAuth.setPersistence(
          rememberMe ? Persistence.LOCAL : Persistence.SESSION,
        );
      }

      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user ?? _firebaseAuth.currentUser;
      if (user == null) {
        throw const AuthException(
          'Oturum açılırken kullanıcı bilgisine ulaşılamadı.',
        );
      }
      return _mapFirebaseUser(user);
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseErrorCode(e.code), code: e.code);
    }
  }

  @override
  Future<UserModel> registerWithEmailAndPassword({
    required String email,
    required String password,
    RegistrationProfileData? profileData,
  }) async {
    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user ?? _firebaseAuth.currentUser;
      if (user == null) {
        throw const AuthException(
          'Hesap oluşturulurken kullanıcı bilgisine ulaşılamadı.',
        );
      }

      if (profileData != null && profileData.fullName.isNotEmpty) {
        try {
          await user.updateDisplayName(profileData.fullName);
          await user.reload();
        } catch (_) {
          // DisplayName senkronizasyonu başarısız olsa bile kayıt işlemi tamamlanır.
        }
      }

      // E-posta doğrulama bağlantısını kayıt sonrası arka planda göndermeyi dene.
      try {
        await user.sendEmailVerification();
      } catch (_) {
        // Doğrulama e-postası gönderilemezse kullanıcı profilden yeniden gönderebilir.
      }

      final freshUser = _firebaseAuth.currentUser ?? user;
      final mapped = _mapFirebaseUser(freshUser);
      if (profileData == null) return mapped;

      return mapped.copyWith(
        name: profileData.fullName.isNotEmpty
            ? profileData.fullName
            : mapped.name,
        firstName: profileData.firstName.trim(),
        lastName: profileData.lastName.trim(),
        gender: profileData.gender,
        birthDate: profileData.birthDate,
        kvkkAcceptedAt: profileData.kvkkAcceptedAt,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseErrorCode(e.code), code: e.code);
    }
  }

  @override
  Future<UserModel> signInAnonymously() async {
    try {
      final credential = await _firebaseAuth.signInAnonymously();
      final user = credential.user ?? _firebaseAuth.currentUser;
      if (user == null) {
        throw const AuthException(
          'Misafir oturumu açılırken bir sorun oluştu.',
        );
      }
      return _mapFirebaseUser(user);
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseErrorCode(e.code), code: e.code);
    }
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseErrorCode(e.code), code: e.code);
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user == null) {
        throw const AuthException('Aktif bir kullanıcı oturumu bulunamadı.');
      }
      if (user.isAnonymous) {
        throw const AuthException(
          'Misafir hesaplarında e-posta doğrulaması yapılamaz. Önce hesabınızı e-postaya dönüştürün.',
        );
      }
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseErrorCode(e.code), code: e.code);
    }
  }

  @override
  Future<UserModel?> reloadUser() async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user == null) return null;
      await user.reload();
      final refreshed = _firebaseAuth.currentUser;
      return refreshed == null ? null : _mapFirebaseUser(refreshed);
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseErrorCode(e.code), code: e.code);
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user == null || user.email == null || user.email!.isEmpty) {
        throw const AuthException(
          'Şifre değiştirmek için e-posta ile giriş yapmış olmanız gerekir.',
        );
      }

      final cred = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseErrorCode(e.code), code: e.code);
    }
  }

  @override
  Future<UserModel> linkGuestWithEmailAndPassword({
    required String email,
    required String password,
    RegistrationProfileData? profileData,
  }) async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user == null) {
        throw const AuthException('Aktif bir oturum bulunamadı.');
      }
      if (!user.isAnonymous) {
        throw const AuthException('Bu hesap zaten kalıcı bir hesaba bağlı.');
      }

      final credential = EmailAuthProvider.credential(
        email: email.trim(),
        password: password,
      );
      final linked = await user.linkWithCredential(credential);
      final linkedUser = linked.user ?? _firebaseAuth.currentUser ?? user;

      if (profileData != null && profileData.fullName.isNotEmpty) {
        try {
          await linkedUser.updateDisplayName(profileData.fullName);
        } catch (_) {}
      }

      try {
        await linkedUser.sendEmailVerification();
      } catch (_) {}

      try {
        await linkedUser.reload();
      } catch (_) {}

      final refreshed = _firebaseAuth.currentUser ?? linkedUser;
      final mapped = _mapFirebaseUser(refreshed);
      if (profileData == null) return mapped;

      return mapped.copyWith(
        name: profileData.fullName.isNotEmpty
            ? profileData.fullName
            : mapped.name,
        firstName: profileData.firstName.trim(),
        lastName: profileData.lastName.trim(),
        gender: profileData.gender,
        birthDate: profileData.birthDate,
        kvkkAcceptedAt: profileData.kvkkAcceptedAt,
        isGuest: false,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseErrorCode(e.code), code: e.code);
    }
  }

  @override
  Future<void> reauthenticate({required String currentPassword}) async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user == null) {
        throw const AuthException('Aktif bir kullanıcı oturumu bulunamadı.');
      }
      if (user.isAnonymous) return;
      if (user.email == null || user.email!.isEmpty) {
        throw const AuthException('Doğrulama için e-posta bilgisi bulunamadı.');
      }
      final cred = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(cred);
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseErrorCode(e.code), code: e.code);
    }
  }

  @override
  Future<void> deleteAccount({String? currentPassword}) async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user == null) {
        throw const AuthException('Aktif bir kullanıcı oturumu bulunamadı.');
      }

      if (!user.isAnonymous &&
          user.email != null &&
          user.email!.isNotEmpty &&
          currentPassword != null &&
          currentPassword.isNotEmpty) {
        final cred = EmailAuthProvider.credential(
          email: user.email!,
          password: currentPassword,
        );
        await user.reauthenticateWithCredential(cred);
      }

      await user.delete();
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseErrorCode(e.code), code: e.code);
    }
  }

  @override
  Future<void> updateDisplayName(String displayName) async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user == null) {
        throw const AuthException('Aktif bir kullanıcı oturumu bulunamadı.');
      }
      await user.updateDisplayName(displayName.trim());
      await user.reload();
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseErrorCode(e.code), code: e.code);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _firebaseAuth.signOut();
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseErrorCode(e.code), code: e.code);
    }
  }

  UserModel _mapFirebaseUser(User user) {
    final trimmedDisplayName = user.displayName?.trim() ?? '';
    final email = user.email?.trim() ?? '';

    final String resolvedName;
    if (user.isAnonymous) {
      resolvedName =
          trimmedDisplayName.isNotEmpty ? trimmedDisplayName : 'Misafir Kullanıcı';
    } else if (trimmedDisplayName.isNotEmpty) {
      resolvedName = trimmedDisplayName;
    } else if (email.contains('@')) {
      resolvedName = email.split('@').first;
    } else {
      resolvedName = 'Kullanıcı';
    }

    final parts = resolvedName.split(RegExp(r'\s+'));
    final firstName = user.isAnonymous ? '' : (parts.isNotEmpty ? parts.first : '');
    final lastName =
        user.isAnonymous || parts.length <= 1 ? '' : parts.sublist(1).join(' ');

    return UserModel(
      id: user.uid,
      name: resolvedName,
      firstName: firstName,
      lastName: lastName,
      email: user.isAnonymous ? 'Misafir oturumu' : email,
      joinedDate: user.metadata.creationTime ?? DateTime.now(),
      isGuest: user.isAnonymous,
      isEmailVerified: user.emailVerified,
    );
  }

  /// Firebase Authentication hata kodlarını Türkçe kullanıcı mesajlarına çevirir.
  static String mapFirebaseErrorCode(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Geçerli bir e-posta adresi girin.';
      case 'user-disabled':
        return 'Bu hesap devre dışı bırakılmış. Destek ile iletişime geçin.';
      case 'user-not-found':
        return 'Bu e-posta adresine kayıtlı bir kullanıcı bulunamadı.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'E-posta adresi veya şifre hatalı.';
      case 'email-already-in-use':
      case 'credential-already-in-use':
        return 'Bu e-posta adresi zaten başka bir hesapta kullanılıyor.';
      case 'provider-already-linked':
        return 'Bu hesap zaten bir e-posta adresine bağlı.';
      case 'requires-recent-login':
        return 'Güvenliğiniz için lütfen çıkış yapıp tekrar giriş yaptıktan sonra bu işlemi deneyin.';
      case 'weak-password':
        return 'Şifre çok zayıf. En az 6 karakterli daha güçlü bir şifre seçin.';
      case 'operation-not-allowed':
        return 'Bu işlem şu anda Firebase ayarlarında etkin değil.';
      case 'anonymous-disabled':
      case 'admin-restricted-operation':
        return 'Misafir girişi şu anda etkin değil.';
      case 'too-many-requests':
        return 'Çok fazla deneme yapıldı. Lütfen biraz bekleyip tekrar deneyin.';
      case 'network-request-failed':
        return 'İnternet bağlantınızı kontrol edip tekrar deneyin.';
      case 'channel-error':
        return 'Lütfen ilgili alanları eksiksiz doldurun.';
      case 'user-token-expired':
        return 'Oturum süreniz doldu. Lütfen tekrar giriş yapın.';
      default:
        return 'Kimlik doğrulama sırasında bir hata oluştu ($code). Lütfen tekrar deneyin.';
    }
  }
}
