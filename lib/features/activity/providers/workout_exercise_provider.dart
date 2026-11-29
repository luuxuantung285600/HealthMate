import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/exercise_library_entry.dart';
import 'exercise_library_providers.dart';

/// Maps every guided workout movement to its bundled ExerciseDB animated GIF.
const workoutExerciseIds = {
  'step_jack': 'edb-dK9394r',
  'wall_sit': 'edb-9E25EOx',
  'wall_push': 'edb-NCmbLCw',
  'standing_crunch': 'edb-rbu5UUb',
  'bodyweight_squat': 'edb-LIlE5Tn',
  'reverse_lunge': 'edb-SSsBDwB',
  'march_in_place': 'edb-RJgzwny',
  'kneeling_plank': 'edb-h1ezqSu',
  'glute_bridge': 'edb-u0cNiij',
  'bird_dog': 'edb-iny3m5y',
  'side_plank_left': 'edb-VO2qeJg',
  'side_plank_right': 'edb-VO2qeJg',
  'calf_raise': 'edb-6HmFgmx',
  'hip_hinge': 'edb-RRWFUcw',
};

final workoutExerciseProvider = Provider.autoDispose
    .family<ExerciseLibraryEntry?, String>((ref, movementId) {
      final id = workoutExerciseIds[movementId];
      if (id == null) return null;
      // The confirmed library includes admin overrides and removes archived rows.
      return ref
          .watch(exerciseLibraryProvider)
          .value
          ?.where((entry) => entry.id == id && entry.isActive)
          .firstOrNull;
    });
