import '../../../core/config/managed_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/route_error_screen.dart';
import '../models/guided_workout.dart';
import '../providers/managed_workout_providers.dart';
import 'workouts_screen.dart';
import 'workout_session_screen.dart';

class ManagedWorkoutDestination extends ConsumerStatefulWidget {
  const ManagedWorkoutDestination({required this.id, this.pace, super.key});
  final String id;
  final WorkoutPace? pace;
  @override
  ConsumerState<ManagedWorkoutDestination> createState() =>
      _ManagedWorkoutDestinationState();
}

class _ManagedWorkoutDestinationState
    extends ConsumerState<ManagedWorkoutDestination> {
  Widget? _activeSession;
  @override
  void didUpdateWidget(covariant ManagedWorkoutDestination oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id || oldWidget.pace != widget.pace) {
      _activeSession = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_activeSession != null) return _activeSession!;
    return ref
        .watch(managedWorkoutsProvider)
        .when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (error, stack) => Scaffold(
            appBar: AppBar(title: const Text('Buổi tập')),
            body: Center(
              child: TextButton(
                onPressed: () {
                  ref.invalidate(managedContentProvider('workout_programs'));
                  ref.invalidate(managedContentProvider('workout_movements'));
                },
                child: const Text('Chưa tải được buổi tập. Thử lại'),
              ),
            ),
          ),
          data: (rows) {
            final workout = rows.where((w) => w.id == widget.id).firstOrNull;
            if (workout == null) return const RouteErrorScreen();
            if (widget.pace == null) {
              return WorkoutDetailScreen(workout: workout);
            }
            return _activeSession = WorkoutSessionScreen(
              workout: workout,
              pace: widget.pace!,
            );
          },
        );
  }
}
