import 'package:flutter/material.dart';
import '../../habits/models/habit_model.dart';
import '../../../core/constants/app_colors.dart';

class HabitSummaryCard extends StatelessWidget {
  final List<HabitModel> habits;
  final ValueChanged<String> onToggleHabit;
  final VoidCallback onAddHabit;

  const HabitSummaryCard({
    super.key,
    required this.habits,
    required this.onToggleHabit,
    required this.onAddHabit,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SummaryHeaderRow(onAddHabit: onAddHabit),
            const SizedBox(height: 14),
            _HabitsCompactList(
              habits: habits,
              onToggle: onToggleHabit,
              onAddHabit: onAddHabit,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryHeaderRow extends StatelessWidget {
  final VoidCallback onAddHabit;

  const _SummaryHeaderRow({required this.onAddHabit});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Bugünün Görevleri',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        TextButton.icon(
          onPressed: onAddHabit,
          icon: const Icon(Icons.add_rounded, size: 16),
          label: const Text('Ekle', style: TextStyle(fontSize: 12)),
        ),
      ],
    );
  }
}

class _HabitsCompactList extends StatelessWidget {
  final List<HabitModel> habits;
  final ValueChanged<String> onToggle;
  final VoidCallback onAddHabit;

  const _HabitsCompactList({
    required this.habits,
    required this.onToggle,
    required this.onAddHabit,
  });

  @override
  Widget build(BuildContext context) {
    if (habits.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.darkMint.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.darkMint.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            const Text(
              'İlk Alışkanlığına Başla 🌱',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              '1. günündesin! İlk alışkanlığını ekleyerek serini başlat, rozet kazan ve evcil dostunu büyüt.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onAddHabit,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('İlk Alışkanlığını Ekle'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: habits.take(4).map((habit) {
        final isDone = habit.isCompletedToday;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: habit.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        habit.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: isDone ? FontWeight.w500 : FontWeight.w700,
                          decoration: isDone ? TextDecoration.lineThrough : null,
                          color: isDone
                              ? Theme.of(context).textTheme.bodySmall?.color
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _SummaryDayBadge(
                      day: habit.currentStreak,
                      color: habit.color,
                      habitId: habit.id,
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => onToggle(habit.id),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: isDone ? habit.color : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDone ? habit.color : Theme.of(context).dividerColor,
                      width: 1.5,
                    ),
                  ),
                  child: isDone
                      ? const Icon(Icons.check_rounded, color: Colors.white, size: 16)
                      : null,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _SummaryDayBadge extends StatelessWidget {
  final int day;
  final Color color;
  final String? habitId;

  const _SummaryDayBadge({
    required this.day,
    required this.color,
    this.habitId,
  });

  @override
  Widget build(BuildContext context) {
    final tagBg = habitId != null
        ? AppColors.getHabitTagBackground(habitId!, color)
        : color.withValues(alpha: 0.15);
    final textColor = habitId != null
        ? AppColors.getHabitTextAndIconColor(habitId!, color)
        : color;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: tagBg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$day. Gün',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: textColor,
        ),
      ),
    );
  }
}
