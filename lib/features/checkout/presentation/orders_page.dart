import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../account/application/session_provider.dart';
import '../../account/presentation/session_pages.dart';
import '../../kitchen/domain/kitchen_details.dart';
import '../../kitchen/presentation/kitchen_tabs_content.dart';
import '../../kitchen/presentation/kitchen_widgets.dart';
import '../application/checkout_provider.dart';
import '../application/orders_provider.dart';
import '../domain/order.dart';
import 'checkout_widgets.dart';
import 'order_actions.dart';
import 'order_updates_button.dart';

Widget _ordersAfterSignIn(AccountUser _) =>
    const Center(child: CircularProgressIndicator());

class OrdersPage extends ConsumerStatefulWidget {
  const OrdersPage({super.key});

  @override
  ConsumerState<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends ConsumerState<OrdersPage> {
  bool _past = false;
  bool _reordering = false;

  void _notice(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _reorder(CustomerOrder order) async {
    if (_reordering) return;
    setState(() => _reordering = true);
    try {
      final added = await ref.read(checkoutProvider.notifier).reorder(order);
      if (!mounted) return;
      if (added) {
        context.pushNamed(
          'basket',
          pathParameters: {'kitchenId': order.kitchenId},
        );
      } else {
        _notice('في أطباق من هالطلب ما عادت متاحة بالقائمة.');
      }
    } on Exception {
      if (mounted) _notice('تعذّرت إعادة الطلب. جرّب مرة تانية.');
    } finally {
      if (mounted) setState(() => _reordering = false);
    }
  }

  Future<void> _rate(CustomerOrder order, KitchenReview? previous) async {
    final reviewContext = KitchenReviewContext(
      order: KitchenReviewOrder(
        dishes: order.basket.lines.values
            .map((line) => line.dish.title)
            .toList(growable: false),
        orderedAt: order.createdAt,
      ),
    );
    final review = await showModalBottomSheet<KitchenReview>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppDesign.card,
      constraints: const BoxConstraints(maxWidth: AppDesign.maxContentWidth),
      builder: (context) => KitchenReviewForm(
        original: previous,
        reviewContext: previous?.context ?? reviewContext,
      ),
    );
    if (mounted && review != null) {
      try {
        await ref.read(ordersProvider.notifier).rateOrder(order, review);
      } on Exception {
        if (mounted) _notice('تعذّر حفظ التقييم.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(sessionProvider).value != null;
    if (!appPreview && !includeSampleKitchens && !signedIn) {
      return const SignedInGate(builder: _ordersAfterSignIn);
    }
    ref.listen(ordersProvider.select((result) => result.value?.orders.length), (
      previous,
      count,
    ) {
      if (_past && previous != null && count != null && count > previous) {
        setState(() => _past = false);
      }
    });
    final result = ref.watch(ordersProvider);
    ref.watch(orderTrackingUpdatesProvider);
    final history = result.value ?? const OrderHistory();
    final current = history.orders
        .where((order) => order.status.isActive)
        .toList(growable: false);
    final past = history.orders
        .where((order) => !order.status.isActive)
        .toList(growable: false);
    final visible = _past ? past : current;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppDesign.maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDesign.pageGutter,
                  ),
                  child: SizedBox(
                    height: 65,
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'طلباتي',
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (!appPreview && signedIn)
                          IconButton(
                            tooltip: 'تحديث طلباتي',
                            onPressed: () =>
                                ref.read(ordersProvider.notifier).refresh(),
                            icon: const BuyerGlyphIcon(BuyerGlyph.refresh),
                          ),
                        const OrderUpdatesButton(),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: DesignSurface(
                    radius: AppDesign.cardRadius,
                    color: AppDesign.selectedSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Row(
                        children: [
                          for (final (isPast, label, count) in [
                            (true, 'الطلبات السابقة', past.length),
                            (false, 'الطلبات الحالية', current.length),
                          ])
                            Expanded(
                              child: Semantics(
                                selected: _past == isPast,
                                child: TextButton(
                                  onPressed: () =>
                                      setState(() => _past = isPast),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppDesign.ink,
                                    backgroundColor: _past == isPast
                                        ? AppDesign.card
                                        : null,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                  ),
                                  child: Text(
                                    '$label · $count',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (includeSampleKitchens && !signedIn)
                  TextButton(
                    onPressed: () => context.pushNamed('signIn'),
                    child: const Text('سجّل الدخول لعرض طلباتك الفعلية'),
                  ),
                if (history.liveUnavailable)
                  TextButton(
                    onPressed: () =>
                        ref.read(ordersProvider.notifier).refresh(),
                    child: const Text(
                      'تعذّر تحميل الطلبات الفعلية. جرّب مرة تانية',
                    ),
                  ),
                Expanded(
                  child: result.hasError && !result.hasValue
                      ? Center(
                          child: TextButton(
                            onPressed: () => ref.invalidate(ordersProvider),
                            child: const Text(
                              'تعذّر تحميل الطلبات. جرّب مرة تانية',
                            ),
                          ),
                        )
                      : result.isLoading && !result.hasValue
                      ? const Center(child: CircularProgressIndicator())
                      : visible.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: DesignSurface(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Center(
                                  heightFactor: 1,
                                  child: Text(
                                    _past
                                        ? 'ما في طلبات سابقة بعد'
                                        : 'ما في طلبات حالية بعد',
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          itemCount: visible.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 14),
                          itemBuilder: (context, index) {
                            final order = visible[index];
                            final rating = order.isPreview
                                ? history.ratings[order.number]
                                : null;
                            final report = order.isPreview
                                ? history.reports[order.number]
                                : null;
                            return _OrderCard(
                              order: order,
                              rating: rating,
                              hasReport: report != null,
                              onDetails: () => showOrderDetails(context, order),
                              onTrack: () => context.pushNamed(
                                'orderTracking',
                                pathParameters: {'orderNumber': order.id},
                              ),
                              onReorder: _reordering
                                  ? null
                                  : () => _reorder(order),
                              onRate: () => _rate(order, rating),
                              onReport: () =>
                                  reportOrder(context, ref, order, report),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.rating,
    required this.hasReport,
    required this.onDetails,
    required this.onTrack,
    required this.onReorder,
    required this.onRate,
    required this.onReport,
  });

  final CustomerOrder order;
  final KitchenReview? rating;
  final bool hasReport;
  final VoidCallback onDetails;
  final VoidCallback onTrack;
  final VoidCallback? onReorder;
  final VoidCallback onRate;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final delivered = order.status == OrderStatus.delivered;
    final (statusLabel, statusBackground, statusColor) = orderStatusBadge(
      order.status,
    );
    final count = order.basket.lines.length;
    final scheduled = order.basket.scheduledFor;
    final quantity = switch (count) {
      1 => 'صنف واحد',
      2 => 'صنفان',
      _ => '$count أصناف',
    };
    return DesignSurface(
      radius: AppDesign.largeRadius,
      shadow: true,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.isPreview && includeSampleKitchens
                            ? 'طلب تجريبي ${order.label}'
                            : 'رقم الطلب ${order.label}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        orderDate(context, order.createdAt),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppDesign.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: DesignSurface(
                    border: null,
                    color: statusBackground,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (order.estimatedReadyAt != null &&
                (order.status == OrderStatus.confirmed ||
                    order.status == OrderStatus.preparing))
              Text(
                'موعد الجاهزية المتوقع · ${orderDate(context, order.estimatedReadyAt!)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppDesign.brand,
                ),
              ),
            if (order.basket.timing == OrderTiming.scheduled &&
                scheduled != null)
              Text(
                'طلب مسبق · ${orderWindow(context, scheduled, order.basket.scheduledUntil)}',
                style: const TextStyle(fontSize: 12, color: AppDesign.brand),
              ),
            const SizedBox(height: 11),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox.square(
                    dimension: 45,
                    child: DesignPhoto(
                      source:
                          order.basket.lines.values.firstOrNull?.dish.photo ??
                          '',
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.kitchenName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        order.kitchenAddress,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppDesign.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      orderMoney(order.total),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      quantity,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppDesign.mutedInk,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 2,
              children: [
                TextButton(
                  onPressed: onDetails,
                  child: const Text('تفاصيل الطلب'),
                ),
                if (delivered)
                  TextButton(
                    onPressed: onTrack,
                    child: const Text('مسار الطلب'),
                  ),
                if (delivered && order.isPreview)
                  TextButton(
                    onPressed: onRate,
                    child: rating == null
                        ? const Text('قيّم الطلب')
                        : Semantics(
                            label: 'تعديل تقييمك، ${rating!.stars} من 5 نجوم',
                            child: KitchenStars(
                              filled: rating!.stars,
                              size: 13,
                            ),
                          ),
                  ),
                if (order.isPreview)
                  TextButton.icon(
                    onPressed: onReport,
                    icon: const BuyerGlyphIcon(BuyerGlyph.feedback, size: 17),
                    label: Text(hasReport ? 'تعديل البلاغ' : 'إبلاغ عن مشكلة'),
                  ),
              ],
            ),
            if (order.status.isActive)
              FilledButton.icon(
                onPressed: onTrack,
                style: FilledButton.styleFrom(
                  backgroundColor: AppDesign.brand,
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                icon: const BuyerGlyphIcon(BuyerGlyph.distance, size: 18),
                label: const Text('تتبّع طلبك'),
              ),
            if (order.canCancel) CancelOrderButton(order: order),
            if (delivered && order.isPreview)
              FilledButton.icon(
                onPressed: onReorder,
                style: FilledButton.styleFrom(
                  backgroundColor: AppDesign.brand,
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                icon: const BuyerGlyphIcon(BuyerGlyph.refresh, size: 19),
                label: const Text('إعادة الطلب'),
              ),
          ],
        ),
      ),
    );
  }
}
