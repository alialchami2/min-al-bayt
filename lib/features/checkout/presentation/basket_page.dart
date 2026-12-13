import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../account/application/session_provider.dart';
import '../../account/presentation/session_pages.dart';
import '../../kitchen/application/kitchen_providers.dart';
import '../../kitchen/domain/kitchen_details.dart';
import '../application/checkout_provider.dart';
import '../application/orders_provider.dart';
import '../application/preorder_provider.dart';
import '../domain/order.dart';
import 'basket_dish_card.dart';
import 'checkout_widgets.dart';
import 'preorder_sheet.dart';

class BasketPage extends ConsumerWidget {
  const BasketPage({super.key, required this.kitchenId});

  final String kitchenId;

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.goNamed(
        'kitchenDetails',
        pathParameters: {'kitchenId': kitchenId},
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(kitchenDetailsProvider(kitchenId));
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
                CheckoutHeader(title: 'السلة', onBack: () => _back(context)),
                Expanded(
                  child: SignedInGate(
                    allowPreview: true,
                    builder: (_) => details.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (_, _) => Center(
                        child: TextButton(
                          onPressed: () =>
                              ref.invalidate(kitchenDetailsProvider(kitchenId)),
                          child: const Text(
                            'تعذّر تحميل المطبخ. جرّب مرة تانية',
                          ),
                        ),
                      ),
                      data: (kitchen) => _BasketContents(
                        kitchen: kitchen,
                        onAddMore: () {
                          ref
                              .read(
                                kitchenSelectionProvider(kitchenId).notifier,
                              )
                              .selectCategory(null);
                          context.goNamed(
                            'kitchenDetails',
                            pathParameters: {'kitchenId': kitchenId},
                          );
                        },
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

class _BasketContents extends ConsumerWidget {
  const _BasketContents({required this.kitchen, required this.onAddMore});

  final KitchenDetails kitchen;
  final VoidCallback onAddMore;
  bool get _localCheckout => appPreview || kitchen.isSample;

  Future<void> _address(
    BuildContext context,
    WidgetRef ref,
    BasketDraft basket,
  ) async {
    if (!appPreview) {
      await context.pushNamed('addresses', queryParameters: {'choose': '1'});
      return;
    }
    final address = await editDeliveryAddress(context, basket.address);
    if (context.mounted && address != null) {
      ref.read(checkoutProvider.notifier).setDeliveryAddress(address);
    }
  }

  Future<void> _schedule(
    BuildContext context,
    WidgetRef ref,
    BasketDraft basket,
  ) async {
    final slot = await choosePreorderSlot(
      context,
      kitchenId: kitchen.id,
      total: basket.total(kitchen),
      selectedStart: basket.scheduledFor,
      selectedEnd: basket.scheduledUntil,
    );
    if (context.mounted && slot != null) {
      ref
          .read(checkoutProvider.notifier)
          .setSchedule(kitchen.id, slot.start, until: slot.end);
    }
  }

  Future<void> _promo(
    BuildContext context,
    WidgetRef ref,
    BasketDraft basket,
  ) async {
    final code = await editCheckoutText(
      context,
      title: 'عندك كود خصم؟',
      label: 'كود الخصم',
      hint: BasketDraft.promoCode,
      initial: basket.promoApplied ? BasketDraft.promoCode : '',
      singleLine: true,
      action: 'تطبيق',
      allowRemove: basket.promoApplied,
      validate: (code) => code.toUpperCase() == BasketDraft.promoCode
          ? null
          : 'الكود غير صالح. جرّب BEIT10 في المعاينة.',
    );
    if (context.mounted && code != null) {
      ref.read(checkoutProvider.notifier).setPromo(kitchen.id, code);
    }
  }

  void _notice(BuildContext context, String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _confirm(
    BuildContext context,
    WidgetRef ref,
    BasketDraft basket,
  ) async {
    if (ref.read(sessionProvider).value == null) {
      await context.pushNamed('signIn');
      if (!context.mounted || ref.read(sessionProvider).value == null) return;
    }
    final draft = kitchen.isSample
        ? basket.copyWith(address: DeliveryAddress.sample)
        : basket;
    final issue = draft.issueFor(kitchen, DateTime.now());
    if (issue != null) {
      await _resolveIssue(context, ref, basket, issue);
      return;
    }
    if (!_localCheckout && !draft.address!.matchesCity(kitchen)) {
      _notice(context, 'اختار عنوان بنفس مدينة المطبخ.');
      await _address(context, ref, basket);
      return;
    }

    final approved = await confirmCheckoutAction(
      context,
      title: kitchen.isSample ? 'تأكيد طلب تجريبي' : 'تأكيد الطلب',
      message:
          'متأكد إنك بدك تطلب من ${kitchen.title}؟\n'
          '${_localCheckout ? 'الإجمالي · ${orderMoney(basket.total(kitchen))}' : '${basket.itemCount} وجبة · ${orderMoney(basket.subtotal)}\nالتوصيل إلى ${draft.address!.area}\nأجرة التوصيل بتنضاف بعد تأكيد الطلب وبتظهر بتفاصيله.'}',
      confirmLabel: 'نعم، أكّد الطلب',
      backLabel: 'رجوع للسلة',
    );
    if (!context.mounted || !approved) return;
    if (!identical(basket, ref.read(basketProvider(kitchen.id)))) {
      _notice(context, 'تغيّرت السلة. راجعها قبل تأكيد الطلب.');
      return;
    }

    CheckoutIssue? finalIssue;
    try {
      finalIssue = await ref
          .read(checkoutProvider.notifier)
          .placeOrder(kitchen);
    } on Exception catch (error) {
      if (!context.mounted) return;
      if (error is ApiFailure &&
          (error.code == 'order_uncertain' || error.code == 'previous_order')) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.uncertain
                  ? 'ما قدرنا نتأكد من التسجيل. راجع طلباتك قبل إعادة الإرسال.'
                  : error.message,
            ),
            action: SnackBarAction(
              label: 'طلباتي',
              onPressed: () {
                if (context.mounted) context.goNamed('orders');
              },
            ),
          ),
        );
        return;
      }
      _notice(context, apiMessage(error));
      if (error is ApiFailure && error.code == 'dish_unavailable') {
        ref.invalidate(kitchenDetailsProvider(kitchen.id));
        ref.invalidate(kitchenCatalogProvider);
      }
      if (error is ApiFailure &&
          const {
            'address_required',
            'address_not_found',
            'city_mismatch',
            'delivery_unavailable',
          }.contains(error.code)) {
        await _address(context, ref, basket);
      }
      if (error is ApiFailure && error.code == 'preorder_slot_unavailable') {
        ref.invalidate(preorderAvailabilityProvider(kitchen.id));
        await _schedule(context, ref, basket);
      }
      return;
    }
    if (!context.mounted) return;
    if (finalIssue != null) {
      await _resolveIssue(context, ref, basket, finalIssue);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final placed = ref.read(ordersProvider).value?.orders.firstOrNull;
    if (!_localCheckout && placed != null && placed.kitchenId == kitchen.id) {
      context.goNamed(
        'orderTracking',
        pathParameters: {'orderNumber': placed.id},
      );
    } else {
      context.goNamed('orders');
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          _localCheckout ? 'تم تسجيل الطلب التجريبي' : 'تم تسجيل طلبك',
        ),
      ),
    );
  }

  Future<void> _resolveIssue(
    BuildContext context,
    WidgetRef ref,
    BasketDraft basket,
    CheckoutIssue issue,
  ) async {
    switch (issue) {
      case CheckoutIssue.signIn:
        await context.pushNamed('signIn');
      case CheckoutIssue.address:
        await _address(context, ref, basket);
      case CheckoutIssue.schedule:
        await _schedule(context, ref, basket);
      case CheckoutIssue.unavailable:
        _notice(context, 'المطبخ ما عم يستقبل طلبات بهالوقت');
      case CheckoutIssue.empty:
        _notice(context, 'ضيف طبق عالسلة بالأول');
      case CheckoutIssue.submitting:
        _notice(context, 'جاري تسجيل الطلب.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final basket = ref.watch(basketProvider(kitchen.id));
    final submitting = ref.watch(
      checkoutProvider.select(
        (checkout) => checkout.submitting.contains(kitchen.id),
      ),
    );
    if (basket.lines.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppDesign.pageGutter),
        child: Column(
          children: [
            const SizedBox(height: 20),
            const CircleAvatar(
              radius: 31,
              backgroundColor: AppDesign.softGreen,
              child: BuyerGlyphIcon(BuyerGlyph.basket, color: AppDesign.brand),
            ),
            const SizedBox(height: 16),
            const _Heading('سلّتك فاضية'),
            const SizedBox(height: 6),
            const Text('ضيف الأطباق اللي بتحبها من قائمة المطبخ.'),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: onAddMore,
              child: const Text('شوف الأطباق'),
            ),
          ],
        ),
      );
    }

    final timing = basket.effectiveTiming(kitchen);
    final address = kitchen.isSample ? DeliveryAddress.sample : basket.address;
    final date = basket.scheduledFor;
    final prepMinutes = basket.prepMinutes;
    final menu = {for (final item in kitchen.dishes) item.id: item};
    bool changed(BasketLine line) =>
        !_localCheckout &&
        (menu[line.dish.id]?.price != line.unitPrice ||
            menu[line.dish.id]?.title != line.dish.title);
    final needsReview = basket.lines.values.any(changed);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 24),
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      'الطلب من ${kitchen.title}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (kitchen.verified) ...[
                    const SizedBox(width: 6),
                    const BuyerGlyphIcon(
                      BuyerGlyph.verified,
                      size: 17,
                      color: AppDesign.brand,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 15),
              if (kitchen.isLiveMenu && !kitchen.availableNow)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'المطبخ مغلق حالياً. فيك ترسل الطلب، بس ما فيهن يقبلوه قبل ما يفتح المطبخ.',
                    style: TextStyle(
                      color: AppDesign.preorderInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              if (_localCheckout)
                _TimingBar(
                  selected: timing,
                  availableNow: kitchen.availableNow,
                  canSchedule: kitchen.preorderAvailable,
                  onSelect: (value) {
                    ref
                        .read(checkoutProvider.notifier)
                        .setTiming(kitchen.id, value);
                    if (value == OrderTiming.scheduled &&
                        !(date?.isAfter(DateTime.now()) ?? false)) {
                      _schedule(context, ref, basket);
                    }
                  },
                ),
              if (timing == OrderTiming.now && kitchen.availableNow)
                Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Text(
                    prepMinutes == 0
                        ? 'الطبق جاهز فوراً'
                        : prepMinutes != null
                        ? 'وقت التحضير المبدئي حوالي $prepMinutes دقيقة'
                        : 'المطبخ بيحدد وقت التحضير عند قبول الطلب.',
                    style: const TextStyle(color: AppDesign.mutedInk),
                  ),
                ),
              if (_localCheckout &&
                  timing == OrderTiming.scheduled &&
                  kitchen.preorderAvailable)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    icon: const BuyerGlyphIcon(BuyerGlyph.calendar, size: 19),
                    onPressed: () => _schedule(context, ref, basket),
                    label: Text(
                      date == null
                          ? 'اختار موعد التوصيل'
                          : orderWindow(context, date, basket.scheduledUntil),
                    ),
                  ),
                ),
              const SizedBox(height: 17),
              for (final line in basket.lines.values) ...[
                if (changed(line))
                  Material(
                    color: AppDesign.softAmber,
                    borderRadius: BorderRadius.circular(14),
                    child: ListTile(
                      title: Text(
                        menu[line.dish.id] == null
                            ? '${line.dish.title} ما عاد متاح'
                            : 'تغيّر الطبق إلى ${menu[line.dish.id]!.title} · ${orderMoney(menu[line.dish.id]!.price!)}',
                      ),
                      trailing: TextButton(
                        onPressed: submitting
                            ? null
                            : () {
                                final updated = menu[line.dish.id];
                                ref
                                    .read(checkoutProvider.notifier)
                                    .changeQuantity(
                                      kitchen.id,
                                      updated ?? line.dish,
                                      updated == null ? -line.quantity : 0,
                                    );
                              },
                        child: Text(
                          menu[line.dish.id] == null ? 'إزالة' : 'تحديث',
                        ),
                      ),
                    ),
                  ),
                BasketDishCard(
                  key: ValueKey(line.dish.id),
                  line: line,
                  onChange: submitting || changed(line)
                      ? null
                      : (delta) => ref
                            .read(checkoutProvider.notifier)
                            .changeQuantity(kitchen.id, line.dish, delta),
                  onNote: submitting
                      ? null
                      : () async {
                          final note = await editCheckoutText(
                            context,
                            title: line.dish.title,
                            label: 'ملاحظة للطبق',
                            maxLength: 200,
                            initial: line.note,
                          );
                          if (context.mounted && note != null) {
                            ref
                                .read(checkoutProvider.notifier)
                                .setItemNote(kitchen.id, line.dish.id, note);
                          }
                        },
                ),
                const SizedBox(height: 10),
              ],
              TextButton.icon(
                onPressed: onAddMore,
                icon: const BuyerGlyphIcon(BuyerGlyph.plus, size: 19),
                label: const Text('أضف المزيد من هذا المطبخ'),
              ),
              const SizedBox(height: 20),
              const _Heading('عنوان التوصيل'),
              const SizedBox(height: 7),
              DesignSurface(
                radius: AppDesign.largeRadius,
                shadow: true,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const BuyerGlyphIcon(BuyerGlyph.location),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  address?.label ?? 'عنوانك غير محدد',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (address != null) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    [
                                      address.cityName,
                                      address.area,
                                    ].where((s) => s.isNotEmpty).join(' · '),
                                  ),
                                  if (!_localCheckout &&
                                      !address.matchesCity(kitchen))
                                    const Text(
                                      'العنوان خارج مدينة المطبخ. اختار عنوان تاني.',
                                      style: TextStyle(color: AppDesign.danger),
                                    ),
                                  if (address.building.isNotEmpty)
                                    Text(
                                      address.building,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ),
                          if (!kitchen.isSample)
                            TextButton(
                              onPressed: () => _address(context, ref, basket),
                              child: Text(
                                address == null
                                    ? 'إضافة عنوان'
                                    : 'تغيير العنوان',
                              ),
                            ),
                        ],
                      ),
                      const Divider(color: AppDesign.outline),
                      _OptionRow(
                        icon: BuyerGlyph.down,
                        label: basket.deliveryNote.isEmpty
                            ? 'إضافة ملاحظة للتوصيل (اختياري)'
                            : basket.deliveryNote,
                        onTap: () async {
                          final note = await editCheckoutText(
                            context,
                            title: 'ملاحظة للتوصيل',
                            label: 'التفاصيل للسائق',
                            maxLength: 500,
                            initial: basket.deliveryNote,
                          );
                          if (context.mounted && note != null) {
                            ref
                                .read(checkoutProvider.notifier)
                                .setDeliveryNote(kitchen.id, note);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              if (_localCheckout) const SizedBox(height: 16),
              if (_localCheckout)
                DesignSurface(
                  radius: AppDesign.largeRadius,
                  shadow: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 3,
                    ),
                    child: _OptionRow(
                      icon: BuyerGlyph.tag,
                      label: 'عندك كود خصم؟',
                      value: basket.promoApplied
                          ? '${BasketDraft.promoCode} مطبّق'
                          : null,
                      onTap: () => _promo(context, ref, basket),
                    ),
                  ),
                ),
              const SizedBox(height: 19),
              const _Heading('طريقة الدفع'),
              const SizedBox(height: 7),
              const DesignSurface(
                radius: AppDesign.largeRadius,
                shadow: true,
                child: ListTile(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 5,
                  ),
                  leading: BuyerGlyphIcon(
                    BuyerGlyph.cash,
                    color: AppDesign.brand,
                  ),
                  title: Text(
                    'الدفع نقداً عند الاستلام',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('جهّز المبلغ للسائق'),
                ),
              ),
              const SizedBox(height: 16),
              _Totals(
                basket: basket,
                deliveryFee: basket.deliveryFee(kitchen),
                showTotal: _localCheckout,
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppDesign.outline)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  onPressed: submitting || needsReview
                      ? null
                      : () => _confirm(context, ref, basket),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppDesign.brand,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: Text(
                    submitting
                        ? 'جاري تسجيل الطلب…'
                        : needsReview
                        ? 'راجع التغييرات بالسلة'
                        : kitchen.isSample
                        ? 'تأكيد طلب تجريبي · ${orderMoney(basket.total(kitchen))}'
                        : appPreview
                        ? 'تأكيد الطلب · ${orderMoney(basket.total(kitchen))}'
                        : 'مراجعة وتأكيد الطلب',
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  kitchen.isSample
                      ? 'طلب تجريبي محفوظ بهالمتصفح'
                      : 'المطبخ بيراجع الطلب قبل الموافقة',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppDesign.mutedInk,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Text(
    title,
    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
  );
}

class _TimingBar extends StatelessWidget {
  const _TimingBar({
    required this.selected,
    required this.availableNow,
    required this.canSchedule,
    required this.onSelect,
  });
  final OrderTiming selected;
  final bool availableNow;
  final bool canSchedule;
  final ValueChanged<OrderTiming> onSelect;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppDesign.selectedSurface,
      borderRadius: BorderRadius.circular(15),
    ),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final (mode, title, enabled) in [
            (OrderTiming.now, 'جاهز الآن', availableNow),
            (OrderTiming.scheduled, 'طلب مسبق', canSchedule),
          ])
            Expanded(
              child: Semantics(
                selected: selected == mode && enabled,
                child: TextButton(
                  onPressed: enabled ? () => onSelect(mode) : null,
                  style: TextButton.styleFrom(
                    foregroundColor: selected == mode && enabled
                        ? Colors.white
                        : AppDesign.ink,
                    backgroundColor: selected == mode && enabled
                        ? AppDesign.brand
                        : null,
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.value,
  });
  final BuyerGlyph icon;
  final String label;
  final VoidCallback onTap;
  final String? value;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            BuyerGlyphIcon(icon, size: 21, color: AppDesign.brand),
            const SizedBox(width: 10),
            Expanded(child: Text(label)),
            if (value != null)
              Text(
                value!,
                style: const TextStyle(
                  color: AppDesign.brand,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _Totals extends StatelessWidget {
  const _Totals({
    required this.basket,
    required this.deliveryFee,
    required this.showTotal,
  });
  final BasketDraft basket;
  final int deliveryFee;
  final bool showTotal;

  @override
  Widget build(BuildContext context) => DesignSurface(
    radius: AppDesign.largeRadius,
    shadow: true,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _row('المجموع الفرعي', basket.subtotal),
          if (!showTotal)
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text('أجرة التوصيل والإجمالي بيظهروا بعد تسجيل الطلب.'),
            )
          else ...[
            _row('الخصم', basket.discount, discount: true),
            _row('أجرة التوصيل', deliveryFee),
            const Divider(color: AppDesign.outline),
            _row(
              'الإجمالي المطلوب نقداً',
              basket.subtotal - basket.discount + deliveryFee,
              total: true,
            ),
          ],
        ],
      ),
    ),
  );

  Widget _row(
    String title,
    int value, {
    bool discount = false,
    bool total = false,
  }) {
    const regular = TextStyle(fontSize: 15);
    const strong = TextStyle(fontSize: 16, fontWeight: FontWeight.w800);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(title, style: total ? strong : regular)),
          const SizedBox(width: 8),
          Text(
            '${discount && value > 0 ? '− ' : ''}${orderMoney(value)}',
            style: total
                ? strong
                : regular.copyWith(color: discount ? AppDesign.brand : null),
          ),
        ],
      ),
    );
  }
}
