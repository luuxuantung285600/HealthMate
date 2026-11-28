import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate/core/config/managed_content.dart';
import 'package:healthmate/core/config/admin_runtime.dart';
import 'package:healthmate/features/activity/models/guided_workout.dart';
import 'package:healthmate/features/activity/models/managed_workouts.dart';
import 'package:healthmate/features/activity/providers/managed_workout_providers.dart';
import 'package:healthmate/features/daily_quest/domain/managed_quest.dart';
import 'package:healthmate/features/daily_quest/models/daily_quest.dart';

Map<String, dynamic> program({bool active = true}) => {
  'schemaVersion': 1,
  'isActive': active,
  'name': 'Buổi mới',
  'subtitle': 'Có hướng dẫn',
  'tag': 'Toàn thân',
  'equipment': 'Không cần',
  'movementIds': ['step_jack', 'step_jack'],
  'workSeconds': 40,
  'restSeconds': 15,
  'rounds': 3,
};
void main() {
  test(
    'managed program order, repetitions and custom timing drive pace duration',
    () {
      final w = mergeManagedWorkouts([
        (id: 'custom', data: program()),
      ], []).last;
      expect(w.movements.map((m) => m.id), ['step_jack', 'step_jack']);
      expect(WorkoutPace.standard.totalDuration(w).inSeconds, 320);
      expect(WorkoutPace.twoRounds.labelFor(w), '6 vòng');
      expect(WorkoutPace.gentle.workFor(w), 20);
    },
  );
  test(
    'hidden defaults do not reappear; hiding a referenced movement removes dependent programs',
    () {
      final first = GuidedWorkouts.all.first;
      expect(
        mergeManagedWorkouts([
          (id: first.id, data: program(active: false)),
        ], []).any((w) => w.id == first.id),
        false,
      );
      final rows = mergeManagedWorkouts([], [
        (
          id: first.movements.first.id,
          data: {'schemaVersion': 1, 'isActive': false},
        ),
      ]);
      expect(
        rows.any(
          (w) => w.movements.any((m) => m.id == first.movements.first.id),
        ),
        false,
      );
    },
  );
  test('malformed timing does not silently become a valid workout', () {
    expect(
      () => mergeManagedWorkouts([
        (id: 'custom', data: {...program(), 'rounds': 0}),
      ], []),
      throwsFormatException,
    );
  });
  test(
    'Quest title and capped target apply without increasing the original target',
    () {
      const original = DailyQuest(
        dateKey: '2026-11-19',
        type: QuestType.water,
        title: 'Cũ',
        description: 'Cũ',
        reason: 'Cũ',
        targetValue: 50,
        unit: 'ml',
      );
      final template = {
        'schemaVersion': 1,
        'isActive': true,
        'title': 'Uống nước',
        'description': 'Ghi một ít nước',
        'reason': 'Mục tiêu của bạn',
        'stepTarget': 100,
      };
      final result = applyQuestTemplates(original, [
        (id: 'water', data: template),
      ]);
      expect(result.title, 'Uống nước');
      expect(result.targetValue, 50);
      expect(
        applyQuestTemplates(original, [
          (id: 'water', data: {...template, 'isActive': false}),
        ]).type,
        QuestType.reflection,
      );
      expect(
        () => applyQuestTemplates(original, [
          (id: 'water', data: {...template, 'stepTarget': 251}),
        ]),
        throwsFormatException,
      );
      expect(original.title, 'Cũ');
    },
  );
  test('workout provider recomputes when a managed stream changes', () async {
    final programs = StreamController<List<ManagedRow>>();
    final container = ProviderContainer(
      overrides: [
        adminControlsEnabledProvider.overrideWithValue(true),
        managedContentProvider(
          'workout_programs',
        ).overrideWith((ref) => programs.stream),
        managedContentProvider(
          'workout_movements',
        ).overrideWith((ref) => Stream.value([])),
      ],
    );
    final sub = container.listen(managedWorkoutsProvider, (_, _) {});
    programs.add([]);
    await container.read(managedContentProvider('workout_programs').future);
    programs.add([(id: 'custom', data: program())]);
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
      if (container
              .read(managedWorkoutsProvider)
              .value
              ?.any((w) => w.id == 'custom') ==
          true) {
        break;
      }
    }
    expect(
      container
          .read(managedWorkoutsProvider)
          .value!
          .any((w) => w.id == 'custom'),
      true,
    );
    sub.close();
    container.dispose();
    await programs.close();
  });
}
