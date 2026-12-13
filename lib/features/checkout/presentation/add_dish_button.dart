import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../account/application/session_provider.dart';
import '../../kitchen/domain/kitchen_details.dart';
import '../application/checkout_provider.dart';

Future<void> addDishForBuyer(
  BuildContext context,
  WidgetRef ref, {
  required String kitchenId,
  required String kitchenName,
  required KitchenDish dish,
}) async {
  if (ref.read(sessionProvider).value == null) {
    await context.pushNamed('signIn');
    if (!context.mounted || ref.read(sessionProvider).value == null) return;
  }
  final basket = ref.read(basketProvider(kitchenId));
  if (basket.quantityOf(dish.id) >= 99 ||
      (!basket.lines.containsKey(dish.id) && basket.lines.length >= 30)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          basket.quantityOf(dish.id) >= 99
              ? 'الحد الأقصى 99 وجبة من نفس الطبق.'
              : 'الحد الأقصى 30 صنف مختلف بكل طلب.',
        ),
      ),
    );
    return;
  }
  ref
      .read(checkoutProvider.notifier)
      .changeQuantity(kitchenId, dish, 1, kitchenName: kitchenName);
}

class AddDishButton extends ConsumerWidget {
  const AddDishButton({
    super.key,
    required this.kitchenId,
    required this.kitchenName,
    required this.dish,
    required this.enabled,
  });

  final String kitchenId;
  final String kitchenName;
  final KitchenDish dish;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton.filled(
    tooltip: 'أضف للسلة',
    onPressed: enabled
        ? () => addDishForBuyer(
            context,
            ref,
            kitchenId: kitchenId,
            kitchenName: kitchenName,
            dish: dish,
          )
        : null,
    style: IconButton.styleFrom(
      backgroundColor: AppDesign.brand,
      foregroundColor: Colors.white,
      minimumSize: const Size.square(44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    icon: const BuyerGlyphIcon(BuyerGlyph.plus, size: 20),
  );
}
