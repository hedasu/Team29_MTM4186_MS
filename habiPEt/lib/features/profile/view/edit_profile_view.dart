import 'package:flutter/material.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_scope.dart';
import '../../auth/models/user_model.dart';
import '../widgets/gender_birth_date_fields.dart';

class EditProfileView extends StatefulWidget {
  const EditProfileView({super.key});

  @override
  State<EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<EditProfileView> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  UserGender? _selectedGender;
  DateTime? _selectedBirthDate;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final user = AppScope.of(context).authController.currentUser;
    if (user != null) {
      if (user.firstName.isNotEmpty || user.lastName.isNotEmpty) {
        _firstNameController.text = user.firstName;
        _lastNameController.text = user.lastName;
      } else {
        final parts = user.displayName.split(RegExp(r'\s+'));
        _firstNameController.text = parts.isNotEmpty ? parts.first : '';
        _lastNameController.text =
            parts.length > 1 ? parts.sublist(1).join(' ') : '';
      }
      _selectedGender = user.gender;
      _selectedBirthDate = user.birthDate;
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    super.dispose();
  }

  String? _validateName(String? value, String label) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return '$label zorunludur.';
    if (trimmed.length < 2) return '$label en az 2 karakter olmalıdır.';
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final scope = AppScope.of(context);
    final currentUser = scope.authController.currentUser;
    if (currentUser == null) return;

    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final updated = currentUser.copyWith(
      firstName: firstName,
      lastName: lastName,
      name: '$firstName $lastName'.trim(),
      gender: _selectedGender,
      clearGender: _selectedGender == null,
      birthDate: _selectedBirthDate,
      clearBirthDate: _selectedBirthDate == null,
    );

    final error = await scope.userDataSyncController.saveProfile(updated);
    if (!mounted) return;

    if (error != null) {
      context.showAppSnackBar(error, isError: true);
    } else {
      context.showAppSnackBar('Profil bilgilerin güncellendi.');
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final user = scope.authController.currentUser;
    final syncCtrl = scope.userDataSyncController;

    return ListenableBuilder(
      listenable: syncCtrl,
      builder: (context, _) {
        final isSaving = syncCtrl.isMutating;
        return Scaffold(
          appBar: AppBar(title: const Text('Profili Düzenle')),
          body: SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (user != null && user.email.isNotEmpty)
                    _ReadOnlyEmailField(email: user.email),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _firstNameController,
                    enabled: !isSaving,
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => _validateName(v, 'Ad'),
                    decoration: const InputDecoration(
                      labelText: 'Ad',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _lastNameController,
                    enabled: !isSaving,
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => _validateName(v, 'Soyad'),
                    decoration: const InputDecoration(
                      labelText: 'Soyad',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  GenderDropdownField(
                    value: _selectedGender,
                    enabled: !isSaving,
                    onChanged: (g) => setState(() => _selectedGender = g),
                  ),
                  const SizedBox(height: 16),
                  BirthDatePickerField(
                    value: _selectedBirthDate,
                    enabled: !isSaving,
                    onChanged: (d) => setState(() => _selectedBirthDate = d),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: isSaving ? null : _save,
                    child: isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          )
                        : const Text('Değişiklikleri Kaydet'),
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

class _ReadOnlyEmailField extends StatelessWidget {
  final String email;

  const _ReadOnlyEmailField({required this.email});

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: email,
      readOnly: true,
      enabled: false,
      decoration: const InputDecoration(
        labelText: 'E-posta (Değiştirilemez)',
        prefixIcon: Icon(Icons.email_outlined),
      ),
    );
  }
}
