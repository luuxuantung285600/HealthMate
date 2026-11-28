import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/managed_content.dart';
import '../../../core/config/admin_runtime.dart';
import '../models/guided_workout.dart';
import '../models/managed_workouts.dart';

final managedWorkoutsProvider =
    Provider.autoDispose<AsyncValue<List<GuidedWorkout>>>((ref) {
      if (!ref.watch(adminControlsEnabledProvider)) {
        return AsyncData(mergeManagedWorkouts([], []));
      }
      final programs = ref.watch(managedContentProvider('workout_programs'));
      final movements = ref.watch(managedContentProvider('workout_movements'));
      for (final source in [programs, movements]) {
        if (source.hasError) {
          return AsyncError(source.error!, source.stackTrace!);
        }
      }
      if (programs.isLoading || movements.isLoading) {
        return const AsyncLoading();
      }
      try {
        return AsyncData(
          mergeManagedWorkouts(programs.requireValue, movements.requireValue),
        );
      } catch (error, stack) {
        return AsyncError(error, stack);
      }
    });
