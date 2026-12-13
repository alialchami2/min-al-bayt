import '../domain/preorder.dart';

PreorderAvailability samplePreorderAvailability(DateTime now) {
  final earliest = now.add(const Duration(hours: 1));
  final today = DateTime(now.year, now.month, now.day);
  final windows = [
    (12, 0, PreorderSlotStatus.full),
    (13, 0, PreorderSlotStatus.available),
    (14, 30, PreorderSlotStatus.available),
    (17, 0, PreorderSlotStatus.available),
    (19, 0, PreorderSlotStatus.closed),
  ];
  final days = [
    for (var offset = 0; offset < 7; offset++)
      DateTime(today.year, today.month, today.day + offset),
  ];
  return PreorderAvailability([
    for (final day in days)
      PreorderDay(day, [
        for (final (hour, minute, status) in windows)
          _slotFor(day, hour, minute, status, earliest),
      ]),
  ], lastWindowEnd: DateTime(today.year, today.month, today.day, 20));
}

PreorderSlot _slotFor(
  DateTime day,
  int hour,
  int minute,
  PreorderSlotStatus status,
  DateTime earliest,
) {
  final start = DateTime(day.year, day.month, day.day, hour, minute);
  return PreorderSlot(
    start,
    start.add(const Duration(hours: 1)),
    start.isBefore(earliest) ? PreorderSlotStatus.closed : status,
  );
}
