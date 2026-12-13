import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../../design/dish_card_frame.dart';
import '../../../design/dish_glyph.dart';
import '../../checkout/application/checkout_provider.dart';
import '../../checkout/presentation/add_dish_button.dart';
import '../application/kitchen_providers.dart';
import '../domain/catalog.dart';
import '../domain/kitchen_details.dart';
import 'dish_details_page.dart';
import 'kitchen_widgets.dart';

class CatalogRefresh extends ConsumerWidget {
  const CatalogRefresh({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RefreshIndicator(
    onRefresh: () async {
      try {
        ref.invalidate(kitchenCatalogProvider);
        await ref.read(kitchenCatalogProvider.future);
      } on Exception {
        // The catalog's error state supplies the retry action.
      }
    },
    child: child,
  );
}

class CatalogStatus extends ConsumerWidget {
  const CatalogStatus({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(kitchenCatalogProvider);
    if (catalog.isLoading) return const LinearProgressIndicator(minHeight: 2);
    final failed = catalog.hasError;
    if (!appPreview && !failed && catalog.value?.isEmpty == true) {
      return TextButton.icon(
        onPressed: () => ref.invalidate(kitchenCatalogProvider),
        icon: const BuyerGlyphIcon(BuyerGlyph.refresh, size: 17),
        label: const Text('تحديث قائمة المطابخ'),
      );
    }
    final partial = catalog.value?.any((k) => k.menuUnavailable) ?? false;
    if (!partial && !(failed && includeSampleKitchens)) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      onPressed: () => ref.invalidate(kitchenCatalogProvider),
      icon: const BuyerGlyphIcon(BuyerGlyph.refresh, size: 17),
      label: Text(
        failed
            ? 'المطابخ التجريبية فقط · إعادة تحميل المطابخ الفعلية'
            : 'تعذّر تحميل بعض قوائم الطعام · إعادة المحاولة',
      ),
    );
  }
}

class CatalogSearchBar extends StatelessWidget {
  const CatalogSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    this.hint = 'ابحث عن أكلة أو مطبخ',
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final String hint;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    textInputAction: TextInputAction.search,
    onChanged: (_) => onChanged(),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppDesign.mutedInk),
      prefixIcon: const BuyerGlyphIcon(
        BuyerGlyph.search,
        size: 22,
        color: AppDesign.brand,
      ),
      suffixIcon: controller.text.isEmpty
          ? null
          : IconButton(
              onPressed: () {
                controller.clear();
                onChanged();
              },
              tooltip: 'امسح البحث',
              icon: const BuyerGlyphIcon(BuyerGlyph.close, size: 21),
            ),
      filled: true,
      fillColor: AppDesign.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppDesign.cardRadius),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppDesign.cardRadius),
        borderSide: const BorderSide(color: AppDesign.outline),
      ),
    ),
  );
}

class CatalogKitchenCard extends StatelessWidget {
  const CatalogKitchenCard(
    this.kitchen, {
    super.key,
    this.showCookPortrait = false,
    this.coverHeight = 154,
  });

  final KitchenSummary kitchen;
  final bool showCookPortrait;
  final double coverHeight;

  @override
  Widget build(BuildContext context) {
    final status = kitchen.isSample
        ? 'مطبخ تجريبي'
        : kitchen.availableNow
        ? 'جاهز للطلب'
        : kitchen.preorderAvailable
        ? 'متاح للطلب المسبق'
        : kitchen.isLiveMenu
        ? 'المطبخ مغلق حالياً'
        : 'الطلبات متوقفة حالياً';
    final statusColor = kitchen.availableNow
        ? AppDesign.brand
        : kitchen.preorderAvailable || kitchen.isSample
        ? AppDesign.preorderInk
        : AppDesign.mutedInk;
    final promotion = kitchen.promotionLabel;
    final cover = !showCookPortrait && kitchen.cover.trim().isEmpty
        ? kitchen.portrait
        : kitchen.cover;
    return Material(
      color: AppDesign.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDesign.largeRadius),
        side: const BorderSide(color: AppDesign.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openCatalogKitchen(context, kitchen.id),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!showCookPortrait || cover.trim().isNotEmpty)
              SizedBox(
                height: coverHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DesignPhoto(source: cover),
                    if (promotion != null && promotion.isNotEmpty)
                      PositionedDirectional(
                        top: 9,
                        start: 9,
                        child: _CatalogTag(promotion),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
              child: Row(
                spacing: 10,
                children: [
                  if (showCookPortrait)
                    CookPortrait(source: kitchen.portrait, size: 60),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 3,
                      children: [
                        Text(
                          kitchen.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppDesign.arabic(21, weight: 700),
                        ),
                        if (kitchen.address.isNotEmpty)
                          Text(
                            kitchen.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppDesign.arabic(
                              13,
                              color: AppDesign.mutedInk,
                            ),
                          ),
                        Row(
                          spacing: 5,
                          children: [
                            CircleAvatar(
                              radius: 3,
                              backgroundColor: statusColor,
                            ),
                            Flexible(
                              child: Text(
                                status,
                                style: AppDesign.arabic(
                                  14,
                                  weight: 700,
                                  color: statusColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const BuyerGlyphIcon(BuyerGlyph.forward),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CatalogCookCard extends StatelessWidget {
  const CatalogCookCard(this.kitchen, {super.key});

  final KitchenSummary kitchen;

  @override
  Widget build(BuildContext context) {
    final name = kitchen.chefName.trim();
    return Material(
      color: AppDesign.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDesign.cardRadius),
        side: const BorderSide(color: AppDesign.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openCatalogKitchen(context, kitchen.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            spacing: 12,
            children: [
              CookPortrait(source: kitchen.portrait),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      name.isEmpty ? kitchen.title : name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesign.arabic(21, weight: 700),
                    ),
                    if (name.isNotEmpty && name != kitchen.title)
                      Text(
                        kitchen.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppDesign.arabic(
                          15,
                          weight: 600,
                          color: AppDesign.brand,
                        ),
                      ),
                    if (kitchen.address.isNotEmpty)
                      Text(
                        kitchen.address,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppDesign.arabic(13, color: AppDesign.mutedInk),
                      ),
                    if (kitchen.isSample)
                      Text(
                        'مطبخ تجريبي',
                        style: AppDesign.arabic(
                          13,
                          color: AppDesign.preorderInk,
                        ),
                      ),
                  ],
                ),
              ),
              const BuyerGlyphIcon(BuyerGlyph.forward, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class CatalogDishCard extends ConsumerWidget {
  const CatalogDishCard(this.entry, {super.key});

  final CatalogDish entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:kitchen, :dish) = entry;
    final busy = ref.watch(
      checkoutProvider.select(
        (checkout) => checkout.submitting.contains(kitchen.id),
      ),
    );
    final price = dish.price;
    final description = dish.description.trim();
    final badge = kitchen.isSample
        ? 'طبق تجريبي'
        : dish.featured
        ? 'طبق مميّز'
        : null;
    return DishCardFrame(
      photo: dish.photo,
      onOpen: () =>
          openDishDetails(context, kitchenId: kitchen.id, dishId: dish.id),
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          Text(
            dish.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppDesign.arabic(19, weight: 800),
          ),
          Tooltip(
            message: 'عرض كل أكلات ${kitchen.title}',
            child: TextButton(
              onPressed: () {
                ref
                    .read(kitchenSelectionProvider(kitchen.id).notifier)
                    .selectCategory(null);
                openCatalogKitchen(context, kitchen.id);
              },
              style: TextButton.styleFrom(
                alignment: AlignmentDirectional.centerStart,
                padding: const EdgeInsets.symmetric(vertical: 5),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: AppDesign.brand,
              ),
              child: Text(
                kitchen.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppDesign.arabic(
                  14,
                  weight: 700,
                  color: AppDesign.brand,
                ),
              ),
            ),
          ),
          if (description.isNotEmpty)
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppDesign.arabic(14, color: AppDesign.mutedInk),
            ),
        ],
      ),
      footer: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          if (price != null || badge != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                if (price != null) DishPrice(price, size: 21),
                if (badge != null) _DishBadge(label: badge),
              ],
            ),
          AddDishButton(
            kitchenId: kitchen.id,
            kitchenName: kitchen.title,
            dish: dish,
            enabled:
                price != null && price >= 0 && kitchen.acceptsOrders && !busy,
          ),
        ],
      ),
    );
  }
}

class _DishBadge extends StatelessWidget {
  const _DishBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => DesignSurface(
    color: AppDesign.softAmber,
    radius: 8,
    border: null,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          const DishGlyph(size: 16),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppDesign.arabic(
                13,
                weight: 750,
                color: AppDesign.featured,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _CatalogTag extends StatelessWidget {
  const _CatalogTag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppDesign.preorder,
      borderRadius: BorderRadius.circular(9),
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 200),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppDesign.preorderInk,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ),
  );
}

void openCatalogKitchen(BuildContext context, String id) =>
    context.pushNamed('kitchenDetails', pathParameters: {'kitchenId': id});
