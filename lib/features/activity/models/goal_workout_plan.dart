import '../../profile/models/health_goal.dart';
import 'guided_workout.dart';

class GoalWorkoutDay {
  const GoalWorkoutDay({
    required this.weekday,
    required this.shortLabel,
    required this.focusLabel,
    this.workout,
    this.recoveryTip,
  });

  /// 1 = Monday .. 7 = Sunday
  final int weekday;
  final String shortLabel;
  final String focusLabel;
  final GuidedWorkout? workout;
  final String? recoveryTip;

  bool get isRestDay => workout == null;
}

class GoalWorkoutRoadmap {
  const GoalWorkoutRoadmap({
    required this.goal,
    required this.title,
    required this.subtitle,
    required this.sessionsPerWeek,
    required this.recommendedPace,
    required this.days,
    required this.recommendedWorkoutIds,
  });

  final HealthGoal? goal;
  final String title;
  final String subtitle;
  final int sessionsPerWeek;
  final WorkoutPace recommendedPace;
  final List<GoalWorkoutDay> days;
  final Set<String> recommendedWorkoutIds;

  GoalWorkoutDay dayForWeekday(int weekday) => days.firstWhere(
    (d) => d.weekday == weekday,
    orElse: () => days.first,
  );

  bool isRecommended(GuidedWorkout workout) =>
      recommendedWorkoutIds.contains(workout.id);
}

/// Builds a 7-day workout roadmap tailored to one of the 5 [HealthGoal] values
/// using the real available [workouts] catalog.
GoalWorkoutRoadmap buildGoalWorkoutRoadmap({
  required HealthGoal? goal,
  required List<GuidedWorkout> workouts,
}) {
  GuidedWorkout? pickMatching(List<String> keywords, {GuidedWorkout? fallback}) {
    for (final kw in keywords) {
      for (final w in workouts) {
        final hay = '${w.id} ${w.name} ${w.tag} ${w.subtitle}'.toLowerCase();
        if (hay.contains(kw)) return w;
      }
    }
    return fallback ?? (workouts.isEmpty ? null : workouts.first);
  }

  final fullBody = pickMatching(['full_body', 'toàn thân', 'cardio', 'hiit']);
  final core = pickMatching(
    ['core', 'thân giữa', 'bụng'],
    fallback: fullBody,
  );
  final gentle = pickMatching(
    ['gentle', 'nhẹ nhàng', 'không bật nhảy', 'giãn cơ'],
    fallback: fullBody,
  );
  final strength = pickMatching(
    ['strength', 'sức mạnh', 'tăng cơ', 'full_body', 'toàn thân'],
    fallback: fullBody,
  );

  const labels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  GoalWorkoutDay train(int weekday, String focus, GuidedWorkout? w) =>
      GoalWorkoutDay(
        weekday: weekday,
        shortLabel: labels[weekday - 1],
        focusLabel: focus,
        workout: w,
      );

  GoalWorkoutDay rest(int weekday, String tip) => GoalWorkoutDay(
    weekday: weekday,
    shortLabel: labels[weekday - 1],
    focusLabel: 'Phục hồi chủ động',
    recoveryTip: tip,
  );

  switch (goal) {
    case HealthGoal.loseWeight:
      final days = [
        train(1, 'Đốt mỡ toàn thân', fullBody),
        train(2, 'Siết thân giữa', core),
        train(3, 'Vận động nhẹ giữ nhịp', gentle),
        rest(4, 'Đi bộ nhẹ 20–30 phút và giãn cơ để cơ thể hồi phục.'),
        train(5, 'Đốt mỡ toàn thân', fullBody),
        train(6, 'Toàn thân + thân giữa', core),
        rest(7, 'Nghỉ ngơi hoàn toàn, ngủ đủ giấc giúp kiểm soát cảm giác đói.'),
      ];
      return GoalWorkoutRoadmap(
        goal: goal,
        title: 'Lộ trình tuần · Giảm cân',
        subtitle:
            '5 buổi/tuần kết hợp toàn thân & thân giữa giúp tăng tiêu hao năng lượng đều đặn.',
        sessionsPerWeek: 5,
        recommendedPace: WorkoutPace.twoRounds,
        days: days,
        recommendedWorkoutIds: {
          if (fullBody != null) fullBody.id,
          if (core != null) core.id,
        },
      );

    case HealthGoal.gainMuscle:
      final days = [
        train(1, 'Sức mạnh toàn thân', strength),
        train(2, 'Ổn định thân giữa', core),
        rest(3, 'Nghỉ phục hồi cơ bắp · ưu tiên đủ đạm và ngủ sâu.'),
        train(4, 'Sức mạnh toàn thân', strength),
        train(5, 'Thân giữa & kiểm soát', core),
        train(6, 'Tăng tải 2 vòng', strength),
        rest(7, 'Nghỉ ngơi để sợi cơ tái tạo và phát triển tốt hơn.'),
      ];
      return GoalWorkoutRoadmap(
        goal: goal,
        title: 'Lộ trình tuần · Tăng cơ',
        subtitle:
            '5 buổi/tuần ưu tiên nhịp 2 vòng có kiểm soát xen kẽ 2 ngày nghỉ phục hồi cơ.',
        sessionsPerWeek: 5,
        recommendedPace: WorkoutPace.twoRounds,
        days: days,
        recommendedWorkoutIds: {
          if (strength != null) strength.id,
          if (core != null) core.id,
        },
      );

    case HealthGoal.gainWeightOrMuscle:
      final days = [
        train(1, 'Kháng lực vừa sức', strength),
        rest(2, 'Nghỉ giữ năng lượng · tập trung ăn đủ bữa chính và bữa phụ.'),
        train(3, 'Vững thân giữa', core),
        rest(4, 'Phục hồi chủ động · giãn cơ 5–10 phút.'),
        train(5, 'Toàn thân tiêu chuẩn', strength),
        train(6, 'Bắt đầu nhẹ nhàng', gentle),
        rest(7, 'Nghỉ ngơi hoàn toàn để tối ưu thặng dư calo.'),
      ];
      return GoalWorkoutRoadmap(
        goal: goal,
        title: 'Lộ trình tuần · Tăng cân',
        subtitle:
            '4 buổi/tuần tập kháng lực vừa sức, tránh đốt quá nhiều cardio để giữ thặng dư calo.',
        sessionsPerWeek: 4,
        recommendedPace: WorkoutPace.standard,
        days: days,
        recommendedWorkoutIds: {
          if (strength != null) strength.id,
          if (gentle != null) gentle.id,
        },
      );

    case HealthGoal.maintainWeight:
      final days = [
        train(1, 'Toàn thân cân bằng', fullBody),
        rest(2, 'Đi bộ nhẹ hoặc giãn cơ ngắn giữ sự linh hoạt.'),
        train(3, 'Vững thân giữa', core),
        rest(4, 'Nghỉ phục hồi năng lượng giữa tuần.'),
        train(5, 'Toàn thân cân bằng', fullBody),
        train(6, 'Nhẹ nhàng không bật nhảy', gentle),
        rest(7, 'Thư giãn cuối tuần và chuẩn bị cho tuần mới.'),
      ];
      return GoalWorkoutRoadmap(
        goal: goal,
        title: 'Lộ trình tuần · Duy trì',
        subtitle:
            '4 buổi/tuần cân bằng sức mạnh, thân giữa và độ dẻo dai để giữ thể lực ổn định.',
        sessionsPerWeek: 4,
        recommendedPace: WorkoutPace.standard,
        days: days,
        recommendedWorkoutIds: {
          if (fullBody != null) fullBody.id,
          if (core != null) core.id,
        },
      );

    case HealthGoal.healthierHabits:
    case null:
      final days = [
        train(1, 'Khởi đầu nhẹ nhàng', gentle),
        train(2, 'Vững thân giữa', core),
        rest(3, 'Đi bộ thư giãn 15–20 phút ngoài trời.'),
        train(4, 'Khởi đầu nhẹ nhàng', gentle),
        train(5, 'Toàn thân nhịp vừa', fullBody),
        rest(6, 'Giãn cơ buổi sáng giúp giảm căng mỏi vai gáy.'),
        rest(7, 'Nghỉ ngơi trọn vẹn, ưu tiên giấc ngủ sớm.'),
      ];
      return GoalWorkoutRoadmap(
        goal: goal,
        title: goal == HealthGoal.healthierHabits
            ? 'Lộ trình tuần · Sống khỏe'
            : 'Lộ trình tuần gợi ý',
        subtitle:
            '4 buổi/tuần vận động nhẹ nhàng, không bật nhảy, dễ duy trì lâu dài mỗi ngày.',
        sessionsPerWeek: 4,
        recommendedPace: WorkoutPace.gentle,
        days: days,
        recommendedWorkoutIds: {
          if (gentle != null) gentle.id,
          if (core != null) core.id,
        },
      );
  }
}
