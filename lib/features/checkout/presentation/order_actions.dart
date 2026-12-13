import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/backend_api.dart';
import '../../../design/app_design.dart';
import '../application/orders_provider.dart';
import '../domain/order.dart';
import 'checkout_widgets.dart';

class CancelOrderButton extends ConsumerStatefulWidget {
  const CancelOrderButton({super.key, required this.order});
  final CustomerOrder order;
  @override
  ConsumerState<CancelOrderButton> createState() => _CancelOrderButtonState();
}

class _CancelOrderButtonState extends ConsumerState<CancelOrderButton> {
  bool _busy = false;
  void _notice(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));
  Future<void> _cancel(CustomerOrder order) async {
    if (_busy) return;
    final approved = await confirmCheckoutAction(
      context,
      title: 'إلغاء الطلب',
      message: 'متأكد إنك بدك تلغي الطلب رقم ${order.label}؟',
      confirmLabel: 'نعم، ألغي الطلب',
      backLabel: 'خلي الطلب',
      actionColor: AppDesign.danger,
    );
    if (!mounted || !approved || _busy) return;

    setState(() => _busy = true);
    try {
      final canceled = await ref
          .read(ordersProvider.notifier)
          .cancelOrder(order);
      if (!mounted) return;
      _notice(
        canceled
            ? 'تم إلغاء الطلب. بتلاقيه بالطلبات السابقة.'
            : 'هالطلب ما عاد ممكن إلغاؤه.',
      );
    } on ApiFailure catch (error) {
      if (mounted) _notice(apiMessage(error));
    } on Exception {
      if (mounted) _notice('تعذّر إلغاء الطلب. جرّب مرة تانية.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: _busy ? null : () => _cancel(widget.order),
    style: OutlinedButton.styleFrom(
      foregroundColor: AppDesign.danger,
      side: const BorderSide(color: AppDesign.outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
    ),
    child: const Text('إلغاء الطلب'),
  );
}

Future<void> showOrderDetails(BuildContext context, CustomerOrder order) async {
  final basket = order.basket;
  final address = basket.address;
  final scheduled = basket.scheduledFor;
  await showCheckoutSheet<void>(
    context,
    title: 'تفاصيل الطلب ${order.label}',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final line in basket.lines.values)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${line.quantity} × ${line.dish.title}'),
            subtitle: line.note.isEmpty ? null : Text(line.note),
            trailing: Text(orderMoney(line.total)),
          ),
        const Divider(color: AppDesign.outline),
        if (address != null)
          Text(
            [
              address.label,
              address.area,
              address.building,
            ].where((part) => part.trim().isNotEmpty).join(' · '),
          ),
        if (basket.deliveryNote.isNotEmpty)
          Text('ملاحظة للتوصيل · ${basket.deliveryNote}'),
        if (basket.timing == OrderTiming.scheduled && scheduled != null)
          Text(
            'موعد التوصيل · ${orderWindow(context, scheduled, basket.scheduledUntil)}',
          ),
        Text('أجرة التوصيل · ${orderMoney(order.deliveryFee)}'),
        if (order.discount > 0) Text('الخصم · ${orderMoney(order.discount)}'),
        const SizedBox(height: 8),
        Text(
          order.status.isStopped
              ? 'إجمالي الطلب الملغى · ${orderMoney(order.total)}'
              : 'الإجمالي نقداً · ${orderMoney(order.total)}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}

Future<void> reportOrder(
  BuildContext context,
  WidgetRef ref,
  CustomerOrder order,
  String? previous,
) async {
  void notice(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  final text = await editCheckoutText(
    context,
    title: 'إبلاغ عن مشكلة',
    label: 'شو المشكلة اللي واجهتك؟',
    initial: previous ?? '',
    action: 'حفظ البلاغ',
    validate: (value) => value.isEmpty ? 'اكتب وصف مختصر للمشكلة' : null,
  );
  if (context.mounted && text != null) {
    try {
      await ref.read(ordersProvider.notifier).saveReport(order, text);
      if (context.mounted) notice('تم حفظ البلاغ');
    } on Exception {
      if (context.mounted) notice('تعذّر حفظ البلاغ.');
    }
  }
}
