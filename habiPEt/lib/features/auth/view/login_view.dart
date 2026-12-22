import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/app_scope.dart';
import '../../profile/widgets/gender_birth_date_fields.dart';
import '../controller/auth_controller.dart';
import '../models/user_model.dart';
import '../repository/remember_me_storage.dart';
import '../widgets/auth_text_field.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLogin = true;
  bool _rememberMe = false;
  bool _kvkkAccepted = false;
  bool _hasAttemptedSubmit = false;
  UserGender? _selectedGender;
  DateTime? _selectedBirthDate;

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void initState() {
    super.initState();
    final remembered = RememberMeStorage.load();
    _rememberMe = remembered.enabled;
    if (remembered.enabled && remembered.email.isNotEmpty) {
      _emailController.text = remembered.email;
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validateRequiredName(String? value, String label) {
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

  List<String> _collectMissingOrInvalidFields() {
    final issues = <String>[];
    if (!_isLogin) {
      if (_validateRequiredName(_firstNameController.text, 'Ad') != null) {
        issues.add('Ad');
      }
      if (_validateRequiredName(_lastNameController.text, 'Soyad') != null) {
        issues.add('Soyad');
      }
    }
    if (_validateEmail(_emailController.text) != null) {
      issues.add('E-posta');
    }
    if (_validatePassword(_passwordController.text) != null) {
      issues.add('Şifre');
    }
    if (!_isLogin) {
      if (_validateConfirmPassword(_confirmPasswordController.text) != null) {
        issues.add('Şifre Tekrar');
      }
      if (!_kvkkAccepted) {
        issues.add('KVKK ve Gizlilik onayı');
      }
    }
    return issues;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final isFormValid = _formKey.currentState?.validate() ?? false;
    final isKvkkValid = _isLogin || _kvkkAccepted;

    if (!isFormValid || !isKvkkValid) {
      if (!_hasAttemptedSubmit) {
        setState(() => _hasAttemptedSubmit = true);
      }
      final issues = _collectMissingOrInvalidFields();
      final message = issues.isNotEmpty
          ? 'Lütfen zorunlu alanları eksiksiz ve doğru doldurun: ${issues.join(', ')}.'
          : 'Lütfen zorunlu alanları eksiksiz ve doğru doldurun.';
      context.showAppSnackBar(message, isError: true);
      return;
    }

    final auth = AppScope.of(context).authController;
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (_isLogin) {
      final success = await auth.signIn(
        email: email,
        password: password,
        rememberMe: _rememberMe,
      );
      if (success) {
        RememberMeStorage.save(enabled: _rememberMe, email: email);
      }
      if (success && mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
      return;
    }

    final profileData = RegistrationProfileData(
      firstName: _firstNameController.text.trim(),
      lastName: _lastNameController.text.trim(),
      gender: _selectedGender,
      birthDate: _selectedBirthDate,
      kvkkAcceptedAt: _kvkkAccepted ? DateTime.now() : null,
    );

    final success = await auth.register(
      email: email,
      password: password,
      profileData: profileData,
    );
    if (success && mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _guestLogin() async {
    FocusScope.of(context).unfocus();
    final auth = AppScope.of(context).authController;
    final success = await auth.signInAsGuest();

    if (success && mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _openForgotPasswordDialog() async {
    final auth = AppScope.of(context).authController;
    final emailToReset = await showDialog<String>(
      context: context,
      builder: (_) => _ForgotPasswordDialog(
        initialEmail: _emailController.text.trim(),
        emailValidator: _validateEmail,
      ),
    );

    if (emailToReset == null || emailToReset.isEmpty || !mounted) return;
    final sent = await auth.sendPasswordResetEmail(email: emailToReset);
    if (!mounted) return;

    if (sent) {
      context.showAppSnackBar(
        'Şifre sıfırlama bağlantısı $emailToReset adresine gönderildi.',
      );
    } else if (auth.errorMessage != null) {
      context.showAppSnackBar(auth.errorMessage!, isError: true);
    }
  }

  void _toggleMode() {
    AppScope.of(context).authController.clearError();
    _formKey.currentState?.reset();
    setState(() {
      _isLogin = !_isLogin;
      _hasAttemptedSubmit = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).authController;

    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: _LoginFormContent(
                  formKey: _formKey,
                  firstNameController: _firstNameController,
                  lastNameController: _lastNameController,
                  emailController: _emailController,
                  passwordController: _passwordController,
                  confirmPasswordController: _confirmPasswordController,
                  isLogin: _isLogin,
                  rememberMe: _rememberMe,
                  kvkkAccepted: _kvkkAccepted,
                  showKvkkError: _hasAttemptedSubmit && !_isLogin && !_kvkkAccepted,
                  autovalidateMode: _hasAttemptedSubmit
                      ? AutovalidateMode.onUserInteraction
                      : AutovalidateMode.disabled,
                  selectedGender: _selectedGender,
                  selectedBirthDate: _selectedBirthDate,
                  activeAction: auth.activeAction,
                  errorMessage: auth.errorMessage,
                  nameValidator: _validateRequiredName,
                  emailValidator: _validateEmail,
                  passwordValidator: _validatePassword,
                  confirmPasswordValidator: _validateConfirmPassword,
                  onRememberMeChanged: (v) {
                    setState(() => _rememberMe = v);
                    if (!v) RememberMeStorage.clear();
                  },
                  onKvkkChanged: (v) => setState(() => _kvkkAccepted = v),
                  onGenderChanged: (g) => setState(() => _selectedGender = g),
                  onBirthDateChanged: (d) =>
                      setState(() => _selectedBirthDate = d),
                  onFieldChanged: (_) => auth.clearError(),
                  onForgotPassword: _openForgotPasswordDialog,
                  onSubmit: _submit,
                  onGuestLogin: _guestLogin,
                  onToggleMode: _toggleMode,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LoginFormContent extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController firstNameController;
  final TextEditingController lastNameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final bool isLogin;
  final bool rememberMe;
  final bool kvkkAccepted;
  final bool showKvkkError;
  final AutovalidateMode autovalidateMode;
  final UserGender? selectedGender;
  final DateTime? selectedBirthDate;
  final AuthAction activeAction;
  final String? errorMessage;
  final String? Function(String?, String) nameValidator;
  final String? Function(String?) emailValidator;
  final String? Function(String?) passwordValidator;
  final String? Function(String?) confirmPasswordValidator;
  final ValueChanged<bool> onRememberMeChanged;
  final ValueChanged<bool> onKvkkChanged;
  final ValueChanged<UserGender?> onGenderChanged;
  final ValueChanged<DateTime?> onBirthDateChanged;
  final ValueChanged<String> onFieldChanged;
  final VoidCallback onForgotPassword;
  final VoidCallback onSubmit;
  final VoidCallback onGuestLogin;
  final VoidCallback onToggleMode;

  const _LoginFormContent({
    required this.formKey,
    required this.firstNameController,
    required this.lastNameController,
    required this.emailController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.isLogin,
    required this.rememberMe,
    required this.kvkkAccepted,
    required this.showKvkkError,
    required this.autovalidateMode,
    required this.selectedGender,
    required this.selectedBirthDate,
    required this.activeAction,
    required this.errorMessage,
    required this.nameValidator,
    required this.emailValidator,
    required this.passwordValidator,
    required this.confirmPasswordValidator,
    required this.onRememberMeChanged,
    required this.onKvkkChanged,
    required this.onGenderChanged,
    required this.onBirthDateChanged,
    required this.onFieldChanged,
    required this.onForgotPassword,
    required this.onSubmit,
    required this.onGuestLogin,
    required this.onToggleMode,
  });

  @override
  Widget build(BuildContext context) {
    final isLoading = activeAction != AuthAction.none;

    return Form(
      key: formKey,
      autovalidateMode: autovalidateMode,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _AuthHeaderSection(),
          const SizedBox(height: 28),
          if (!isLogin) ...[
            _NameFieldsRow(
              firstNameController: firstNameController,
              lastNameController: lastNameController,
              enabled: !isLoading,
              validator: nameValidator,
              onChanged: onFieldChanged,
            ),
            const SizedBox(height: 16),
          ],
          AuthTextField(
            controller: emailController,
            label: 'E-posta',
            hint: 'ornek@habipet.app',
            prefixIcon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            enabled: !isLoading,
            validator: emailValidator,
            onChanged: onFieldChanged,
          ),
          const SizedBox(height: 16),
          AuthTextField(
            controller: passwordController,
            label: 'Şifre',
            hint: '••••••••',
            prefixIcon: Icons.lock_outline_rounded,
            isPassword: true,
            textInputAction:
                isLogin ? TextInputAction.done : TextInputAction.next,
            autofillHints: isLogin
                ? const [AutofillHints.password]
                : const [AutofillHints.newPassword],
            enabled: !isLoading,
            validator: passwordValidator,
            onChanged: onFieldChanged,
            onFieldSubmitted: isLogin ? (_) => onSubmit() : null,
          ),
          if (isLogin) ...[
            const SizedBox(height: 8),
            _LoginOptionsRow(
              rememberMe: rememberMe,
              enabled: !isLoading,
              onRememberMeChanged: onRememberMeChanged,
              onForgotPassword: onForgotPassword,
            ),
          ] else ...[
            const SizedBox(height: 16),
            AuthTextField(
              controller: confirmPasswordController,
              label: 'Şifre Tekrar',
              hint: '••••••••',
              prefixIcon: Icons.lock_reset_rounded,
              isPassword: true,
              textInputAction: TextInputAction.done,
              enabled: !isLoading,
              validator: confirmPasswordValidator,
              onChanged: onFieldChanged,
            ),
            const SizedBox(height: 16),
            GenderDropdownField(
              value: selectedGender,
              enabled: !isLoading,
              onChanged: onGenderChanged,
            ),
            const SizedBox(height: 16),
            BirthDatePickerField(
              value: selectedBirthDate,
              enabled: !isLoading,
              onChanged: onBirthDateChanged,
            ),
            const SizedBox(height: 12),
            _LegalNoticeCheckbox(
              accepted: kvkkAccepted,
              showError: showKvkkError,
              enabled: !isLoading,
              onChanged: onKvkkChanged,
            ),
          ],
          if (errorMessage != null) ...[
            const SizedBox(height: 16),
            _AuthErrorBanner(message: errorMessage!),
          ],
          const SizedBox(height: 20),
          _AuthActionButtons(
            isLogin: isLogin,
            activeAction: activeAction,
            onSubmit: onSubmit,
            onGuestLogin: onGuestLogin,
          ),
          const SizedBox(height: 12),
          _ToggleAuthModeButton(
            isLogin: isLogin,
            enabled: !isLoading,
            onToggle: onToggleMode,
          ),
          const _FooterLegalLinks(),
        ],
      ),
    );
  }
}

class _NameFieldsRow extends StatelessWidget {
  final TextEditingController firstNameController;
  final TextEditingController lastNameController;
  final bool enabled;
  final String? Function(String?, String) validator;
  final ValueChanged<String> onChanged;

  const _NameFieldsRow({
    required this.firstNameController,
    required this.lastNameController,
    required this.enabled,
    required this.validator,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextFormField(
            controller: firstNameController,
            enabled: enabled,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: (v) => validator(v, 'Ad'),
            onChanged: onChanged,
            decoration: const InputDecoration(
              labelText: 'Ad',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextFormField(
            controller: lastNameController,
            enabled: enabled,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: (v) => validator(v, 'Soyad'),
            onChanged: onChanged,
            decoration: const InputDecoration(
              labelText: 'Soyad',
            ),
          ),
        ),
      ],
    );
  }
}

class _LoginOptionsRow extends StatelessWidget {
  final bool rememberMe;
  final bool enabled;
  final ValueChanged<bool> onRememberMeChanged;
  final VoidCallback onForgotPassword;

  const _LoginOptionsRow({
    required this.rememberMe,
    required this.enabled,
    required this.onRememberMeChanged,
    required this.onForgotPassword,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: enabled ? () => onRememberMeChanged(!rememberMe) : null,
            borderRadius: BorderRadius.circular(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(
                  value: rememberMe,
                  onChanged: enabled ? (v) => onRememberMeChanged(v ?? false) : null,
                  visualDensity: VisualDensity.compact,
                ),
                const Flexible(
                  child: Text(
                    'Beni Hatırla',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ),
        TextButton(
          onPressed: enabled ? onForgotPassword : null,
          child: const Text(
            'Şifremi Unuttum?',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _LegalNoticeCheckbox extends StatelessWidget {
  final bool accepted;
  final bool showError;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _LegalNoticeCheckbox({
    required this.accepted,
    required this.showError,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final errorColor = Theme.of(context).colorScheme.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Checkbox(
              value: accepted,
              isError: showError,
              onChanged: enabled ? (v) => onChanged(v ?? false) : null,
              visualDensity: VisualDensity.compact,
            ),
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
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
                  const Text(
                    ' taslağını okudum.',
                    style: TextStyle(fontSize: 12),
                  ),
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
                color: errorColor,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }
}

class _FooterLegalLinks extends StatelessWidget {
  const _FooterLegalLinks();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      children: [
        TextButton(
          onPressed: () => Navigator.of(context).pushNamed(AppRouter.kvkkRoute),
          child: const Text('KVKK Aydınlatma', style: TextStyle(fontSize: 11.5)),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pushNamed(AppRouter.privacyPolicyRoute),
          child:
              const Text('Gizlilik Politikası', style: TextStyle(fontSize: 11.5)),
        ),
      ],
    );
  }
}

class _AuthHeaderSection extends StatelessWidget {
  const _AuthHeaderSection();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 92,
          height: 92,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.darkMint.withValues(alpha: 0.28),
                blurRadius: 24,
                spreadRadius: 2,
              ),
            ],
          ),
          alignment: Alignment.center,
          child: const AppLogo(size: 92),
        ),
        const SizedBox(height: 16),
        const Text(
          'habiPEt',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Alışkanlıklarını Büyüt, Evcil Hayvanını Geliştir',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: Theme.of(context).textTheme.bodySmall?.color,
          ),
        ),
      ],
    );
  }
}

class _AuthErrorBanner extends StatelessWidget {
  final String message;

  const _AuthErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final errorColor = Theme.of(context).colorScheme.error;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: errorColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: errorColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: errorColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: errorColor,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthActionButtons extends StatelessWidget {
  final bool isLogin;
  final AuthAction activeAction;
  final VoidCallback onSubmit;
  final VoidCallback onGuestLogin;

  const _AuthActionButtons({
    required this.isLogin,
    required this.activeAction,
    required this.onSubmit,
    required this.onGuestLogin,
  });

  @override
  Widget build(BuildContext context) {
    final isLoading = activeAction != AuthAction.none;
    final isEmailLoading = activeAction == AuthAction.email;
    final isGuestLoading = activeAction == AuthAction.guest;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          onPressed: isLoading ? null : onSubmit,
          child: isEmailLoading
              ? const _ButtonLoadingIndicator()
              : Text(isLogin ? 'Giriş Yap' : 'Kayıt Ol'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: isLoading ? null : onGuestLogin,
          child: isGuestLoading
              ? const _ButtonLoadingIndicator()
              : const Text('Misafir Olarak Keşfet'),
        ),
      ],
    );
  }
}

class _ButtonLoadingIndicator extends StatelessWidget {
  const _ButtonLoadingIndicator();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(strokeWidth: 2.2),
    );
  }
}

class _ForgotPasswordDialog extends StatefulWidget {
  final String initialEmail;
  final String? Function(String?) emailValidator;

  const _ForgotPasswordDialog({
    required this.initialEmail,
    required this.emailValidator,
  });

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Şifremi Unuttum'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Kayıtlı e-posta adresini gir. Şifre sıfırlama bağlantısı gönderilecektir.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              validator: widget.emailValidator,
              decoration: const InputDecoration(
                labelText: 'E-posta',
                hintText: 'ornek@habipet.app',
                prefixIcon: Icon(Icons.email_outlined),
              ),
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
              Navigator.of(context).pop(_emailController.text.trim());
            }
          },
          child: const Text('Gönder'),
        ),
      ],
    );
  }
}

class _ToggleAuthModeButton extends StatelessWidget {
  final bool isLogin;
  final bool enabled;
  final VoidCallback onToggle;

  const _ToggleAuthModeButton({
    required this.isLogin,
    required this.enabled,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: enabled ? onToggle : null,
      child: Text(
        isLogin
            ? 'Hesabın yok mu? Hemen Kayıt Ol'
            : 'Zaten hesabın var mı? Giriş Yap',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
}
