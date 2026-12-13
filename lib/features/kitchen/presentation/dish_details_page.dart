import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../checkout/application/checkout_provider.dart';
import '../../checkout/presentation/add_dish_button.dart';
import '../../checkout/presentation/checkout_widgets.dart';
import '../application/kitchen_providers.dart';
import '../domain/catalog.dart';
import '../domain/kitchen_details.dart';
import 'kitchen_widgets.dart';

void openDishDetails(
  BuildContext context, {
  required String kitchenId,
  required String dishId,
}) => context.pushNamed(
  'dishDetails',
  pathParameters: {'kitchenId': kitchenId, 'dishId': dishId},
);

class DishDetailsPage extends ConsumerWidget {
  const DishDetailsPage({
    super.key,
    required this.kitchenId,
    required this.dishId,
  });

  final String kitchenId;
  final String dishId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = kitchenDetailsProvider(kitchenId);
    final kitchen = ref.watch(provider);
    void openMenu() => context.goNamed(
      'kitchenDetails',
      pathParameters: {'kitchenId': kitchenId},
    );

    return Scaffold(
      backgroundColor: AppDesign.canvas,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppDesign.maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CheckoutHeader(
                  title: 'تفاصيل الطبق',
                  onBack: () => context.canPop() ? context.pop() : openMenu(),
                ),
                Expanded(
                  child: kitchen.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (error, _) => KitchenLoadError(
                      notFound: error is KitchenNotFound,
                      onRetry: () => ref.invalidate(provider),
                    ),
                    data: (details) {
                      final dish = details.dishes
                          .where((dish) => dish.id == dishId)
                          .firstOrNull;
                      if (dish == null) {
                        return Center(
                          child: Text(
                            'هالطبق غير متاح حالياً',
                            style: AppDesign.arabic(19, weight: 700),
                          ),
                        );
                      }
                      return _DishDetails(
                        kitchen: details,
                        dish: dish,
                        onOpenMenu: openMenu,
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

class _DishDetails extends ConsumerWidget {
  const _DishDetails({
    required this.kitchen,
    required this.dish,
    required this.onOpenMenu,
  });

  final KitchenDetails kitchen;
  final KitchenDish dish;
  final VoidCallback onOpenMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final description = dish.description.trim();
    final photo = dish.photo.trim();
    final category = dish.categoryLabel?.trim();
    final categoryName = category == null || category.isEmpty
        ? FoodCategory.fromId(dish.categoryId)?.label
        : category;
    final dishPrep = dish.prepMinutes;
    final hasDishPrep = dishPrep != null && dishPrep >= 0;
    final prep = hasDishPrep ? dishPrep : kitchen.averagePreparationMinutes;
    final price = dish.price;
    final orderable = price != null && price >= 0 && kitchen.acceptsOrders;
    final busy = ref.watch(
      checkoutProvider.select((state) => state.submitting.contains(kitchen.id)),
    );
    final quantity = ref.watch(
      basketProvider(kitchen.id).select((basket) => basket.quantityOf(dish.id)),
    );

    void changeQuantity(int delta) => ref
        .read(checkoutProvider.notifier)
        .changeQuantity(kitchen.id, dish, delta, kitchenName: kitchen.title);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppDesign.pageGutter),
            children: [
              DesignSurface(
                radius: AppDesign.largeRadius,
                shadow: true,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppDesign.largeRadius),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: photo.isEmpty ? 144 : double.infinity,
                        ),
                        child: AspectRatio(
                          aspectRatio: 1.65,
                          child: DesignPhoto(source: photo),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(17, 15, 17, 17),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                dish.title,
                                style: AppDesign.arabic(28, weight: 800),
                              ),
                            ),
                            TextButton(
                              onPressed: onOpenMenu,
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                alignment: AlignmentDirectional.centerStart,
                              ),
                              child: Text(kitchen.title),
                            ),
                            if (price != null) DishPrice(price, size: 25),
                            if (kitchen.isSample)
                              const Text(
                                'طبق تجريبي',
                                style: TextStyle(color: AppDesign.preorderInk),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 13),
                DesignSurface(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Text(
                          'عن الطبق',
                          style: AppDesign.arabic(19, weight: 800),
                        ),
                        Text(
                          description,
                          style: AppDesign.arabic(
                            17,
                            height: 1.4,
                            color: AppDesign.mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (categoryName != null || prep != null) ...[
                const SizedBox(height: 13),
                DesignSurface(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      spacing: 13,
                      children: [
                        if (categoryName != null)
                          _DishFact(
                            glyph: BuyerGlyph.tag,
                            label: 'التصنيف',
                            value: categoryName,
                          ),
                        if (prep != null)
                          _DishFact(
                            glyph: BuyerGlyph.clock,
                            label: hasDishPrep
                                ? 'وقت التحضير'
                                : 'متوسط تحضير المطبخ',
                            value: prep == 0
                                ? 'جاهز فوراً'
                                : 'حوالي $prep دقيقة',
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (orderable || quantity > 0)
          Container(
            padding: const EdgeInsets.fromLTRB(
              AppDesign.pageGutter,
              12,
              AppDesign.pageGutter,
              12,
            ),
            decoration: const BoxDecoration(
              color: AppDesign.card,
              border: Border(top: BorderSide(color: AppDesign.outline)),
            ),
            child: quantity == 0
                ? Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: AddDishButton(
                      kitchenId: kitchen.id,
                      kitchenName: kitchen.title,
                      dish: dish,
                      enabled: !busy,
                    ),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: () => context.pushNamed(
                            'basket',
                            pathParameters: {'kitchenId': kitchen.id},
                          ),
                          child: const Text('عرض السلة'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: busy ? null : () => changeQuantity(-1),
                        tooltip: 'إنقاص الكمية',
                        icon: const BuyerGlyphIcon(BuyerGlyph.minus, size: 18),
                      ),
                      Text(
                        '$quantity',
                        style: AppDesign.numbers(18, color: AppDesign.brand),
                      ),
                      IconButton(
                        onPressed: busy || !orderable || quantity >= 99
                            ? null
                            : () => changeQuantity(1),
                        tooltip: 'زيادة الكمية',
                        icon: const BuyerGlyphIcon(BuyerGlyph.plus, size: 18),
                      ),
                    ],
                  ),
          ),
      ],
    );
  }
}

class _DishFact extends StatelessWidget {
  const _DishFact({
    required this.glyph,
    required this.label,
    required this.value,
  });

  final BuyerGlyph glyph;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 9,
    children: [
      BuyerGlyphIcon(glyph, color: AppDesign.brand, size: 20),
      Expanded(child: Text(label, style: AppDesign.arabic(16))),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: AppDesign.arabic(16, weight: 700, color: AppDesign.brand),
        ),
      ),
    ],
  );
}
