import '../../../core/config/managed_content.dart';
import 'guided_workout.dart';

String managedText(Map<String, dynamic> d, String key, int max) {
  final value = d[key];
  if (value is! String || value.trim().isEmpty || value.length > max) {
    throw FormatException('Nội dung không hợp lệ: $key');
  }
  return value.trim();
}

int managedInt(Map<String, dynamic> d, String key, int min, int max) {
  final value = d[key];
  if (value is! int || value < min || value > max) {
    throw FormatException('Giá trị không hợp lệ: $key');
  }
  return value;
}

List<GuidedWorkout> mergeManagedWorkouts(
  List<ManagedRow> programs,
  List<ManagedRow> movements,
) {
  final byMovement = {
    for (final w in GuidedWorkouts.all)
      for (final m in w.movements) m.id: m,
  };
  for (final row in movements) {
    final d = row.data;
    if (d['schemaVersion'] != 1 || d['isActive'] is! bool) {
      throw const FormatException('Động tác không hợp lệ.');
    }
    if (d['isActive'] == false) {
      byMovement.remove(row.id);
      continue;
    }
    final pose = MovementPose.values
            .where((p) => p.name == d['pose'])
            .firstOrNull,
        steps = d['steps'];
    if (pose == null ||
        steps is! List ||
        steps.length < 2 ||
        steps.length > 6 ||
        steps.any((s) => s is! String || s.trim().isEmpty || s.length > 400)) {
      throw const FormatException('Hướng dẫn không hợp lệ.');
    }
    byMovement[row.id] = WorkoutMovement(
      row.id,
      managedText(d, 'name', 120),
      managedText(d, 'focus', 160),
      pose,
      steps.cast<String>(),
      managedText(d, 'easier', 400),
    );
  }
  final byProgram = {for (final w in GuidedWorkouts.all) w.id: w};
  for (final row in programs) {
    final d = row.data;
    if (d['schemaVersion'] != 1 || d['isActive'] is! bool) {
      throw const FormatException('Buổi tập không hợp lệ.');
    }
    if (d['isActive'] == false) {
      byProgram.remove(row.id);
      continue;
    }
    final ids = d['movementIds'];
    if (ids is! List ||
        ids.isEmpty ||
        ids.length > 16 ||
        ids.any((id) => id is! String)) {
      throw const FormatException('Thứ tự động tác không hợp lệ.');
    }
    if (ids.any((id) => !byMovement.containsKey(id))) {
      byProgram.remove(row.id);
      continue;
    }
    final work = managedInt(d, 'workSeconds', 10, 120),
        rest = managedInt(d, 'restSeconds', 5, 120),
        rounds = managedInt(d, 'rounds', 1, 4);
    if (5 + ids.length * rounds * (work + rest) - rest > 3600) {
      throw const FormatException('Buổi tập vượt giới hạn.');
    }
    byProgram[row.id] = GuidedWorkout(
      id: row.id,
      name: managedText(d, 'name', 120),
      subtitle: managedText(d, 'subtitle', 300),
      tag: managedText(d, 'tag', 60),
      equipment: managedText(d, 'equipment', 200),
      movements: [for (final id in ids) byMovement[id]!],
      workSeconds: work,
      restSeconds: rest,
      rounds: rounds,
    );
  }
  return [
    for (final w in byProgram.values)
      if (w.movements.every((m) => byMovement.containsKey(m.id)))
        GuidedWorkout(
          id: w.id,
          name: w.name,
          subtitle: w.subtitle,
          tag: w.tag,
          equipment: w.equipment,
          movements: [for (final m in w.movements) byMovement[m.id]!],
          workSeconds: w.workSeconds,
          restSeconds: w.restSeconds,
          rounds: w.rounds,
        ),
  ];
}
