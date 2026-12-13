import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../account/application/session_provider.dart';
import '../application/orders_provider.dart';
import '../domain/order.dart';
import 'checkout_widgets.dart';
import 'order_actions.dart';

const _steps = [
  OrderStatus.pending,
  OrderStatus.confirmed,
  OrderStatus.preparing,
  OrderStatus.ready,
  OrderStatus.onTheWay,
  OrderStatus.delivered,
];

({String title, String detail, BuyerGlyph icon}) _stage(OrderStatus status) =>
    switch (status) {
      OrderStatus.pending => (
        title: 'تم استلام الطلب',
        detail: 'وصلت تفاصيل طلبك إلى المطبخ.',
        icon: BuyerGlyph.orders,
      ),
      OrderStatus.confirmed => (
        title: 'تم تأكيد الطلب',
        detail: 'المطبخ وافق على طلبك.',
        icon: BuyerGlyph.verified,
      ),
      OrderStatus.preparing => (
        title: 'جاري تحضير طلبك',
        detail: 'المطبخ عم يجهّز وجبتك بعناية.',
        icon: BuyerGlyph.dailyCooking,
      ),
      OrderStatus.ready => (
        title: 'طلبك جاهز',
        detail: 'الوجبة جاهزة وبانتظار المندوب.',
        icon: BuyerGlyph.basket,
      ),
      OrderStatus.onTheWay => (
        title: 'طلبك في الطريق',
        detail: 'المندوب استلم الطلب وعم يوصله إلك.',
        icon: BuyerGlyph.bicycle,
      ),
      OrderStatus.delivered => (
        title: 'تم التوصيل',
        detail: 'صحتين وهنا!',
        icon: BuyerGlyph.home,
      ),
      OrderStatus.rejected => (
        title: 'رفض المطبخ الطلب',
        detail: 'المطبخ ما قدر يقبل هالطلب.',
        icon: BuyerGlyph.close,
      ),
      OrderStatus.failed => (
        title: 'تعذّر توصيل الطلب',
        detail: 'حالة الطلب بحسب آخر تحديث من الخادم.',
        icon: BuyerGlyph.close,
      ),
      OrderStatus.canceled => (
        title: 'تم إلغاء الطلب',
        detail: 'توقّف تحضير هالطلب.',
        icon: BuyerGlyph.close,
      ),
    };

class OrderTrackingPage extends ConsumerWidget {
  const OrderTrackingPage(this.orderNumber, {super.key});

  final String orderNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(ordersProvider);
    ref.watch(orderTrackingUpdatesProvider);
    final history = result.value;
    final remote = appPreview
        ? null
        : ref.watch(remoteOrderProvider(orderNumber));
    final order =
        history?.orders.where((entry) => entry.id == orderNumber).firstOrNull ??
        remote?.asData?.value;
    final signedIn =
        appPreview ||
        (includeSampleKitchens && int.tryParse(orderNumber) != null) ||
        ref.watch(sessionProvider).value != null;
    final error = remote?.error ?? result.error;
    final retry =
        error != null && !(error is ApiFailure && error.status == 404);
    void refresh() {
      ref.read(ordersProvider.notifier).refresh();
      if (!appPreview) ref.invalidate(remoteOrderProvider(orderNumber));
    }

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
                CheckoutHeader(
                  title: 'تتبّع طلبك',
                  trailing: !appPreview && signedIn
                      ? IconButton(
                          tooltip: 'تحديث حالة الطلب',
                          icon: const BuyerGlyphIcon(BuyerGlyph.refresh),
                          onPressed: refresh,
                        )
                      : null,
                  onBack: () => context.canPop()
                      ? context.pop()
                      : context.goNamed('orders'),
                ),
                if (signedIn &&
                    (history?.liveUnavailable == true ||
                        (result.hasError && order != null)))
                  TextButton(
                    onPressed: refresh,
                    child: const Text(
                      'تعذّر تحديث الحالة. آخر بيانات محفوظة · إعادة المحاولة',
                    ),
                  ),
                Expanded(
                  child: !signedIn
                      ? Center(
                          child: FilledButton(
                            onPressed: () => context.pushNamed('signIn'),
                            child: const Text('سجّل الدخول للمتابعة'),
                          ),
                        )
                      : order != null
                      ? _TrackingContent(
                          order,
                          report: order.isPreview
                              ? history?.reports[order.number]
                              : null,
                        )
                      : result.isLoading || remote?.isLoading == true
                      ? const Center(child: CircularProgressIndicator())
                      : Center(
                          child: TextButton(
                            onPressed: retry
                                ? () {
                                    ref.invalidate(ordersProvider);
                                    if (!appPreview)
                                      ref.invalidate(
                                        remoteOrderProvider(orderNumber),
                                      );
                                  }
                                : () => context.goNamed('orders'),
                            child: Text(
                              retry
                                  ? apiMessage(error)
                                  : 'ما لقينا هالطلب. ارجع لطلباتي',
                            ),
                          ),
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

class _TrackingContent extends ConsumerWidget {
  const _TrackingContent(this.order, {this.report});

  final CustomerOrder order;
  final String? report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canceled = order.status.isStopped;
    final activeStep = _steps.indexOf(order.status);
    final scheduled = order.basket.timing == OrderTiming.scheduled
        ? order.basket.scheduledFor
        : null;
    final readyEstimate =
        order.status == OrderStatus.confirmed ||
            order.status == OrderStatus.preparing
        ? order.estimatedReadyAt
        : null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              order.isPreview && includeSampleKitchens
                  ? 'طلب تجريبي ${order.label}'
                  : 'طلب رقم ${order.label}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
            ),
            const BuyerGlyphIcon(BuyerGlyph.basket, color: AppDesign.brand),
          ],
        ),
        const SizedBox(height: 12),
        _TrackingStatus(order),
        if (!order.isPreview)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'الإجمالي مع التوصيل · ${orderMoney(order.total)}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppDesign.brand,
              ),
            ),
          ),
        if (!order.isPreview && order.canCancel)
          CancelOrderButton(order: order),
        if ((scheduled ?? readyEstimate ?? order.estimatedArrival)
            case final eta? when order.status.isActive) ...[
          const SizedBox(height: 10),
          DesignSurface(
            border: null,
            color: AppDesign.inset,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              child: Row(
                spacing: 9,
                children: [
                  const BuyerGlyphIcon(
                    BuyerGlyph.clock,
                    color: AppDesign.brand,
                    size: 19,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          scheduled != null
                              ? 'موعد التوصيل المحجوز'
                              : readyEstimate != null
                              ? 'وقت الجاهزية المتوقع'
                              : 'وقت الوصول التقريبي',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppDesign.mutedInk,
                          ),
                        ),
                        Text(
                          scheduled == null
                              ? orderTime(context, eta)
                              : orderWindow(
                                  context,
                                  eta,
                                  order.basket.scheduledUntil,
                                ),
                          style: TextStyle(
                            fontSize: scheduled == null ? 21 : 15,
                            fontWeight: FontWeight.w800,
                            color: AppDesign.brand,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (!canceled) ...[
          const SizedBox(height: 22),
          _OrderTimeline(order: order, activeStep: activeStep),
        ],
        const SizedBox(height: 16),
        _TrackingKitchen(order),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: () => showOrderDetails(context, order),
              icon: const BuyerGlyphIcon(BuyerGlyph.orders, size: 17),
              label: const Text('تفاصيل الطلب'),
            ),
            if (order.isPreview)
              TextButton.icon(
                onPressed: () => reportOrder(context, ref, order, report),
                icon: const BuyerGlyphIcon(BuyerGlyph.feedback, size: 17),
                label: Text(report == null ? 'إبلاغ عن مشكلة' : 'تعديل البلاغ'),
              ),
          ],
        ),
        if (order.isPreview)
          const Padding(
            padding: EdgeInsets.only(top: 5),
            child: Text(
              'طلب تجريبي. مراحل التوصيل محاكاة.',
              style: TextStyle(fontSize: 12, color: AppDesign.mutedInk),
            ),
          ),
      ],
    );
  }
}

class _TrackingStatus extends StatelessWidget {
  const _TrackingStatus(this.order);

  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final status = _stage(order.status);
    final canceled = order.status.isStopped;
    final color = canceled ? AppDesign.danger : AppDesign.brand;
    return Semantics(
      liveRegion: true,
      child: DesignSurface(
        border: null,
        color: canceled ? AppDesign.softRed : AppDesign.softGreen,
        radius: AppDesign.largeRadius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Column(
            spacing: 6,
            children: [
              BuyerGlyphIcon(status.icon, size: 35, color: color),
              Text(
                status.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 23,
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                order.isPreview &&
                        includeSampleKitchens &&
                        order.status == OrderStatus.pending
                    ? 'تم حفظ الطلب التجريبي بهالمتصفح.'
                    : status.detail,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppDesign.mutedInk),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderTimeline extends StatelessWidget {
  const _OrderTimeline({required this.order, required this.activeStep});

  final CustomerOrder order;
  final int activeStep;

  @override
  Widget build(BuildContext context) => DesignSurface(
    radius: AppDesign.largeRadius,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(13, 14, 13, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 8,
            children: [
              const Expanded(
                child: Text(
                  'مسار التحضير والتوصيل',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              DesignSurface(
                color: AppDesign.softGreen,
                border: null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Text(
                    'المرحلة ${activeStep + 1} من ${_steps.length}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppDesign.brand,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var index = 0; index < _steps.length; index++)
            _Milestone(
              status: _steps[index],
              reachedAt: _steps[index] == OrderStatus.pending
                  ? order.createdAt
                  : order.milestones[_steps[index]],
              isReached: index <= activeStep,
              isCurrent: index == activeStep && order.status.isActive,
              connector: index + 1 == _steps.length
                  ? null
                  : index < activeStep
                  ? AppDesign.brandLight
                  : AppDesign.outline,
            ),
        ],
      ),
    ),
  );
}

class _Milestone extends StatelessWidget {
  const _Milestone({
    required this.status,
    required this.reachedAt,
    required this.isReached,
    required this.isCurrent,
    required this.connector,
  });

  final OrderStatus status;
  final DateTime? reachedAt;
  final bool isReached;
  final bool isCurrent;
  final Color? connector;

  @override
  Widget build(BuildContext context) {
    final stage = _stage(status);
    final marker = isCurrent
        ? AppDesign.featured
        : isReached
        ? AppDesign.brand
        : AppDesign.selectedSurface;
    final ink = isCurrent
        ? AppDesign.featured
        : isReached
        ? AppDesign.ink
        : AppDesign.mutedInk;
    return Semantics(
      selected: isCurrent,
      child: Stack(
        children: [
          if (connector case final line?)
            PositionedDirectional(
              top: 38,
              bottom: 0,
              start: 17,
              child: ColoredBox(color: line, child: const SizedBox(width: 2)),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: marker,
                child: BuyerGlyphIcon(
                  isReached && !isCurrent ? BuyerGlyph.verified : stage.icon,
                  size: 20,
                  color: isReached ? Colors.white : AppDesign.mutedInk,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: connector == null ? 7 : 19),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              stage.title,
                              style: TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              stage.detail,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppDesign.mutedInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (reachedAt case final time?)
                        Text(
                          orderTime(context, time),
                          style: TextStyle(fontSize: 11, color: ink),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrackingKitchen extends StatelessWidget {
  const _TrackingKitchen(this.order);

  final CustomerOrder order;

  @override
  Widget build(BuildContext context) => DesignSurface(
    radius: AppDesign.largeRadius,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'المطبخ',
                style: TextStyle(
                  color: AppDesign.mutedInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (order.kitchenVerified)
                const Row(
                  spacing: 4,
                  children: [
                    BuyerGlyphIcon(
                      BuyerGlyph.verified,
                      color: AppDesign.brand,
                      size: 15,
                    ),
                    Text(
                      'موثّق من البيت',
                      style: TextStyle(
                        color: AppDesign.brand,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(13),
              onTap: () => context.pushNamed(
                'kitchenDetails',
                pathParameters: {'kitchenId': order.kitchenId},
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  spacing: 10,
                  children: [
                    CookPortrait(source: order.kitchenPortrait ?? '', size: 54),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.kitchenName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            order.kitchenAddress,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppDesign.mutedInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const BuyerGlyphIcon(BuyerGlyph.forward, size: 18),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
