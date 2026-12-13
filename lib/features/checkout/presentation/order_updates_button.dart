import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../account/application/session_provider.dart';
import '../../management/application/kitchen_application_updates.dart';
import '../../management/data/management_api.dart';
import '../application/orders_provider.dart';
import '../domain/order.dart';
import 'checkout_widgets.dart';

class OrderUpdatesButton extends ConsumerWidget {
  const OrderUpdatesButton({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final button = context.findRenderObject()! as RenderBox;
    final overlay = Navigator.of(context, rootNavigator: true).overlay!;
    final overlayBox = overlay.context.findRenderObject()! as RenderBox;
    final anchor =
        button.localToGlobal(Offset.zero, ancestor: overlayBox) & button.size;
    ref.read(ordersProvider.notifier).refresh();
    ref.invalidate(ownKitchenProvider);

    final selected = await showGeneralDialog<Object>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black12,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, _, _) =>
          _NotificationsPanel(anchor: anchor, child: const _Updates()),
      transitionBuilder: (_, animation, _, child) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: animation.drive(
            Tween(
              begin: const Offset(0, -.035),
              end: Offset.zero,
            ).chain(CurveTween(curve: Curves.easeOutCubic)),
          ),
          child: child,
        ),
      ),
    );
    if (!context.mounted) return;
    if (selected is CustomerOrder) {
      context.pushNamed(
        'orderTracking',
        pathParameters: {'orderNumber': selected.id},
      );
    } else if (selected is KitchenApproval) {
      unawaited(
        ref.read(kitchenApprovalReadProvider(selected.id).notifier).markRead(),
      );
      context.pushNamed('kitchenApplication');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(sessionProvider).value == null)
      return const SizedBox.shrink();
    final approval = ref.watch(kitchenApprovalProvider);
    if (!appPreview) ref.watch(orderTrackingUpdatesProvider);
    final unread =
        approval != null &&
        ref.watch(kitchenApprovalReadProvider(approval.id)).value == false;
    return IconButton(
      tooltip: 'الإشعارات',
      onPressed: () => _open(context, ref),
      icon: Badge(
        isLabelVisible: unread,
        child: const BuyerGlyphIcon(BuyerGlyph.bell),
      ),
    );
  }
}

class _NotificationsPanel extends StatelessWidget {
  const _NotificationsPanel({required this.anchor, required this.child});

  final Rect anchor;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 12.0;
      final padding = MediaQuery.paddingOf(context);
      final start = padding.left + gap;
      final end = constraints.maxWidth - padding.right - gap;
      final width = math.min(340.0, math.max(0.0, end - start));
      final preferredLeft = Directionality.of(context) == TextDirection.rtl
          ? anchor.left
          : anchor.right - width;
      final left = preferredLeft
          .clamp(start, math.max(start, end - width))
          .toDouble();
      final bottom =
          constraints.maxHeight -
          math.max(padding.bottom, MediaQuery.viewInsetsOf(context).bottom) -
          gap;
      final top = math.min(
        anchor.bottom + 5,
        math.max(padding.top, bottom - 140),
      );

      return Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            width: width,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.min(420.0, math.max(0.0, bottom - top)),
              ),
              child: Material(
                color: AppDesign.card,
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: AppDesign.outline),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        16,
                        4,
                        6,
                        4,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: const Text(
                                'الإشعارات',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'إغلاق الإشعارات',
                            onPressed: () => Navigator.pop(context),
                            icon: const BuyerGlyphIcon(
                              BuyerGlyph.close,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: AppDesign.outline),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: child,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _Updates extends ConsumerWidget {
  const _Updates();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final approval = ref.watch(kitchenApprovalProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (approval != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(
              backgroundColor: AppDesign.softGreen,
              child: BuyerGlyphIcon(BuyerGlyph.verified),
            ),
            title: const Text('تم اعتماد مطبخك'),
            subtitle: Text(approval.name),
            trailing: const BuyerGlyphIcon(BuyerGlyph.forward, size: 15),
            onTap: () => Navigator.pop(context, approval),
          ),
        _OrderUpdates(showEmpty: approval == null),
      ],
    );
  }
}

class _OrderUpdates extends ConsumerWidget {
  const _OrderUpdates({required this.showEmpty});

  final bool showEmpty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(orderTrackingUpdatesProvider);
    return ref
        .watch(ordersProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => TextButton(
            onPressed: () => ref.read(ordersProvider.notifier).refresh(),
            child: Text(apiMessage(error)),
          ),
          data: (history) {
            final orders = [...history.orders]
              ..sort((a, b) => _updatedAt(b).compareTo(_updatedAt(a)));
            if (orders.isEmpty) {
              return showEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Column(
                        spacing: 8,
                        children: [
                          CircleAvatar(
                            backgroundColor: AppDesign.softGreen,
                            child: BuyerGlyphIcon(
                              BuyerGlyph.bell,
                              size: 21,
                              color: AppDesign.brand,
                            ),
                          ),
                          Text(
                            'ما في إشعارات حالياً.',
                            style: TextStyle(color: AppDesign.mutedInk),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink();
            }
            return Column(
              children: [
                for (final order in orders.take(10))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: AppDesign.softGreen,
                      child: BuyerGlyphIcon(BuyerGlyph.orders),
                    ),
                    title: Text(orderStatusBadge(order.status).$1),
                    subtitle: Text('${order.kitchenName} · طلب ${order.label}'),
                    trailing: const BuyerGlyphIcon(
                      BuyerGlyph.forward,
                      size: 15,
                    ),
                    onTap: () => Navigator.pop(context, order),
                  ),
              ],
            );
          },
        );
  }

  DateTime _updatedAt(CustomerOrder order) =>
      order.milestones[order.status] ?? order.createdAt;
}
