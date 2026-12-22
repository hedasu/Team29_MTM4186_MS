import 'package:flutter/material.dart';
import '../../../core/widgets/app_bottom_navigation.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/app_scope.dart';
import 'login_view.dart';

/// Uygulama açılışında ve oturum değişimlerinde kullanıcıyı uygun ekrana yönlendirir.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final authCtrl = scope.authController;
    final syncCtrl = scope.userDataSyncController;

    return ListenableBuilder(
      listenable: Listenable.merge([authCtrl, syncCtrl]),
      builder: (context, _) {
        if (!authCtrl.isInitialized) {
          return const _AuthLoadingScreen(message: 'Oturum kontrol ediliyor...');
        }

        final user = authCtrl.currentUser;
        if (user == null) {
          return const LoginView();
        }

        if (syncCtrl.isRemoteEnabled && syncCtrl.isHydrating) {
          return const _AuthLoadingScreen(message: 'Verileriniz yükleniyor...');
        }

        if (syncCtrl.isRemoteEnabled &&
            syncCtrl.hydratedUid != user.id &&
            syncCtrl.syncError != null) {
          return _SyncErrorScreen(
            message: syncCtrl.syncError!,
            onRetry: syncCtrl.retryHydration,
            onSignOut: authCtrl.signOut,
          );
        }

        return AppBottomNavigation(key: ValueKey(user.id));
      },
    );
  }
}

class _AuthLoadingScreen extends StatelessWidget {
  final String message;

  const _AuthLoadingScreen({required this.message});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLogo(size: 72),
              const SizedBox(height: 16),
              const Text(
                'habiPEt',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 18),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).textTheme.bodySmall?.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SyncErrorScreen extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onSignOut;

  const _SyncErrorScreen({
    required this.message,
    required this.onRetry,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.cloud_off_rounded,
                  size: 56,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Tekrar Dene'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onSignOut,
                  child: const Text('Çıkış Yap'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
