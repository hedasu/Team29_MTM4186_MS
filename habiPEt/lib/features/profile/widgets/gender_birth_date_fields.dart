import 'package:flutter/material.dart';
import '../../auth/models/user_model.dart';

class GenderDropdownField extends StatelessWidget {
  final UserGender? value;
  final bool enabled;
  final ValueChanged<UserGender?> onChanged;

  const GenderDropdownField({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<UserGender?>(
      initialValue: value,
      isExpanded: true,
      onChanged: enabled ? onChanged : null,
      decoration: const InputDecoration(
        labelText: 'Cinsiyet (İsteğe bağlı)',
        prefixIcon: Icon(Icons.person_outline_rounded),
      ),
      items: [
        const DropdownMenuItem<UserGender?>(
          value: null,
          child: Text('Seçilmedi'),
        ),
        ...UserGender.values.map(
          (gender) => DropdownMenuItem<UserGender?>(
            value: gender,
            child: Text(gender.displayName),
          ),
        ),
      ],
    );
  }
}

class BirthDatePickerField extends StatelessWidget {
  final DateTime? value;
  final bool enabled;
  final ValueChanged<DateTime?> onChanged;

  const BirthDatePickerField({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final initial = value ?? DateTime(now.year - 20, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1920),
      lastDate: now,
      helpText: 'Doğum Tarihini Seçin',
      cancelText: 'İptal',
      confirmText: 'Seç',
    );
    if (picked != null) {
      onChanged(DateTime(picked.year, picked.month, picked.day));
    }
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d.$m.${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final labelText = value == null ? 'Tarih seçin' : _formatDate(value!);
    final muted = value == null
        ? Theme.of(context).textTheme.bodySmall?.color
        : Theme.of(context).textTheme.bodyLarge?.color;

    return InkWell(
      onTap: enabled ? () => _pickDate(context) : null,
      borderRadius: BorderRadius.circular(16),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Doğum Tarihi (İsteğe bağlı)',
          prefixIcon: const Icon(Icons.cake_outlined),
          suffixIcon: value != null && enabled
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  tooltip: 'Temizle',
                  onPressed: () => onChanged(null),
                )
              : const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(labelText, style: TextStyle(color: muted)),
      ),
    );
  }
}
