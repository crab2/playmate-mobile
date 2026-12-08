class BookingSlot {
  const BookingSlot({required this.startMode, this.scheduledStartTime});

  final String startMode;
  final String? scheduledStartTime;

  bool get isImmediate => startMode == 'IMMEDIATE';
}

const defaultBookingSlots = <String>[
  '立即开始',
  '今天 19:30',
  '今天 21:00',
  '明天 14:00',
  '明天 19:30',
  '明天 21:00',
];

List<String> resolveBookingSlots(List<String> serviceSlots) {
  return serviceSlots.isNotEmpty ? serviceSlots : defaultBookingSlots;
}

List<String> availableBookingSlots({
  bool instantAvailable = true,
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  return [
    if (instantAvailable) '立即开始',
    for (var day = 0; day < 14; day++)
      for (final hour in [9, 12, 14, 16, 19, 21, 23])
        if (DateTime(
          clock.year,
          clock.month,
          clock.day + day,
          hour,
        ).isAfter(clock.add(const Duration(minutes: 30))))
          formatBookingDate(
            DateTime(clock.year, clock.month, clock.day + day, hour),
          ),
  ];
}

String formatBookingDate(DateTime value) =>
    _formatDateTime(value).substring(0, 16);

bool isFutureBooking(BookingSlot slot, {DateTime? now}) =>
    slot.isImmediate ||
    (DateTime.tryParse(
          slot.scheduledStartTime ?? '',
        )?.isAfter(now ?? DateTime.now()) ??
        false);

BookingSlot parseBookingSlot(String label, {DateTime? now}) {
  final text = label.trim();
  if (text == '立即开始' || text == '立即试音') {
    return const BookingSlot(startMode: 'IMMEDIATE');
  }
  final time = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(text);
  if (time == null) {
    throw const FormatException('请选择有效的预约时间');
  }
  final clock = now ?? DateTime.now();
  var date = DateTime(clock.year, clock.month, clock.day);
  final absolute = RegExp(r'^(\d{4})-(\d{2})-(\d{2})[ T]').firstMatch(text);
  if (absolute != null) {
    date = DateTime(
      int.parse(absolute[1]!),
      int.parse(absolute[2]!),
      int.parse(absolute[3]!),
    );
    if (date.year != int.parse(absolute[1]!) ||
        date.month != int.parse(absolute[2]!) ||
        date.day != int.parse(absolute[3]!)) {
      throw const FormatException('请选择有效的预约日期');
    }
  } else if (text.contains('明天')) {
    date = date.add(const Duration(days: 1));
  } else if (text.contains('周六')) {
    date = _nextWeekday(date, DateTime.saturday);
  } else if (text.contains('周日') || text.contains('星期日')) {
    date = _nextWeekday(date, DateTime.sunday);
  } else if (!text.contains('今天') && !text.contains('今晚')) {
    throw const FormatException('请选择包含日期的预约时间');
  }
  if (int.parse(time[1]!) > 23 || int.parse(time[2]!) > 59) {
    throw const FormatException('请选择有效的预约时间');
  }
  final start = DateTime(
    date.year,
    date.month,
    date.day,
    int.parse(time.group(1)!),
    int.parse(time.group(2)!),
  );
  return BookingSlot(
    startMode: 'SCHEDULED',
    scheduledStartTime: _formatDateTime(start),
  );
}

DateTime _nextWeekday(DateTime from, int weekday) {
  final delta = (weekday - from.weekday + 7) % 7;
  return from.add(Duration(days: delta == 0 ? 7 : delta));
}

String _formatDateTime(DateTime value) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${value.year}-${two(value.month)}-${two(value.day)} '
      '${two(value.hour)}:${two(value.minute)}:00';
}

/// Published checkout offers future quarter hours in this and next calendar week.
List<DateTime> publishedBookingTimes(DateTime day, {DateTime? now}) {
  final clock = now ?? DateTime.now();
  final end = DateTime(clock.year, clock.month, clock.day - clock.weekday + 15);
  final date = DateTime(day.year, day.month, day.day);
  if (!date.isBefore(end)) return [];
  return [
    for (var minute = 0; minute < 1440; minute += 15)
      if (date.add(Duration(minutes: minute)).isAfter(clock))
        date.add(Duration(minutes: minute)),
  ];
}

bool validPublishedBooking(BookingSlot slot, {DateTime? now}) {
  if (slot.isImmediate) return true;
  final time = DateTime.tryParse(slot.scheduledStartTime ?? '');
  return time != null && publishedBookingTimes(time, now: now).contains(time);
}
