import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/backend_api.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../account/application/session_provider.dart';
import '../../checkout/application/checkout_provider.dart';
import '../../checkout/application/orders_provider.dart';
import '../../checkout/application/preorder_provider.dart';
import '../../checkout/presentation/checkout_widgets.dart';
import '../../kitchen/application/kitchen_providers.dart';
import '../application/preview_cook_session.dart';
import '../data/management_api.dart';
import '../domain/preview_kitchen_owner.dart';

class PreviewKitchenOwnerActions extends ConsumerStatefulWidget {
  const PreviewKitchenOwnerActions(this.kitchen, {super.key});
  final ApiObject kitchen;

  @override
  ConsumerState<PreviewKitchenOwnerActions> createState() =>
      _PreviewKitchenOwnerActionsState();
}

class _PreviewKitchenOwnerActionsState
    extends ConsumerState<PreviewKitchenOwnerActions> {
  bool _busy = false;

  bool get _isApplication => switch (widget.kitchen['status']) {
    'pending' || 'under_review' || 'rejected' => true,
    _ => false,
  };

  bool _isCurrentPhone(String phone) =>
      mounted && ref.read(sessionProvider).value?.phone == phone;

  void _notice(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _manage(String phone, {required bool delete}) async {
    if (_busy) return;
    final id = apiId(widget.kitchen);
    final name = apiText(widget.kitchen['name_ar']);
    final isApplication = _isApplication;
    setState(() => _busy = true);
    final api = ref.read(previewManagementProvider);
    var linked = false;
    var linkingStarted = false;
    var deletionStarted = false;
    var deleted = false;
    try {
      if (!ownsPreviewKitchen(widget.kitchen, phone)) {
        final approved = await confirmCheckoutAction(
          context,
          title: 'ربط المطبخ برقمك',
          message: delete
              ? 'لازم تربط المطبخ القديم «$name» برقم حسابك $phone قبل ما تكمّل الحذف.'
              : 'مطبخ «$name» من المعاينة القديمة. بدك تربطه برقم حسابك الحالي $phone؟',
          confirmLabel: delete ? 'اربط وتابع' : 'اربط المطبخ',
          backLabel: 'رجوع',
        );
        if (!approved || !_isCurrentPhone(phone)) return;
        linkingStarted = true;
        await api.linkLegacyKitchen(
          kitchenId: id,
          phone: phone,
          cookSession: ref.read(previewCookSessionProvider).value,
        );
        linked = true;
      }
      if (!_isCurrentPhone(phone)) return;
      if (!delete) {
        _notice('تم ربط المطبخ برقمك.');
        return;
      }

      final approved = await confirmCheckoutAction(
        context,
        title: isApplication ? 'سحب الطلب' : 'حذف المطبخ',
        message: isApplication
            ? 'بدك تسحب طلب فتح «$name»؟ فيك تقدّم طلب جديد لاحقاً.'
            : 'بدك تحذف «$name» وأطباقه ومواعيده؟ الطلبات الجارية بتتلغى وبتضل بسجل الطلبات.',
        confirmLabel: isApplication ? 'اسحب الطلب' : 'احذف المطبخ',
        backLabel: 'رجوع',
        actionColor: AppDesign.danger,
      );
      if (!_isCurrentPhone(phone)) return;
      if (!approved) {
        if (linked) _notice('تم ربط المطبخ برقمك.');
        return;
      }

      deletionStarted = true;
      await api.deleteOwnedKitchen(kitchenId: id, phone: phone);
      deleted = true;
      if (!mounted) return;
      ref.read(checkoutProvider.notifier).discardKitchenBasket(id);
      _notice(
        isApplication ? 'تم سحب طلب فتح المطبخ.' : 'تم حذف المطبخ من المعاينة.',
      );
    } on Exception catch (error) {
      if (mounted) _notice(apiMessage(error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (linkingStarted || deletionStarted)
          ref.invalidate(ownKitchenProvider);
        if (deletionStarted) {
          ref.invalidate(ordersProvider);
          ref.invalidate(previewRetiredKitchenIdsProvider);
          ref.invalidate(preorderAvailabilityProvider(id));
          ref.invalidate(kitchenDetailsProvider(id));
          ref.invalidate(kitchenCatalogProvider);
          ref.invalidate(managementRowsProvider((ManagementList.orders, null)));
        }
        if (deleted) context.goNamed('account');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = ref.watch(sessionProvider).value?.phone;
    final cookSession = ref.watch(previewCookSessionProvider).value;
    if (phone == null) return const SizedBox.shrink();
    final owns = ownsPreviewKitchen(widget.kitchen, phone);
    if (!owns && !canLinkPreviewKitchen(widget.kitchen, phone, cookSession)) {
      return const SizedBox.shrink();
    }
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppDesign.danger,
            side: const BorderSide(color: AppDesign.danger),
          ),
          onPressed: _busy ? null : () => _manage(phone, delete: true),
          icon: const BuyerGlyphIcon(
            BuyerGlyph.trash,
            size: 18,
            color: AppDesign.danger,
          ),
          label: Text(_isApplication ? 'سحب الطلب' : 'حذف المطبخ'),
        ),
        if (!owns)
          TextButton(
            onPressed: _busy ? null : () => _manage(phone, delete: false),
            child: const Text('ربط المطبخ برقمي'),
          ),
      ],
    );
  }
}
