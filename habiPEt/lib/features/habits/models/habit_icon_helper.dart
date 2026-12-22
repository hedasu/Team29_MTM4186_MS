import 'package:flutter/material.dart';

/// Sabit [IconData] eşleştirmeleri; Android ve Web icon tree-shaking ile uyumludur.
class HabitIconHelper {
  HabitIconHelper._();

  static const Map<String, IconData> _byKey = {
    'water': Icons.water_drop_rounded,
    'fitness': Icons.fitness_center_rounded,
    'yoga': Icons.self_improvement_rounded,
    'smoking': Icons.smoke_free_rounded,
    'reading': Icons.menu_book_rounded,
    'favorite': Icons.favorite_rounded,
    'sleep': Icons.bedtime_rounded,
    'run': Icons.directions_run_rounded,
    'savings': Icons.savings_rounded,
    'palette': Icons.palette_rounded,
    'laptop': Icons.laptop_chromebook_rounded,
    'star': Icons.star_rounded,
  };

  static String keyForIcon(IconData icon) {
    for (final entry in _byKey.entries) {
      if (entry.value.codePoint == icon.codePoint) {
        return entry.key;
      }
    }
    return 'star';
  }

  static IconData iconForKey(String? key, {int? codePoint}) {
    if (key != null && _byKey.containsKey(key)) {
      return _byKey[key]!;
    }
    if (codePoint != null) {
      for (final icon in _byKey.values) {
        if (icon.codePoint == codePoint) {
          return icon;
        }
      }
    }
    return Icons.star_rounded;
  }
}
