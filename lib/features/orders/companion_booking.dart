import '../../core/models.dart';
import 'booking_slot.dart';

const _days = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
const _periodHours = {'凌晨': 2, '上午': 10, '下午': 15, '夜晚': 20};

List<String> companionBookingSlots(
  Companion companion, {
  bool instantAvailable = true,
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  final monday = DateTime(
    clock.year,
    clock.month,
    clock.day - clock.weekday + 1,
  );
  final slots = <String>[
    if (instantAvailable &&
        companion.availability == CompanionAvailability.online)
      '立即开始',
  ];
  final nextQuarter = DateTime(
    clock.year,
    clock.month,
    clock.day,
    clock.hour,
    (clock.minute ~/ 15 + 1) * 15,
  );
  for (var day = 0; day < 14; day++) {
    final published = (day < 7
        ? companion.schedule
        : companion.nextWeekSchedule)[_days[day % 7]];
    if (published == null) continue;
    for (final period in _periodHours.entries) {
      if (!published.contains(period.key)) continue;
      final usual = DateTime(
        monday.year,
        monday.month,
        monday.day + day,
        period.value,
      );
      final end = DateTime(
        usual.year,
        usual.month,
        usual.day,
        (usual.hour ~/ 6 + 1) * 6,
      );
      final start = usual.isAfter(clock) ? usual : nextQuarter;
      if (start.isBefore(end)) slots.add(formatBookingDate(start));
    }
  }
  return slots;
}

bool isCompanionAvailableAt(
  Companion companion,
  BookingSlot slot, {
  DateTime? now,
}) {
  if (slot.isImmediate) {
    return companion.availability == CompanionAvailability.online;
  }
  final date = DateTime.tryParse(slot.scheduledStartTime ?? '');
  final clock = now ?? DateTime.now();
  if (date == null || !date.isAfter(clock)) return false;
  final monday = DateTime.utc(
    clock.year,
    clock.month,
    clock.day - clock.weekday + 1,
  );
  final offset = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(monday).inDays;
  if (offset < 0 || offset >= 14) return false;
  final schedule = offset < 7 ? companion.schedule : companion.nextWeekSchedule;
  final period = date.hour < 6
      ? '凌晨'
      : date.hour < 12
      ? '上午'
      : date.hour < 18
      ? '下午'
      : '夜晚';
  return schedule[_days[date.weekday - 1]]?.contains(period) ?? false;
}
