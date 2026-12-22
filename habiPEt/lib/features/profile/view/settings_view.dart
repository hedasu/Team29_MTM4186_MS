import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/app_scope.dart';
import '../controller/profile_controller.dart';
import '../widgets/settings_tile.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  String _formatTime(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _pickTime(
    BuildContext context, {
    required TimeOfDay initialTime,
    required ValueChanged<TimeOfDay> onSelected,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );
    if (picked != null) {
      onSelected(picked);
    }
  }

  Future<void> _showDeleteAccountDialog(BuildContext context) async {
    final scope = AppScope.of(context);
    final user = scope.authController.currentUser;
    if (user == null) return;

    final confirmedPassword = await showDialog<String?>(
      context: context,
      builder: (_) => _DeleteAccountDialog(isGuest: user.isGuest),
    );
    if (confirmedPassword == null || !context.mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    final error = await scope.userDataSyncController.deleteAccountSecurely(
      currentPassword: user.isGuest ? null : confirmedPassword,
    );

    if (error != null) {
      if (context.mounted) {
        context.showAppSnackBar(error, isError: true);
      } else {
        messenger?.showSnackBar(
          SnackBar(content: Text(error), backgroundColor: AppColors.error),
        );
      }
    } else {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Hesabınız ve verileriniz kalıcı olarak silindi.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final themeCtrl = scope.themeController;
    final profileCtrl = scope.profileController;
    final syncCtrl = scope.userDataSyncController;

    return ListenableBuilder(
      listenable: Listenable.merge([themeCtrl, profileCtrl, syncCtrl]),
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('Ayarlar')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _ThemeSettingsCard(
                  isDarkMode: themeCtrl.isDarkMode,
                  onToggle: themeCtrl.toggleTheme,
                ),
                const SizedBox(height: 16),
                _NotificationPreferencesCard(
                  profileCtrl: profileCtrl,
                  formatTime: _formatTime,
                  onToggleDaily: (v) async {
                    profileCtrl.toggleDailyReminders(v);
                    if (v) {
                      final granted =
                          await syncCtrl.requestNotificationPermission();
                      if (!granted && context.mounted) {
                        context.showAppSnackBar(
                          'Bildirim izni verilmedi. Cihaz ayarlarından açabilirsiniz.',
                          isError: true,
                        );
                      }
                    }
                    syncCtrl.persistSettings();
                  },
                  onPickDailyTime: () => _pickTime(
                    context,
                    initialTime: profileCtrl.reminderTime,
                    onSelected: (time) {
                      profileCtrl.setReminderTime(time);
                      syncCtrl.persistSettings();
                    },
                  ),
                  onTogglePet: (v) async {
                    profileCtrl.togglePetReminders(v);
                    if (v) {
                      await syncCtrl.requestNotificationPermission();
                    }
                    syncCtrl.persistSettings();
                  },
                  onPickPetTime: () => _pickTime(
                    context,
                    initialTime: profileCtrl.petReminderTime,
                    onSelected: (time) {
                      profileCtrl.setPetReminderTime(time);
                      syncCtrl.persistSettings();
                    },
                  ),
                  onToggleSound: (v) {
                    profileCtrl.toggleSound(v);
                    syncCtrl.persistSettings();
                  },
                ),
                if (kIsWeb) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Not: Zamanlanmış cihaz bildirimleri Android ve iOS cihazlarda çalışır; Web\'de tercihleriniz hesabınızda saklanır.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).textTheme.bodySmall?.color,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _LegalDocumentsCard(
                  onOpenKvkk: () =>
                      Navigator.of(context).pushNamed(AppRouter.kvkkRoute),
                  onOpenPrivacy: () =>
                      Navigator.of(context).pushNamed(AppRouter.privacyPolicyRoute),
                ),
                const SizedBox(height: 24),
                _AccountDangerCard(
                  isBusy: syncCtrl.isMutating,
                  onDeleteAccount: () => _showDeleteAccountDialog(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ThemeSettingsCard extends StatelessWidget {
  final bool isDarkMode;
  final VoidCallback onToggle;

  const _ThemeSettingsCard({required this.isDarkMode, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          SettingsTile(
            icon: Icons.palette_rounded,
            title: 'Koyu Tema (Sage & Cream)',
            subtitle: isDarkMode
                ? 'Sage & Cream Koyu Tema aktif'
                : 'Sage & Cream Açık Tema aktif',
            trailing: Switch(
              value: isDarkMode,
              onChanged: (_) => onToggle(),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationPreferencesCard extends StatelessWidget {
  final ProfileController profileCtrl;
  final String Function(TimeOfDay) formatTime;
  final ValueChanged<bool> onToggleDaily;
  final VoidCallback onPickDailyTime;
  final ValueChanged<bool> onTogglePet;
  final VoidCallback onPickPetTime;
  final ValueChanged<bool> onToggleSound;

  const _NotificationPreferencesCard({
    required this.profileCtrl,
    required this.formatTime,
    required this.onToggleDaily,
    required this.onPickDailyTime,
    required this.onTogglePet,
    required this.onPickPetTime,
    required this.onToggleSound,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          SettingsTile(
            icon: Icons.notifications_active_outlined,
            title: 'Günlük Hatırlatıcılar',
            subtitle: 'Alışkanlıklarını aksatmaman için anımsatıcı',
            trailing: Switch(
              value: profileCtrl.dailyReminders,
              onChanged: onToggleDaily,
            ),
          ),
          if (profileCtrl.dailyReminders) ...[
            const Divider(),
            SettingsTile(
              icon: Icons.schedule_rounded,
              title: 'Günlük Hatırlatma Saati',
              subtitle: formatTime(profileCtrl.reminderTime),
              onTap: onPickDailyTime,
            ),
          ],
          const Divider(),
          SettingsTile(
            icon: Icons.pets_outlined,
            title: 'Evcil Hayvan Besleme Bildirimi',
            subtitle: 'Dostunu beslemen için günlük hatırlatma',
            trailing: Switch(
              value: profileCtrl.petReminders,
              onChanged: onTogglePet,
            ),
          ),
          if (profileCtrl.petReminders) ...[
            const Divider(),
            SettingsTile(
              icon: Icons.alarm_outlined,
              title: 'Besleme Bildirim Saati',
              subtitle: formatTime(profileCtrl.petReminderTime),
              onTap: onPickPetTime,
            ),
          ],
          const Divider(),
          SettingsTile(
            icon: Icons.volume_up_outlined,
            title: 'Ses Efektleri',
            subtitle: 'Bildirim, besleme ve ödül sesleri',
            trailing: Switch(
              value: profileCtrl.soundEnabled,
              onChanged: onToggleSound,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegalDocumentsCard extends StatelessWidget {
  final VoidCallback onOpenKvkk;
  final VoidCallback onOpenPrivacy;

  const _LegalDocumentsCard({
    required this.onOpenKvkk,
    required this.onOpenPrivacy,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          SettingsTile(
            icon: Icons.description_outlined,
            title: 'KVKK Aydınlatma Metni',
            subtitle: 'Akademik proje taslağı',
            onTap: onOpenKvkk,
          ),
          const Divider(),
          SettingsTile(
            icon: Icons.privacy_tip_outlined,
            title: 'Gizlilik Politikası',
            subtitle: 'Akademik proje taslağı',
            onTap: onOpenPrivacy,
          ),
        ],
      ),
    );
  }
}

class _AccountDangerCard extends StatelessWidget {
  final bool isBusy;
  final VoidCallback onDeleteAccount;

  const _AccountDangerCard({
    required this.isBusy,
    required this.onDeleteAccount,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.error.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: SettingsTile(
        icon: Icons.delete_forever_rounded,
        title: isBusy ? 'Hesap Siliniyor...' : 'Hesabı Kapat & Sıfırla',
        subtitle: 'Tüm verilerini ve ilerlemeni kalıcı sil',
        iconColor: AppColors.error,
        textColor: AppColors.error,
        onTap: isBusy ? null : onDeleteAccount,
      ),
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  final bool isGuest;

  const _DeleteAccountDialog({required this.isGuest});

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Hesabı Kapat & Verileri Sil'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tüm alışkanlıkların, evcil hayvanının gelişimi, rozetlerin ve hesabın kalıcı olarak silinecektir. Bu işlem geri alınamaz.',
              style: TextStyle(fontSize: 13),
            ),
            if (!widget.isGuest) ...[
              const SizedBox(height: 14),
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Mevcut şifre zorunludur.' : null,
                decoration: const InputDecoration(
                  labelText: 'Mevcut Şifreniz',
                  prefixIcon: Icon(Icons.lock_outline_rounded),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () {
            if (!widget.isGuest && !(_formKey.currentState?.validate() ?? false)) {
              return;
            }
            Navigator.of(context).pop(
              widget.isGuest ? '' : _passwordController.text,
            );
          },
          child: const Text('Hesabımı Sil'),
        ),
      ],
    );
  }
}
