import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/app_scope.dart';
import '../../auth/models/user_model.dart';
import '../../auth/widgets/auth_text_field.dart';
import '../widgets/gender_birth_date_fields.dart';

class UpgradeGuestView extends StatefulWidget {
  const UpgradeGuestView({super.key});

  @override
  State<UpgradeGuestView> createState() => _UpgradeGuestViewState();
}

class _UpgradeGuestViewState extends State<UpgradeGuestView> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _hasAttemptedSubmit = false;
  bool _kvkkAccepted = false;
  UserGender? _selectedGender;
  DateTime? _selectedBirthDate;

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validateName(String? value, String label) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return '$label zorunludur.';
    if (trimmed.length < 2) return '$label en az 2 karakter olmalıdır.';
    return null;
  }

  String? _validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'E-posta adresi zorunludur.';
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Geçerli bir e-posta adresi girin.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final raw = value ?? '';
    if (raw.isEmpty) return 'Şifre zorunludur.';
    if (raw.length < 6) return 'Şifre en az 6 karakter olmalıdır.';
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    final raw = value ?? '';
    if (raw.isEmpty) return 'Şifre tekrarı zorunludur.';
    if (raw != _passwordController.text) return 'Şifreler birbiriyle eşleşmiyor.';
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final isFormValid = _formKey.currentState?.validate() ?? false;
    if (!isFormValid || !_kvkkAccepted) {
      if (!_hasAttemptedSubmit) {
        setState(() => _hasAttemptedSubmit = true);
      }
      context.showAppSnackBar(
        'Lütfen zorunlu alanları doldurun ve KVKK onay kutusunu işaretleyin.',
        isError: true,
      );
      return;
    }

    final syncCtrl = AppScope.of(context).userDataSyncController;
    final error = await syncCtrl.upgradeGuestAccount(
      email: _emailController.text.trim(),
      password: _passwordController.text,
      profileData: RegistrationProfileData(
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        gender: _selectedGender,
        birthDate: _selectedBirthDate,
        kvkkAcceptedAt: DateTime.now(),
      ),
    );
    if (!mounted) return;

    if (error != null) {
      context.showAppSnackBar(error, isError: true);
    } else {
      context.showAppSnackBar(
        'Hesabın kalıcı hale getirildi! Tüm ilerlemen korundu ve doğrulama e-postası gönderildi.',
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authCtrl = AppScope.of(context).authController;

    return ListenableBuilder(
      listenable: authCtrl,
      builder: (context, _) {
        final isLoading = authCtrl.isLoading;
        return Scaffold(
          appBar: AppBar(title: const Text('Hesabı Kalıcı Yap')),
          body: SafeArea(
            child: Form(
              key: _formKey,
              autovalidateMode: _hasAttemptedSubmit
                  ? AutovalidateMode.onUserInteraction
                  : AutovalidateMode.disabled,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const _GuestUpgradeBanner(),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _firstNameController,
                    enabled: !isLoading,
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => _validateName(v, 'Ad'),
                    decoration: const InputDecoration(
                      labelText: 'Ad',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _lastNameController,
                    enabled: !isLoading,
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => _validateName(v, 'Soyad'),
                    decoration: const InputDecoration(
                      labelText: 'Soyad',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  AuthTextField(
                    controller: _emailController,
                    label: 'E-posta',
                    hint: 'ornek@habipet.app',
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    enabled: !isLoading,
                    validator: _validateEmail,
                  ),
                  const SizedBox(height: 14),
                  AuthTextField(
                    controller: _passwordController,
                    label: 'Şifre',
                    hint: '••••••••',
                    prefixIcon: Icons.lock_outline_rounded,
                    isPassword: true,
                    enabled: !isLoading,
                    validator: _validatePassword,
                  ),
                  const SizedBox(height: 14),
                  AuthTextField(
                    controller: _confirmPasswordController,
                    label: 'Şifre Tekrar',
                    hint: '••••••••',
                    prefixIcon: Icons.lock_reset_rounded,
                    isPassword: true,
                    enabled: !isLoading,
                    validator: _validateConfirmPassword,
                  ),
                  const SizedBox(height: 14),
                  GenderDropdownField(
                    value: _selectedGender,
                    enabled: !isLoading,
                    onChanged: (g) => setState(() => _selectedGender = g),
                  ),
                  const SizedBox(height: 14),
                  BirthDatePickerField(
                    value: _selectedBirthDate,
                    enabled: !isLoading,
                    onChanged: (d) => setState(() => _selectedBirthDate = d),
                  ),
                  const SizedBox(height: 12),
                  _KvkkRow(
                    accepted: _kvkkAccepted,
                    showError: _hasAttemptedSubmit && !_kvkkAccepted,
                    enabled: !isLoading,
                    onChanged: (v) => setState(() => _kvkkAccepted = v),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: isLoading ? null : _submit,
                    child: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          )
                        : const Text('Hesabımı Dönüştür & Koru'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GuestUpgradeBanner extends StatelessWidget {
  const _GuestUpgradeBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.darkMint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.darkMint.withValues(alpha: 0.35)),
      ),
      child: const Row(
        children: [
          Icon(Icons.verified_user_outlined, color: AppColors.darkMint),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Mevcut UID\'n, alışkanlıkların, rozetlerin, jetonların ve evcil hayvan ilerlemen kaybolmadan kalıcı e-posta hesabına taşınır.',
              style: TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _KvkkRow extends StatelessWidget {
  final bool accepted;
  final bool showError;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _KvkkRow({
    required this.accepted,
    required this.showError,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Checkbox(
              value: accepted,
              isError: showError,
              onChanged: enabled ? (v) => onChanged(v ?? false) : null,
              visualDensity: VisualDensity.compact,
            ),
            Expanded(
              child: Wrap(
                children: [
                  InkWell(
                    onTap: () =>
                        Navigator.of(context).pushNamed(AppRouter.kvkkRoute),
                    child: const Text(
                      'KVKK Aydınlatma Metni',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  const Text(' ve ', style: TextStyle(fontSize: 12)),
                  InkWell(
                    onTap: () => Navigator.of(context)
                        .pushNamed(AppRouter.privacyPolicyRoute),
                    child: const Text(
                      'Gizlilik Politikası',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  const Text(' taslağını okudum.', style: TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
        if (showError)
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 2),
            child: Text(
              'Devam etmek için KVKK ve Gizlilik Politikası taslağını onaylayın.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }
}
