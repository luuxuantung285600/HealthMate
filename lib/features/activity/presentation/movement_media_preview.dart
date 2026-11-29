import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_icons.dart';
import '../models/guided_workout.dart';
import '../providers/workout_exercise_provider.dart';
import 'exercise_gif_preview.dart';

/// Displays the ExerciseDB animated virtual-human GIF for a guided movement.
/// Never renders YouTube clips or external video placeholders.
class MovementMediaPreview extends ConsumerWidget {
  const MovementMediaPreview({
    required this.movement,
    this.height = 190,
    this.onTap,
    super.key,
  });

  final WorkoutMovement movement;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = ref.watch(workoutExerciseProvider(movement.id));
    if (exercise != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: ExerciseGifPreview(entry: exercise, stage: true, height: height),
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF191826) : const Color(0xFFF1F2F8),
          borderRadius: BorderRadius.circular(20),
        ),
        alignment: Alignment.center,
        child: Icon(
          AppIcons.workout,
          size: 48,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
