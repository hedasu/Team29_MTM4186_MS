import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_scope.dart';
import '../../../core/router/app_router.dart';
import '../widgets/profile_stat_card.dart';
import '../widgets/settings_tile.dart';

class ProfileView extends StatelessWidget {
  const ProfileView({super.key});

  Future<void> _handleLogout(BuildContext context) async {
    final authCtrl = AppScope.of(context).authController;
    final success = await authCtrl.signOut();
    if (!context.mounted) return;
    if (!success && authCtrl.errorMessage != null) {
      context.showAppSnackBar(authCtrl.errorMessage!, isError: true);
    }
  }

  Future<void> _sendVerification(BuildContext context) async {
    final authCtrl = AppScope.of(context).authController;
    final ok = await authCtrl.sendEmailVerification();
    if (!context.mounted) return;
    if (ok) {
      context.showAppSnackBar(
        'Doğrulama bağlantısı e-posta adresine gönderildi.',
      );
    } else if (authCtrl.errorMessage != null) {
      context.showAppSnackBar(authCtrl.errorMessage!, isError: true);
    }
  }

  Future<void> _checkVerification(BuildContext context) async {
    final authCtrl = AppScope.of(context).authController;
    final ok = await authCtrl.reloadUser();
    if (!context.mounted) return;
    if (!ok && authCtrl.errorMessage != null) {
      context.showAppSnackBar(authCtrl.errorMessage!, isError: true);
      return;
    }
    final verified = authCtrl.currentUser?.isEmailVerified ?? false;
    context.showAppSnackBar(
      verified
          ? 'E-posta adresin doğrulandı! ✅'
          : 'E-posta adresin henüz doğrulanmamış. Gelen kutunu kontrol et.',
      isError: !verified,
    );
  }

  Future<void> _showChangePasswordDialog(BuildContext context) async {
    final result = await showDialog<({String current, String next})>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (result == null || !context.mounted) return;

    final authCtrl = AppScope.of(context).authController;
    final ok = await authCtrl.changePassword(
      currentPassword: result.current,
      newPassword: result.next,
    );
    if (!context.mounted) return;
    if (ok) {
      context.showAppSnackBar('Şifren başarıyla güncellendi.');
    } else if (authCtrl.errorMessage != null) {
      context.showAppSnackBar(authCtrl.errorMessage!, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authCtrl = AppScope.of(context).authController;
    final habitCtrl = AppScope.of(context).habitController;
    final badgeCtrl = AppScope.of(context).badgeController;
    final themeCtrl = AppScope.of(context).themeController;

    return ListenableBuilder(
      listenable: Listenable.merge([authCtrl, habitCtrl, badgeCtrl, themeCtrl]),
      builder: (context, _) {
        final user = authCtrl.currentUser;
        final isGuest = user?.isGuest ?? false;
        final isUnverified = user != null && !isGuest && !user.isEmailVerified;

        return Scaffold(
          appBar: AppBar(title: const Text('Profil & Hesap')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              children: [
                _ProfileUserHeader(
                  name: user?.displayName ?? 'Kullanıcı',
                  email: user?.email ?? '',
                  days: user?.daysSinceJoined ?? 1,
                  isGuest: isGuest,
                  isEmailVerified: user?.isEmailVerified ?? false,
                ),
                if (isGuest) ...[
                  const SizedBox(height: 12),
                  _GuestUpgradePromptCard(
                    onUpgrade: () => Navigator.of(context)
                        .pushNamed(AppRouter.upgradeGuestRoute),
                  ),
                ] else if (isUnverified) ...[
                  const SizedBox(height: 12),
                  _EmailVerificationCard(
                    isBusy: authCtrl.isLoading,
                    onResend: () => _sendVerification(context),
                    onCheck: () => _checkVerification(context),
                  ),
                ],
                const SizedBox(height: 20),
                _ProfileStatsGrid(
                  maxStreak: habitCtrl.maxStreak,
                  badgeCount: badgeCtrl.unlockedCount,
                  habitCount: habitCtrl.habitCount,
                  coins: badgeCtrl.totalBadgeCoins,
                ),
                const SizedBox(height: 24),
                _ProfileMenuCard(
                  isDarkMode: themeCtrl.isDarkMode,
                  isSigningOut: authCtrl.isLoading,
                  isGuest: isGuest,
                  onToggleTheme: themeCtrl.toggleTheme,
                  onGoEditProfile: () =>
                      Navigator.of(context).pushNamed(AppRouter.editProfileRoute),
                  onChangePassword: () => _showChangePasswordDialog(context),
                  onGoSettings: () =>
                      Navigator.of(context).pushNamed(AppRouter.settingsRoute),
                  onGoHelp: () =>
                      Navigator.of(context).pushNamed(AppRouter.helpSupportRoute),
                  onGoPet: () => Navigator.of(context)
                      .pushNamed(AppRouter.petSelectionRoute),
                  onLogout: () => _handleLogout(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ProfileUserHeader extends StatelessWidget {
  final String name;
  final String email;
  final int days;
  final bool isGuest;
  final bool isEmailVerified;

  const _ProfileUserHeader({
    required this.name,
    required this.email,
    required this.days,
    required this.isGuest,
    required this.isEmailVerified,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [AppColors.darkMint, AppColors.secondary],
                ),
              ),
              alignment: Alignment.center,
              child: const Text('🌿', style: TextStyle(fontSize: 28)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (email.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      email,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.darkMint.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isGuest
                              ? 'Misafir hesap • $days. gün'
                              : '$days gündür birlikteyiz',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkMint,
                          ),
                        ),
                      ),
                      if (!isGuest && isEmailVerified)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Doğrulandı',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.success,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuestUpgradePromptCard extends StatelessWidget {
  final VoidCallback onUpgrade;

  const _GuestUpgradePromptCard({required this.onUpgrade});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.accentGold.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.accentGold.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.upgrade_rounded, color: AppColors.accentGold),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'İlerlemeni kaybetmemek için misafir hesabını e-posta hesabına dönüştür.',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: onUpgrade,
              child: const Text('Dönüştür'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmailVerificationCard extends StatelessWidget {
  final bool isBusy;
  final VoidCallback onResend;
  final VoidCallback onCheck;

  const _EmailVerificationCard({
    required this.isBusy,
    required this.onResend,
    required this.onCheck,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.accentGold.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.accentGold.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.mark_email_unread_outlined,
                    color: AppColors.accentGold, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'E-posta adresin henüz doğrulanmadı.',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton(
                  onPressed: isBusy ? null : onResend,
                  child: const Text('Yeniden Gönder'),
                ),
                FilledButton(
                  onPressed: isBusy ? null : onCheck,
                  child: const Text('Kontrol Et'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileStatsGrid extends StatelessWidget {
  final int maxStreak;
  final int badgeCount;
  final int habitCount;
  final int coins;

  const _ProfileStatsGrid({
    required this.maxStreak,
    required this.badgeCount,
    required this.habitCount,
    required this.coins,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ProfileStatCard(
            title: 'En Uzun Seri',
            value: '$maxStreak Gün',
            emoji: '🔥',
            color: AppColors.accentOrange,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ProfileStatCard(
            title: 'Kazanılan Rozet',
            value: '$badgeCount Adet',
            emoji: '🎖️',
            color: AppColors.accentPurple,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ProfileStatCard(
            title: 'Jeton Cüzdanı',
            value: '$coins',
            emoji: '🪙',
            color: AppColors.accentGold,
          ),
        ),
      ],
    );
  }
}

class _ProfileMenuCard extends StatelessWidget {
  final bool isDarkMode;
  final bool isSigningOut;
  final bool isGuest;
  final VoidCallback onToggleTheme;
  final VoidCallback onGoEditProfile;
  final VoidCallback onChangePassword;
  final VoidCallback onGoSettings;
  final VoidCallback onGoHelp;
  final VoidCallback onGoPet;
  final VoidCallback onLogout;

  const _ProfileMenuCard({
    required this.isDarkMode,
    required this.isSigningOut,
    required this.isGuest,
    required this.onToggleTheme,
    required this.onGoEditProfile,
    required this.onChangePassword,
    required this.onGoSettings,
    required this.onGoHelp,
    required this.onGoPet,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          SettingsTile(
            icon: Icons.edit_outlined,
            title: 'Profili Düzenle',
            subtitle: 'Ad, soyad ve isteğe bağlı bilgiler',
            onTap: onGoEditProfile,
          ),
          if (!isGuest) ...[
            const Divider(),
            SettingsTile(
              icon: Icons.password_rounded,
              title: 'Şifre Değiştir',
              subtitle: 'Mevcut şifrenle güvenli güncelle',
              onTap: onChangePassword,
            ),
          ],
          const Divider(),
          SettingsTile(
            icon: Icons.palette_outlined,
            title: 'Tema (Koyu / Aydınlık)',
            subtitle: isDarkMode ? 'Sage & Cream Koyu' : 'Sage & Cream Açık',
            trailing: Switch(
              value: isDarkMode,
              onChanged: (_) => onToggleTheme(),
            ),
          ),
          const Divider(),
          SettingsTile(
            icon: Icons.pets_outlined,
            title: 'Evcil Hayvanımı Yönet',
            subtitle: 'Tür ve isim değiştir',
            onTap: onGoPet,
          ),
          const Divider(),
          SettingsTile(
            icon: Icons.settings_outlined,
            title: 'Ayarlar',
            subtitle: 'Bildirimler ve tercihler',
            onTap: onGoSettings,
          ),
          const Divider(),
          SettingsTile(
            icon: Icons.help_outline_rounded,
            title: 'Yardım ve Destek',
            subtitle: 'SSS ve 21 gün kuralı rehberi',
            onTap: onGoHelp,
          ),
          const Divider(),
          SettingsTile(
            icon: Icons.logout_rounded,
            title: isSigningOut ? 'Çıkış Yapılıyor...' : 'Çıkış Yap',
            iconColor: AppColors.error,
            textColor: AppColors.error,
            onTap: isSigningOut ? null : onLogout,
          ),
        ],
      ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Şifre Değiştir'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _currentCtrl,
              obscureText: true,
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Mevcut şifre zorunludur.' : null,
              decoration: const InputDecoration(labelText: 'Mevcut Şifre'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _newCtrl,
              obscureText: true,
              validator: (v) {
                if (v == null || v.isEmpty) return 'Yeni şifre zorunludur.';
                if (v.length < 6) return 'En az 6 karakter olmalıdır.';
                return null;
              },
              decoration: const InputDecoration(labelText: 'Yeni Şifre'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmCtrl,
              obscureText: true,
              validator: (v) => v != _newCtrl.text
                  ? 'Yeni şifreler eşleşmiyor.'
                  : null,
              decoration: const InputDecoration(labelText: 'Yeni Şifre Tekrar'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop((
                current: _currentCtrl.text,
                next: _newCtrl.text,
              ));
            }
          },
          child: const Text('Güncelle'),
        ),
      ],
    );
  }
}
