import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../core/location/geo_point.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../domain/order.dart';
import 'delivery_location_field.dart';

final _money = NumberFormat.decimalPattern('en');

String orderMoney(int value) => '\u2066${_money.format(value)}\u2069 ل.س';

(String, Color, Color) orderStatusBadge(OrderStatus status) => switch (status) {
  OrderStatus.pending => (
    'بانتظار موافقة المطبخ',
    AppDesign.softAmber,
    AppDesign.featured,
  ),
  OrderStatus.confirmed => (
    'تم تأكيد الطلب',
    AppDesign.softGreen,
    AppDesign.brand,
  ),
  OrderStatus.preparing => (
    'جاري التحضير',
    AppDesign.softAmber,
    AppDesign.featured,
  ),
  OrderStatus.ready => ('الطلب جاهز', AppDesign.softGreen, AppDesign.brand),
  OrderStatus.onTheWay => ('في الطريق', AppDesign.softGreen, AppDesign.brand),
  OrderStatus.delivered => ('تم التوصيل', AppDesign.softGreen, AppDesign.brand),
  OrderStatus.rejected => ('رفضه المطبخ', AppDesign.softRed, AppDesign.danger),
  OrderStatus.failed => ('تعذّر التوصيل', AppDesign.softRed, AppDesign.danger),
  OrderStatus.canceled => ('ملغى بطلبك', AppDesign.softRed, AppDesign.danger),
};

String orderDate(BuildContext context, DateTime value) {
  final locale = MaterialLocalizations.of(context);
  return '${locale.formatShortDate(value)} · ${orderTime(context, value)}';
}

String orderTime(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay.fromDateTime(value));

String orderWindow(BuildContext context, DateTime start, DateTime? end) {
  final date = orderDate(context, start);
  return end == null ? date : '$date – ${orderTime(context, end)}';
}

class CheckoutHeader extends StatelessWidget {
  const CheckoutHeader({
    super.key,
    required this.title,
    this.onBack,
    this.trailing,
  });

  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: AppDesign.outline)),
    ),
    child: SizedBox(
      width: double.infinity,
      height: 58,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 62),
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          if (onBack case final back?)
            PositionedDirectional(
              start: 12,
              child: IconButton(
                onPressed: back,
                tooltip: 'رجوع',
                icon: const BuyerGlyphIcon(BuyerGlyph.back),
              ),
            ),
          if (trailing case final action?)
            PositionedDirectional(end: 12, child: action),
        ],
      ),
    ),
  );
}

Future<bool> confirmCheckoutAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String backLabel,
  Color actionColor = AppDesign.brand,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppDesign.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDesign.largeRadius),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(backLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(backgroundColor: actionColor),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result == true;
}

Future<T?> showCheckoutSheet<T>(
  BuildContext context, {
  required String title,
  required Widget child,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: AppDesign.card,
  constraints: const BoxConstraints(maxWidth: AppDesign.maxContentWidth),
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppDesign.pageGutter,
          0,
          AppDesign.pageGutter,
          20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    ),
  ),
);

Future<String?> editCheckoutText(
  BuildContext context, {
  required String title,
  required String label,
  String initial = '',
  String? hint,
  String action = 'حفظ',
  String? Function(String)? validate,
  bool singleLine = false,
  bool allowRemove = false,
  int? maxLength,
}) {
  final form = GlobalKey<FormState>();
  var value = initial;
  return showCheckoutSheet<String>(
    context,
    title: title,
    child: Builder(
      builder: (context) => Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              initialValue: initial,
              maxLines: singleLine ? 1 : 3,
              maxLength: maxLength ?? (singleLine ? 24 : 250),
              decoration: InputDecoration(
                labelText: label,
                hintText: hint,
                border: const OutlineInputBorder(),
              ),
              validator: validate == null
                  ? null
                  : (input) => validate(input?.trim() ?? ''),
              onSaved: (input) => value = input?.trim() ?? '',
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () {
                if (!form.currentState!.validate()) return;
                form.currentState!.save();
                Navigator.of(context).pop(value);
              },
              child: Text(action),
            ),
            if (allowRemove)
              TextButton(
                onPressed: () => Navigator.of(context).pop(''),
                child: const Text('إزالة الكود'),
              ),
          ],
        ),
      ),
    ),
  );
}

Future<DeliveryAddress?> editDeliveryAddress(
  BuildContext context,
  DeliveryAddress? previous,
) {
  final form = GlobalKey<FormState>();
  var label = previous?.label ?? 'المنزل';
  var area = previous?.area ?? '';
  var building = previous?.building ?? '';
  GeoPoint? location;

  return showCheckoutSheet<DeliveryAddress>(
    context,
    title: 'عنوان التوصيل',
    child: Builder(
      builder: (context) => Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DeliveryLocationField(
              initial: previous?.location,
              onSaved: (value) => location = value,
            ),
            const SizedBox(height: 12),
            DeliveryAddressDetails(
              children: [
                TextFormField(
                  initialValue: label,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'اسم العنوان',
                    border: OutlineInputBorder(),
                  ),
                  onSaved: (value) =>
                      label = (value?.trim().isNotEmpty ?? false)
                      ? value!.trim()
                      : 'المنزل',
                ),
                TextFormField(
                  initialValue: area == DeliveryAddress.pinOnlyArea ? '' : area,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'المنطقة والشارع',
                    hintText: 'المزة الغربية، فيلات غربية',
                    border: OutlineInputBorder(),
                  ),
                  onSaved: (value) => area = value?.trim() ?? '',
                ),
                TextFormField(
                  initialValue: building,
                  decoration: const InputDecoration(
                    labelText: 'البناء والطابق',
                    hintText: 'بناء الأمل، طابق 2',
                    border: OutlineInputBorder(),
                  ),
                  onSaved: (value) => building = value?.trim() ?? '',
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                if (!form.currentState!.validate()) return;
                form.currentState!.save();
                Navigator.of(context).pop(
                  DeliveryAddress(
                    label: label,
                    area: area.isEmpty ? DeliveryAddress.pinOnlyArea : area,
                    building: building,
                    location: location,
                  ),
                );
              },
              child: const Text('حفظ العنوان'),
            ),
          ],
        ),
      ),
    ),
  );
}

class DeliveryAddressDetails extends StatelessWidget {
  const DeliveryAddressDetails({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: const Text('تفاصيل العنوان (اختياري)'),
    tilePadding: EdgeInsets.zero,
    maintainState: true,
    shape: const Border(),
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: children,
      ),
    ],
  );
}
