import '../../../core/config/managed_content.dart';
import '../../activity/models/managed_workouts.dart'
    show managedText, managedInt;
import '../models/daily_quest.dart';

DailyQuest applyQuestTemplates(DailyQuest candidate, List<ManagedRow> rows) {
  final map = {for (final row in rows) row.id: row.data};
  for (final row in rows) {
    final d = row.data;
    if (!QuestType.values.any((t) => t.name == row.id) ||
        d['schemaVersion'] != 1 ||
        d['isActive'] is! bool ||
        (row.id == 'reflection' && d['isActive'] != true)) {
      throw const FormatException('Mẫu Quest không hợp lệ.');
    }
    managedText(d, 'title', 120);
    managedText(d, 'description', 500);
    managedText(d, 'reason', 500);
    managedInt(
      d,
      'stepTarget',
      1,
      row.id == 'water'
          ? 250
          : row.id == 'activity'
          ? 10
          : 1,
    );
  }
  var selected = candidate;
  if (map[selected.type.name]?['isActive'] == false) {
    selected = DailyQuest(
      dateKey: candidate.dateKey,
      type: QuestType.reflection,
      title: 'Xem lại nhật ký hôm nay',
      description:
          'Kiểm tra những ghi nhận đã lưu và điều chỉnh nếu cần. Không có điểm số hay hình phạt.',
      reason: 'Gợi ý theo dõi này đang tắt. Bạn có thể xem lại nhật ký đã ghi.',
      targetValue: 1,
      unit: 'lần',
    );
  }
  final d = map[selected.type.name];
  if (d == null) return selected;
  final step = d['stepTarget'] as int;
  return DailyQuest(
    dateKey: selected.dateKey,
    type: selected.type,
    title: d['title'] as String,
    description: d['description'] as String,
    reason: d['reason'] as String,
    targetValue: selected.targetValue < step
        ? selected.targetValue
        : step.toDouble(),
    unit: selected.unit,
    ruleVersion: selected.ruleVersion,
  );
}
