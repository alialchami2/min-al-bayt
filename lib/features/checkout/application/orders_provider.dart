import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../../core/network/foreground_poll.dart';
import '../../account/application/session_provider.dart';
import '../../kitchen/domain/kitchen_details.dart';
import '../data/api_orders_repository.dart';
import '../data/preview_orders_repository.dart';
import '../domain/order.dart';

final previewOrdersRepositoryProvider = Provider<PreviewOrdersRepository>(
  (_) => PreviewOrdersRepository(),
);

final sampleOrdersRepositoryProvider = Provider<PreviewOrdersRepository>((ref) {
  final scope = ref.watch(accountStorageScopeProvider);
  return PreviewOrdersRepository(
    storageKey: 'min-al-bayt.sample-orders:$scope',
  );
});

final previewRetiredKitchenIdsProvider = FutureProvider<Set<String>>(
  (ref) => ref.watch(previewOrdersRepositoryProvider).retiredKitchenIds(),
  retry: (_, _) => null,
);

final ordersRepositoryProvider = Provider<OrdersRepository>((ref) {
  if (appPreview) return ref.watch(previewOrdersRepositoryProvider);
  final id = ref.watch(sessionProvider.select((session) => session.value?.id));
  return ApiOrdersRepository(
    ref.watch(backendApiProvider),
    accountId: id,
    sessionActive: () =>
        ref.mounted && ref.read(sessionProvider).value?.id == id,
  );
});

final remoteOrderProvider = FutureProvider.autoDispose
    .family<CustomerOrder?, String>((ref, id) async {
      final repository = ref.watch(ordersRepositoryProvider);
      if (repository is! ApiOrdersRepository ||
          (includeSampleKitchens && int.tryParse(id) != null) ||
          ref.watch(sessionProvider).value == null)
        return null;
      return repository.loadOrder(id);
    }, retry: (_, _) => null);

final ordersProvider = AsyncNotifierProvider<OrdersController, OrderHistory>(
  OrdersController.new,
  retry: (count, error) => null,
);

final orderTrackingUpdatesProvider = Provider.autoDispose<void>((ref) {
  final hasActiveOrder = ref.watch(
    ordersProvider.select(
      (result) =>
          result.value?.orders.any((order) => order.status.isActive) ?? false,
    ),
  );
  if (!hasActiveOrder) return;
  pollInForeground(
    ref,
    const Duration(seconds: 4),
    () => ref.read(ordersProvider.notifier).refresh(),
  );
});

class OrdersController extends AsyncNotifier<OrderHistory> {
  bool _refreshing = false;

  @override
  Future<OrderHistory> build() async {
    final repository = ref.watch(ordersRepositoryProvider);
    final signedIn =
        ref.watch(sessionProvider.select((session) => session.value?.id)) !=
        null;
    final samples = includeSampleKitchens
        ? ref.watch(sampleOrdersRepositoryProvider)
        : null;
    return _loadHistory(repository, signedIn, samples);
  }

  Future<OrderHistory> _loadHistory(
    OrdersRepository repository,
    bool signedIn,
    PreviewOrdersRepository? samples,
  ) async {
    if (appPreview) return repository.loadHistory();
    if (samples == null) {
      return signedIn ? repository.loadHistory() : const OrderHistory();
    }
    var live = const OrderHistory();
    var liveUnavailable = false;
    if (signedIn) {
      try {
        live = await repository.loadHistory();
      } on Exception {
        liveUnavailable = true;
      }
    }
    final local = await samples.loadHistory();
    final orders = [...local.orders, ...live.orders]
      ..sort((first, second) => second.createdAt.compareTo(first.createdAt));
    return local.copyWith(
      orders: List.unmodifiable(orders),
      liveUnavailable: liveUnavailable,
    );
  }

  Future<void> refresh() async {
    if (_refreshing || state.isLoading) return;
    _refreshing = true;
    final previous = state;
    try {
      final history = await _loadHistory(
        ref.read(ordersRepositoryProvider),
        ref.read(sessionProvider).value != null,
        includeSampleKitchens ? ref.read(sampleOrdersRepositoryProvider) : null,
      );
      if (ref.mounted && identical(state, previous)) {
        state = AsyncData(
          history.liveUnavailable && previous.value != null
              ? previous.value!.copyWith(liveUnavailable: true)
              : history,
        );
      }
    } on Exception catch (error, stack) {
      if (ref.mounted && identical(state, previous)) {
        final last = previous.value;
        state = last == null
            ? AsyncError(error, stack)
            : AsyncData(last.copyWith(liveUnavailable: true));
      }
    } finally {
      _refreshing = false;
    }
  }

  OrdersRepository _repositoryFor(bool sample) =>
      includeSampleKitchens && sample
      ? ref.read(sampleOrdersRepositoryProvider)
      : ref.read(ordersRepositoryProvider);

  Future<void> placeOrder(KitchenDetails kitchen, BasketDraft basket) async {
    final repo = _repositoryFor(kitchen.isSample);
    if (state.hasError) await refresh();
    final history = await future;
    void verifySession() {
      if (!ref.mounted || !identical(repo, _repositoryFor(kitchen.isSample))) {
        throw const ApiFailure(
          'تغيّر الحساب. راجع طلباتك قبل المحاولة مجدداً.',
        );
      }
    }

    verifySession();
    final CustomerOrder order;
    try {
      order = await repo.placeOrder(kitchen, basket);
    } on ApiFailure catch (error) {
      verifySession();
      if (error.uncertain || error.code == 'previous_order') await refresh();
      rethrow;
    }
    verifySession();
    final current = state.value ?? history;
    state = AsyncData(
      current.copyWith(
        orders: List.unmodifiable([
          order,
          ...current.orders.where((existing) => existing.id != order.id),
        ]),
      ),
    );
  }

  Future<bool> cancelOrder(CustomerOrder target) async {
    final repo = _repositoryFor(target.isPreview);
    final history = await future;
    if (!ref.mounted ||
        !identical(repo, _repositoryFor(target.isPreview)) ||
        !history.orders.any(
          (order) =>
              order.id == target.id &&
              order.createdAt == target.createdAt &&
              order.canCancel,
        ))
      return false;
    final CustomerOrder? order;
    try {
      order = await repo.cancelOrder(target.id);
    } on ApiFailure catch (error) {
      if (ref.mounted &&
          identical(repo, _repositoryFor(target.isPreview)) &&
          (error.status == 409 || error.uncertain)) {
        ref.invalidate(remoteOrderProvider(target.id));
        await refresh();
      }
      rethrow;
    }
    if (!ref.mounted ||
        order == null ||
        !identical(repo, _repositoryFor(target.isPreview)))
      return false;
    if (!target.isPreview) ref.invalidate(remoteOrderProvider(target.id));
    final current = state.value ?? history;
    state = AsyncData(
      current.copyWith(
        orders: List.unmodifiable([
          for (final existing in current.orders)
            if (existing.id == target.id) order else existing,
        ]),
      ),
    );
    return true;
  }

  Future<void> rateOrder(CustomerOrder order, KitchenReview review) async {
    if (order.status != OrderStatus.delivered ||
        review.stars < 1 ||
        review.stars > 5)
      return;
    final repo = _repositoryFor(order.isPreview);
    final history = await future;
    if (!ref.mounted || !identical(repo, _repositoryFor(order.isPreview)))
      return;
    await repo.saveRating(order.number, review);
    if (!ref.mounted || !identical(repo, _repositoryFor(order.isPreview)))
      return;
    final current = state.value ?? history;
    state = AsyncData(
      current.copyWith(
        ratings: Map.unmodifiable({...current.ratings, order.number: review}),
      ),
    );
  }

  Future<void> saveReport(CustomerOrder order, String report) async {
    final text = report.trim();
    if (text.isEmpty) return;
    final repo = _repositoryFor(order.isPreview);
    final history = await future;
    if (!ref.mounted || !identical(repo, _repositoryFor(order.isPreview)))
      return;
    await repo.saveReport(order.number, text);
    if (!ref.mounted || !identical(repo, _repositoryFor(order.isPreview)))
      return;
    final current = state.value ?? history;
    state = AsyncData(
      current.copyWith(
        reports: Map.unmodifiable({...current.reports, order.number: text}),
      ),
    );
  }
}
