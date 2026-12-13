import '../../../core/location/geo_point.dart';
import '../../../core/network/backend_api.dart';
import '../../../core/storage/preview_state_store.dart';
import '../../kitchen/domain/kitchen_details.dart';
import '../../kitchen/domain/preview_kitchen_ids.dart';
import '../domain/order.dart';
import '../domain/preorder.dart';
import 'sample_preorder_schedule.dart';

part 'preview_order_storage.dart';

typedef _PreviewOrdersState = ({
  OrderHistory history,
  Map<String, List<PreorderWindow>> schedules,
  Set<String> retiredKitchenIds,
});

class PreviewOrdersRepository
    implements OrdersRepository, PreorderAvailabilityRepository {
  PreviewOrdersRepository({
    DateTime Function()? clock,
    String storageKey = 'min-al-bayt.preview-orders.v1',
  }) : _clock = clock ?? DateTime.now,
       _store = PreviewStateStore<_PreviewOrdersState>(
         key: storageKey,
         empty: (
           history: const OrderHistory(),
           schedules: const {},
           retiredKitchenIds: const {},
         ),
         decode: _decodeState,
         encode: _encodeState,
       );

  final DateTime Function() _clock;
  final PreviewStateStore<_PreviewOrdersState> _store;

  @override
  Future<OrderHistory> loadHistory() async => (await _store.read()).history;

  Future<bool> isKitchenRetired(String kitchenId) async =>
      (await _store.read()).retiredKitchenIds.contains(kitchenId);

  Future<Set<String>> retiredKitchenIds() async =>
      Set.unmodifiable((await _store.read()).retiredKitchenIds);

  Future<void> retireKitchen(String kitchenId) => _store.update((state) {
    if (state.retiredKitchenIds.contains(kitchenId)) return (state, null);
    final orders = [
      for (final order in state.history.orders)
        if (order.kitchenId == kitchenId && order.status.isActive)
          _transition(order, OrderStatus.canceled)
        else
          order,
    ];
    return (
      (
        history: state.history.copyWith(orders: List.unmodifiable(orders)),
        schedules: {...state.schedules}..remove(kitchenId),
        retiredKitchenIds: {...state.retiredKitchenIds, kitchenId},
      ),
      null,
    );
  });

  @override
  Future<PreorderAvailability> load(String kitchenId) async =>
      _availability(await _store.read(), kitchenId, _clock());

  Future<bool> hasPreorderWindows(String kitchenId) async =>
      (await _store.read()).schedules[kitchenId]?.any(
        (window) => window.enabled && window.start.isAfter(_clock()),
      ) ??
      false;

  Future<List<PreorderWindowUsage>> upcomingWindows(String kitchenId) async {
    final state = await _store.read();
    final now = _clock();
    return List.unmodifiable([
      for (final window
          in state.schedules[kitchenId] ?? const <PreorderWindow>[])
        if (window.start.isAfter(now))
          (
            window: window,
            booked: _booked(state.history, kitchenId, window.start),
          ),
    ]);
  }

  Future<void> saveWindow(
    String kitchenId,
    PreorderWindow window, {
    DateTime? previousStart,
  }) => _store.update((state) {
    _requireActiveKitchen(state, kitchenId);
    if (!window.start.isAfter(_clock())) {
      throw const ApiFailure('اختار موعد بدايته بعد الوقت الحالي.');
    }
    if (!window.end.isAfter(window.start) ||
        _dayOf(window.start) != _dayOf(window.end)) {
      throw const ApiFailure(
        'وقت النهاية لازم يكون بعد وقت البداية بنفس اليوم.',
      );
    }
    if (window.capacity < 1) {
      throw const ApiFailure('حدّد عدد طلبات واحد على الأقل.');
    }

    final windows = [...?state.schedules[kitchenId]];
    if (previousStart != null) {
      final index = windows.indexWhere(
        (item) => item.start.isAtSameMomentAs(previousStart),
      );
      if (index < 0) throw const ApiFailure('تغيّر الموعد. حدّث القائمة.');
      final previous = windows.removeAt(index);
      final booked = _booked(state.history, kitchenId, previous.start);
      if (booked > 0 &&
          (!previous.start.isAtSameMomentAs(window.start) ||
              !previous.end.isAtSameMomentAs(window.end))) {
        throw const ApiFailure(
          'في طلبات مرتبطة بهالموعد. فيك توقف الحجوزات الجديدة.',
        );
      }
      if (booked > window.capacity) {
        throw const ApiFailure('السعة أقل من عدد الطلبات المحجوزة.');
      }
    }
    if (windows.any(window.overlaps)) {
      throw const ApiFailure('هالموعد بيتداخل مع موعد تاني.');
    }
    windows.add(window);
    windows.sort((a, b) => a.start.compareTo(b.start));
    return (_withWindows(state, kitchenId, windows), null);
  });

  Future<void> deleteWindow(String kitchenId, DateTime start) => _store.update((
    state,
  ) {
    _requireActiveKitchen(state, kitchenId);
    if (_booked(state.history, kitchenId, start) > 0) {
      throw const ApiFailure('في طلبات بهالموعد. فيك توقف الحجوزات الجديدة.');
    }
    final windows = [...?state.schedules[kitchenId]]
      ..removeWhere((item) => item.start.isAtSameMomentAs(start));
    return (_withWindows(state, kitchenId, windows), null);
  });

  _PreviewOrdersState _withWindows(
    _PreviewOrdersState state,
    String kitchenId,
    List<PreorderWindow> windows,
  ) => (
    history: state.history,
    schedules: {...state.schedules, kitchenId: List.unmodifiable(windows)},
    retiredKitchenIds: state.retiredKitchenIds,
  );

  void _requireActiveKitchen(_PreviewOrdersState state, String kitchenId) {
    if (state.retiredKitchenIds.contains(kitchenId)) {
      throw const ApiFailure('هالمطبخ ما عاد متاح.', code: 'kitchen_not_found');
    }
  }

  DateTime _dayOf(DateTime time) => DateTime(time.year, time.month, time.day);

  int _booked(OrderHistory history, String kitchenId, DateTime start) => history
      .orders
      .where(
        (order) =>
            order.kitchenId == kitchenId &&
            !order.status.isStopped &&
            order.basket.timing == OrderTiming.scheduled &&
            order.basket.scheduledFor?.isAtSameMomentAs(start) == true,
      )
      .length;

  PreorderAvailability _availability(
    _PreviewOrdersState state,
    String kitchenId,
    DateTime now,
  ) {
    if (kitchenId == referenceKitchenId) return samplePreorderAvailability(now);
    final days = <DateTime, List<PreorderSlot>>{};
    for (final window
        in state.schedules[kitchenId] ?? const <PreorderWindow>[]) {
      if (!window.start.isAfter(now)) continue;
      final status = !window.enabled
          ? PreorderSlotStatus.closed
          : _booked(state.history, kitchenId, window.start) >= window.capacity
          ? PreorderSlotStatus.full
          : PreorderSlotStatus.available;
      days
          .putIfAbsent(_dayOf(window.start), () => [])
          .add(PreorderSlot(window.start, window.end, status));
    }
    return PreorderAvailability([
      for (final entry in days.entries) PreorderDay(entry.key, entry.value),
    ]);
  }

  Future<R> _updateHistory<R>(
    (OrderHistory, R) Function(OrderHistory) change,
  ) => _store.update((state) {
    final (history, result) = change(state.history);
    return (
      identical(history, state.history)
          ? state
          : (
              history: history,
              schedules: state.schedules,
              retiredKitchenIds: state.retiredKitchenIds,
            ),
      result,
    );
  });

  @override
  Future<CustomerOrder> placeOrder(
    KitchenDetails kitchen,
    BasketDraft basket,
  ) => _store.update((state) {
    _requireActiveKitchen(state, kitchen.id);
    final history = state.history;
    final placedAt = _clock();
    final timing = basket.effectiveTiming(kitchen);
    if (timing == OrderTiming.scheduled &&
        !_availability(state, kitchen.id, placedAt).days.any(
          (day) => day.slots.any(
            (slot) =>
                slot.canBookAt(placedAt) &&
                basket.scheduledFor?.isAtSameMomentAs(slot.start) == true &&
                basket.scheduledUntil?.isAtSameMomentAs(slot.end) == true,
          ),
        )) {
      throw const ApiFailure(
        'الموعد ما عاد متاح. اختار موعد تاني.',
        code: 'preorder_slot_unavailable',
      );
    }
    final order = CustomerOrder(
      number: (history.orders.firstOrNull?.number ?? 1048) + 1,
      kitchenId: kitchen.id,
      kitchenName: kitchen.title,
      kitchenAddress: kitchen.address,
      createdAt: placedAt,
      basket: basket.copyWith(timing: timing),
      deliveryFee: basket.deliveryFee(kitchen),
      status: OrderStatus.pending,
      kitchenPortrait: kitchen.portrait,
      kitchenVerified: kitchen.verified,
      milestones: {OrderStatus.pending: placedAt},
      isPreview: true,
    );
    return (
      (
        history: history.copyWith(
          orders: List.unmodifiable([order, ...history.orders]),
        ),
        schedules: state.schedules,
        retiredKitchenIds: state.retiredKitchenIds,
      ),
      order,
    );
  });

  @override
  Future<CustomerOrder?> cancelOrder(String id) => _updateHistory((history) {
    final order = history.orders.where((order) => order.id == id).firstOrNull;
    if (order == null || !order.canCancel) return (history, null);
    final updated = _transition(order, OrderStatus.canceled);
    return (_replace(history, updated), updated);
  });

  Future<void> changeStatus(String id, OrderStatus next, {int? prepMinutes}) =>
      _updateHistory((history) {
        final order = history.orders
            .where((order) => order.id == id)
            .firstOrNull;
        if (order == null) throw const ApiFailure('هالطلب مو موجود.');
        if (order.status == next) return (history, null);
        final allowed = switch (order.status) {
          OrderStatus.pending =>
            next == OrderStatus.confirmed || next == OrderStatus.rejected,
          OrderStatus.confirmed => next == OrderStatus.preparing,
          OrderStatus.preparing => next == OrderStatus.ready,
          OrderStatus.ready => next == OrderStatus.onTheWay,
          OrderStatus.onTheWay => next == OrderStatus.delivered,
          _ => false,
        };
        if (!allowed) throw const ApiFailure('لازم تحدّث حالة الطلب بالترتيب.');
        if (next == OrderStatus.confirmed &&
            (prepMinutes == null || prepMinutes < 1 || prepMinutes > 1440)) {
          throw const ApiFailure('أدخل وقت التحضير من دقيقة إلى 1440 دقيقة.');
        }
        return (
          _replace(history, _transition(order, next, prepMinutes: prepMinutes)),
          null,
        );
      });

  CustomerOrder _transition(
    CustomerOrder order,
    OrderStatus status, {
    int? prepMinutes,
  }) {
    final reachedAt = _clock();
    return order.withStatus(
      status,
      milestones: Map.unmodifiable({...order.milestones, status: reachedAt}),
      confirmedPrepMinutes: prepMinutes,
      estimatedReadyAt: prepMinutes == null
          ? null
          : reachedAt.add(Duration(minutes: prepMinutes)),
    );
  }

  OrderHistory _replace(OrderHistory history, CustomerOrder updated) =>
      history.copyWith(
        orders: List.unmodifiable([
          for (final order in history.orders)
            order.id == updated.id ? updated : order,
        ]),
      );

  @override
  Future<void> saveRating(int number, KitchenReview review) => _updateHistory(
    (history) => (
      history.copyWith(
        ratings: Map.unmodifiable({...history.ratings, number: review}),
      ),
      null,
    ),
  );

  @override
  Future<void> saveReport(int number, String report) => _updateHistory(
    (history) => (
      history.copyWith(
        reports: Map.unmodifiable({...history.reports, number: report}),
      ),
      null,
    ),
  );
}
