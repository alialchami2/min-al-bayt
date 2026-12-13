enum PreorderSlotStatus { available, full, closed }

class PreorderSlot {
  const PreorderSlot(this.start, this.end, this.status);

  final DateTime start;
  final DateTime end;
  final PreorderSlotStatus status;

  bool canBookAt(DateTime now) =>
      status == PreorderSlotStatus.available && start.isAfter(now);
}

class PreorderDay {
  const PreorderDay(this.date, this.slots);

  final DateTime date;
  final List<PreorderSlot> slots;

  bool hasAvailability(DateTime now) =>
      slots.any((slot) => slot.canBookAt(now));
}

class PreorderWindow {
  const PreorderWindow({
    required this.start,
    required this.end,
    this.capacity = 1,
    this.enabled = true,
  });

  final DateTime start;
  final DateTime end;
  final int capacity;
  final bool enabled;

  bool overlaps(PreorderWindow other) =>
      start.isBefore(other.end) && other.start.isBefore(end);
}

typedef PreorderWindowUsage = ({PreorderWindow window, int booked});

class PreorderAvailability {
  const PreorderAvailability(this.days, {this.lastWindowEnd});

  final List<PreorderDay> days;
  final DateTime? lastWindowEnd;
}

abstract interface class PreorderAvailabilityRepository {
  Future<PreorderAvailability> load(String kitchenId);
}
