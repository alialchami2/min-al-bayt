import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../account/application/addresses_provider.dart';
import '../../account/application/session_provider.dart';
import '../../kitchen/application/kitchen_providers.dart';
import '../../kitchen/domain/kitchen_details.dart';
import '../domain/order.dart';
import 'orders_provider.dart';

final checkoutProvider = NotifierProvider<CheckoutController, CheckoutState>(
  CheckoutController.new,
);

final basketProvider = Provider.family<BasketDraft, String>(
  (ref, kitchenId) => ref.watch(
    checkoutProvider.select(
      (checkout) => checkout.baskets[kitchenId] ?? checkout.defaultBasket,
    ),
  ),
);

class CheckoutState {
  const CheckoutState({
    this.baskets = const {},
    this.defaultBasket = const BasketDraft(),
    this.submitting = const {},
  });

  final Map<String, BasketDraft> baskets;
  final BasketDraft defaultBasket;
  final Set<String> submitting;

  int get itemCount =>
      baskets.values.fold(0, (sum, basket) => sum + basket.itemCount);

  CheckoutState copyWith({
    Map<String, BasketDraft>? baskets,
    BasketDraft? defaultBasket,
    Set<String>? submitting,
  }) => CheckoutState(
    baskets: baskets ?? this.baskets,
    defaultBasket: defaultBasket ?? this.defaultBasket,
    submitting: submitting ?? this.submitting,
  );
}

class CheckoutController extends Notifier<CheckoutState> {
  @override
  CheckoutState build() {
    ref.listen(sessionProvider.select((session) => session.value?.id), (
      before,
      after,
    ) {
      if (before != null && before != after) state = const CheckoutState();
    });
    if (!appPreview) {
      ref.listen(addressesProvider, (_, next) {
        final rows = next.asData?.value;
        if (rows == null || ref.read(sessionProvider).value == null) return;
        final current = state.defaultBasket.address?.publicId;
        final selected =
            rows.where((row) => apiId(row) == current).firstOrNull ??
            rows.where((row) => row['is_default'] == true).firstOrNull;
        if (selected != null) {
          setDeliveryAddress(deliveryAddress(selected));
        } else if (current != null) {
          removeSavedAddress(current);
        }
      });
      // The address book can finish loading before the first basket is opened.
      final saved = ref.read(addressesProvider).asData?.value;
      final primary = saved
          ?.where((row) => row['is_default'] == true)
          .firstOrNull;
      if (primary != null && ref.read(sessionProvider).value != null) {
        return CheckoutState(
          defaultBasket: BasketDraft(address: deliveryAddress(primary)),
        );
      }
    }
    return const CheckoutState();
  }

  BasketDraft _basket(String kitchenId) =>
      state.baskets[kitchenId] ?? state.defaultBasket;

  void discardKitchenBasket(String kitchenId) {
    if (!state.baskets.containsKey(kitchenId)) return;
    state = state.copyWith(
      baskets: Map.unmodifiable({...state.baskets}..remove(kitchenId)),
    );
  }

  void _save(String kitchenId, BasketDraft basket) {
    if (state.submitting.contains(kitchenId)) return;
    state = state.copyWith(
      baskets: Map.unmodifiable({...state.baskets, kitchenId: basket}),
    );
  }

  void changeQuantity(
    String kitchenId,
    KitchenDish dish,
    int delta, {
    String? kitchenName,
  }) {
    final basket = _basket(kitchenId);
    final previous = basket.lines[dish.id];
    final quantity = (previous?.quantity ?? 0) + delta;
    if (quantity > 99 ||
        (quantity > 0 && previous == null && basket.lines.length >= 30))
      return;
    final lines = {...basket.lines};
    if (quantity <= 0) {
      if (lines.remove(dish.id) == null) return;
    } else if (dish.price case final price? when price >= 0) {
      lines[dish.id] = BasketLine(
        dish: dish,
        unitPrice: price,
        quantity: quantity,
        note: previous?.note ?? '',
      );
    } else {
      return;
    }
    _save(
      kitchenId,
      basket.copyWith(lines: Map.unmodifiable(lines), kitchenName: kitchenName),
    );
  }

  void setItemNote(String kitchenId, String dishId, String note) {
    final basket = _basket(kitchenId);
    final line = basket.lines[dishId];
    if (line == null) return;
    _save(
      kitchenId,
      basket.copyWith(
        lines: Map.unmodifiable({
          ...basket.lines,
          dishId: line.copyWith(note: note.trim()),
        }),
      ),
    );
  }

  void setDeliveryAddress(DeliveryAddress address) {
    state = state.copyWith(
      defaultBasket: state.defaultBasket.copyWith(address: address),
      baskets: Map.unmodifiable({
        for (final entry in state.baskets.entries)
          entry.key: state.submitting.contains(entry.key)
              ? entry.value
              : entry.value.copyWith(address: address),
      }),
    );
  }

  void updateSavedAddress(DeliveryAddress address) =>
      _replaceSavedAddress(address.publicId!, address);

  void removeSavedAddress(String id) => _replaceSavedAddress(id, null);

  void _replaceSavedAddress(String id, DeliveryAddress? address) {
    BasketDraft replace(BasketDraft basket) => basket.address?.publicId == id
        ? basket.copyWith(address: address, clearAddress: address == null)
        : basket;
    state = state.copyWith(
      defaultBasket: replace(state.defaultBasket),
      baskets: Map.unmodifiable({
        for (final entry in state.baskets.entries)
          entry.key: replace(entry.value),
      }),
    );
  }

  void setDeliveryNote(String kitchenId, String note) =>
      _save(kitchenId, _basket(kitchenId).copyWith(deliveryNote: note.trim()));

  void setPromo(String kitchenId, String? code) => _save(
    kitchenId,
    _basket(kitchenId).copyWith(
      promoApplied: code?.trim().toUpperCase() == BasketDraft.promoCode,
    ),
  );

  void setTiming(String kitchenId, OrderTiming timing) =>
      _save(kitchenId, _basket(kitchenId).copyWith(timing: timing));

  void setSchedule(String kitchenId, DateTime date, {DateTime? until}) => _save(
    kitchenId,
    _basket(kitchenId).copyWith(scheduledFor: date, scheduledUntil: until),
  );

  Future<CheckoutIssue?> placeOrder(KitchenDetails kitchen) async {
    final userId = ref.read(sessionProvider).value?.id;
    if (userId == null) return CheckoutIssue.signIn;
    if (state.submitting.contains(kitchen.id)) return CheckoutIssue.submitting;
    final draft = _basket(kitchen.id);
    final basket = kitchen.isSample
        ? draft.copyWith(address: DeliveryAddress.sample)
        : draft;
    final issue = basket.issueFor(kitchen, DateTime.now());
    if (issue != null) return issue;
    if (kitchen.isLiveMenu &&
        !appPreview &&
        !basket.address!.matchesCity(kitchen)) {
      throw const ApiFailure(
        'اختار عنوان بنفس مدينة المطبخ.',
        code: 'city_mismatch',
      );
    }

    state = state.copyWith(
      submitting: Set.unmodifiable({...state.submitting, kitchen.id}),
    );
    bool sameSession() =>
        ref.mounted &&
        ref.read(sessionProvider).value?.id == userId &&
        state.submitting.contains(kitchen.id) &&
        identical(_basket(kitchen.id), draft);
    try {
      if (kitchen.isLiveMenu && !appPreview) {
        final latest = await ref.refresh(
          kitchenDetailsProvider(kitchen.id).future,
        );
        if (!sameSession()) return CheckoutIssue.signIn;
        final menu = {for (final item in latest.dishes) item.id: item};
        for (final line in basket.lines.values) {
          final item = menu[line.dish.id];
          if (item == null ||
              item.price != line.unitPrice ||
              item.title != line.dish.title) {
            ref.invalidate(kitchenCatalogProvider);
            throw const ApiFailure(
              'تغيّرت قائمة المطبخ. راجع الأصناف والأسعار قبل التأكيد.',
              code: 'menu_changed',
            );
          }
        }
      }
      await ref.read(ordersProvider.notifier).placeOrder(kitchen, basket);
      if (!sameSession()) return CheckoutIssue.signIn;
      if (ref.mounted) {
        state = state.copyWith(
          baskets: Map.unmodifiable({...state.baskets}..remove(kitchen.id)),
        );
      }
      return null;
    } finally {
      if (ref.mounted && ref.read(sessionProvider).value?.id == userId) {
        final activeBasket = state.baskets[kitchen.id];
        final address = state.defaultBasket.address;
        state = state.copyWith(
          baskets:
              activeBasket != null &&
                  address != null &&
                  activeBasket.address != address
              ? Map.unmodifiable({
                  ...state.baskets,
                  kitchen.id: activeBasket.copyWith(address: address),
                })
              : null,
          submitting: Set.unmodifiable(
            {...state.submitting}..remove(kitchen.id),
          ),
        );
      }
    }
  }

  Future<bool> reorder(CustomerOrder order) async {
    final kitchen = await ref
        .read(kitchenDetailsRepositoryProvider)
        .getDetails(order.kitchenId);
    if (!ref.mounted || state.submitting.contains(kitchen.id)) return false;
    final menu = {for (final dish in kitchen.dishes) dish.id: dish};
    final basket = _basket(kitchen.id);
    final lines = {...basket.lines};
    for (final previous in order.basket.lines.values) {
      final dish = menu[previous.dish.id];
      final price = dish?.price;
      if (dish == null || price == null || price < 0) return false;
      final current = lines[dish.id];
      lines[dish.id] = BasketLine(
        dish: dish,
        unitPrice: price,
        quantity: previous.quantity + (current?.quantity ?? 0),
        note: current?.note ?? previous.note,
      );
    }
    _save(
      kitchen.id,
      basket.copyWith(
        lines: Map.unmodifiable(lines),
        kitchenName: kitchen.title,
      ),
    );
    return true;
  }
}
