import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/dish_glyph.dart';
import '../../checkout/presentation/basket_button.dart';
import '../application/kitchen_providers.dart';
import '../domain/catalog.dart';
import 'catalog_category_rail.dart';
import 'catalog_widgets.dart';

class KitchenCatalogPage extends ConsumerStatefulWidget {
  const KitchenCatalogPage({
    super.key,
    this.initialQuery = '',
    this.initialCategory,
    this.initialReadyOnly = false,
    this.initialView = CatalogView.kitchens,
    this.initialFeaturedOnly = false,
  });

  final String initialQuery;
  final FoodCategory? initialCategory;
  final bool initialReadyOnly;
  final CatalogView initialView;
  final bool initialFeaturedOnly;

  @override
  ConsumerState<KitchenCatalogPage> createState() => _KitchenCatalogPageState();
}

class _KitchenCatalogPageState extends ConsumerState<KitchenCatalogPage> {
  late final _search = TextEditingController(text: widget.initialQuery);
  late FoodCategory? _category = widget.initialCategory;
  late bool _readyOnly = widget.initialReadyOnly;
  late CatalogView _view = widget.initialView;
  late bool _featuredOnly = widget.initialFeaturedOnly;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = catalogForDisplay(ref);
    final showDishes = _view == CatalogView.dishes;
    final showCategories =
        appPreview && showDishes && _search.text.trim().isEmpty;
    final tabMotion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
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
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: const Text(
                                'استكشف',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const BuyerShoppingActions(),
                        ],
                      ),
                      const SizedBox(height: 6),
                      CatalogSearchBar(
                        controller: _search,
                        onChanged: () => setState(() {}),
                        hint: _view == CatalogView.cooks
                            ? 'ابحث عن طباخ أو مطبخ'
                            : 'ابحث عن أكلة أو مطبخ',
                      ),
                      const SizedBox(height: 9),
                      _CatalogViewTabs(
                        current: _view,
                        duration: tabMotion,
                        onChanged: (view) {
                          if (view != _view) setState(() => _view = view);
                        },
                      ),
                      Wrap(
                        spacing: 7,
                        runSpacing: 4,
                        children: [
                          if (!showCategories && _category != null)
                            InputChip(
                              label: Text(_category!.label),
                              onDeleted: () => setState(() => _category = null),
                            ),
                          if (_readyOnly)
                            InputChip(
                              label: const Text('جاهز للطلب الآن'),
                              onDeleted: () =>
                                  setState(() => _readyOnly = false),
                            ),
                          if (showDishes && _featuredOnly)
                            InputChip(
                              label: const Text('الأطباق المميّزة'),
                              onDeleted: () =>
                                  setState(() => _featuredOnly = false),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const CatalogStatus(),
                if (showCategories)
                  CatalogCategoryRail(
                    selected: _category,
                    onSelect: (category) =>
                        setState(() => _category = category),
                  ),
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(_view),
                    tween: Tween(begin: 0, end: 1),
                    duration: tabMotion,
                    curve: Curves.easeOutCubic,
                    builder: (context, progress, child) => Transform.translate(
                      offset: Offset(0, 8 * (1 - progress)),
                      child: Opacity(
                        opacity: .76 + .24 * progress,
                        child: child,
                      ),
                    ),
                    child: catalog.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (_, _) => Center(
                        child: TextButton.icon(
                          onPressed: () =>
                              ref.invalidate(kitchenCatalogProvider),
                          icon: const BuyerGlyphIcon(BuyerGlyph.refresh),
                          label: const Text(
                            'تعذّر تحميل المطابخ. جرّب مرة تانية',
                          ),
                        ),
                      ),
                      data: (kitchens) {
                        final results = CatalogResults(
                          kitchens,
                          query: _search.text,
                          category: _category,
                          readyOnly: _readyOnly,
                          featuredOnly: _featuredOnly,
                        );
                        final count = showDishes
                            ? results.dishes.length
                            : results.kitchens.length;
                        if (count == 0) {
                          return Center(
                            child: Text(
                              switch (_view) {
                                CatalogView.kitchens => 'ما لقينا مطابخ مطابقة',
                                CatalogView.dishes => 'ما لقينا أطباق مطابقة',
                                CatalogView.cooks => 'ما لقينا طباخين مطابقين',
                              },
                              style: const TextStyle(color: AppDesign.mutedInk),
                            ),
                          );
                        }
                        return CatalogRefresh(
                          child: ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                            itemCount: count,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              if (showDishes) {
                                final entry = results.dishes[index];
                                return CatalogDishCard(
                                  entry,
                                  key: ValueKey((
                                    entry.kitchen.id,
                                    entry.dish.id,
                                  )),
                                );
                              }
                              final kitchen = results.kitchens[index];
                              if (_view == CatalogView.cooks) {
                                return CatalogCookCard(
                                  kitchen,
                                  key: ValueKey(kitchen.id),
                                );
                              }
                              return CatalogKitchenCard(
                                kitchen,
                                key: ValueKey(kitchen.id),
                                showCookPortrait: true,
                              );
                            },
                          ),
                        );
                      },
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

class _CatalogViewTabs extends StatelessWidget {
  const _CatalogViewTabs({
    required this.current,
    required this.duration,
    required this.onChanged,
  });

  final CatalogView current;
  final Duration duration;
  final ValueChanged<CatalogView> onChanged;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppDesign.selectedSurface,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              alignment: AlignmentDirectional(current.index - 1.0, 0),
              duration: duration,
              curve: Curves.easeOutCubic,
              child: FractionallySizedBox(
                widthFactor: 1 / CatalogView.values.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppDesign.softGreen,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: Row(
              children: [
                for (final view in CatalogView.values)
                  Expanded(child: _tab(view)),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _tab(CatalogView view) {
    final selected = view == current;
    final color = selected ? AppDesign.brand : AppDesign.mutedInk;
    final (label, icon) = switch (view) {
      CatalogView.kitchens => (
        'المطابخ',
        const BuyerGlyphIcon(BuyerGlyph.dailyCooking, size: 17),
      ),
      CatalogView.dishes => ('الأطباق', const DishGlyph(size: 17)),
      CatalogView.cooks => (
        'الطباخين',
        BuyerGlyphIcon(BuyerGlyph.profile, size: 17, color: color),
      ),
    };
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onChanged(view),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Center(
              child: Wrap(
                spacing: 5,
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  icon,
                  AnimatedDefaultTextStyle(
                    duration: duration,
                    style: AppDesign.arabic(15, weight: 700, color: color),
                    child: Text(label, textAlign: TextAlign.center),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
