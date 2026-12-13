import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../checkout/application/checkout_provider.dart';
import '../../checkout/presentation/basket_button.dart';
import '../../checkout/presentation/checkout_widgets.dart';
import '../application/kitchen_providers.dart';
import '../domain/catalog.dart';
import '../domain/kitchen_details.dart';
import 'catalog_category_rail.dart';
import 'catalog_widgets.dart';

class BuyerHomePage extends ConsumerStatefulWidget {
  const BuyerHomePage({super.key});

  @override
  ConsumerState<BuyerHomePage> createState() => _BuyerHomePageState();
}

class _BuyerHomePageState extends ConsumerState<BuyerHomePage> {
  final _search = TextEditingController();
  final _feedSeed = Random().nextInt(0x7fffffff);
  FoodCategory? _category;

  bool get _isSearching => _search.text.trim().isNotEmpty;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _discover({bool dishes = false}) {
    context.goNamed(
      'discover',
      queryParameters: {if (dishes) 'view': 'dishes'},
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = catalogForDisplay(ref);
    final address = ref.watch(
      checkoutProvider.select((checkout) => checkout.defaultBasket.address),
    );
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
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(
                            AppDesign.cardRadius,
                          ),
                          onTap: () async {
                            if (!appPreview) {
                              await context.pushNamed(
                                'addresses',
                                queryParameters: {'choose': '1'},
                              );
                              return;
                            }
                            final selected = await editDeliveryAddress(
                              context,
                              address,
                            );
                            if (context.mounted && selected != null) {
                              ref
                                  .read(checkoutProvider.notifier)
                                  .setDeliveryAddress(selected);
                            }
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox.square(
                                dimension: 40,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: AppDesign.softGreen,
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(14),
                                    ),
                                  ),
                                  child: BuyerGlyphIcon(
                                    BuyerGlyph.location,
                                    size: 23,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'التوصيل إلى',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppDesign.mutedInk,
                                      ),
                                    ),
                                    Text(
                                      address?.area ?? 'اختار عنوان التوصيل',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              const BuyerGlyphIcon(
                                BuyerGlyph.down,
                                size: 16,
                                color: AppDesign.brand,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const BuyerShoppingActions(),
                    ],
                  ),
                ),
                Expanded(
                  child: CatalogRefresh(
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.only(bottom: 20),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                          child: CatalogSearchBar(
                            controller: _search,
                            onChanged: () => setState(() {}),
                          ),
                        ),
                        const CatalogStatus(),
                        ...catalog.when(
                          loading: () => <Widget>[
                            const Padding(
                              padding: EdgeInsets.all(24),
                              child: Center(child: CircularProgressIndicator()),
                            ),
                          ],
                          error: (_, _) => <Widget>[
                            Center(
                              child: TextButton.icon(
                                onPressed: () =>
                                    ref.invalidate(kitchenCatalogProvider),
                                icon: const BuyerGlyphIcon(BuyerGlyph.refresh),
                                label: const Text(
                                  'تعذّر تحميل المطابخ. جرّب مرة تانية',
                                ),
                              ),
                            ),
                          ],
                          data: _sections,
                        ),
                      ],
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

  List<Widget> _sections(List<KitchenSummary> kitchens) {
    final filtered = _isSearching || _category != null;
    final showCategories = appPreview || includeSampleKitchens;
    final results = CatalogResults(
      kitchens,
      query: _search.text,
      category: _category,
      featuredOnly: appPreview && !filtered,
    );
    if (!filtered) {
      results.kitchens.shuffle(Random(_feedSeed));
      results.dishes.shuffle(Random(_feedSeed ^ 0x7a61));
    }
    return [
      if (!filtered && (!appPreview || kitchens.isNotEmpty))
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: _HomeHero(
            photo: appPreview
                ? kitchens.first.cover
                : 'assets/kitchen/cover.png',
          ),
        ),
      if (showCategories) ...[
        _SectionHeading(
          'أقسام المأكولات',
          actionLabel: 'كل الأقسام',
          onSeeAll: () => _discover(dishes: true),
        ),
        CatalogCategoryRail(
          selected: _category,
          onSelect: (category) => setState(() => _category = category),
        ),
      ],
      const SizedBox(height: 16),
      _SectionHeading(
        filtered || !appPreview
            ? 'المطابخ'
            : 'أشهر المطابخ المنزلية القريبة منك',
        actionLabel: 'كل المطابخ',
        onSeeAll: _discover,
      ),
      if (results.kitchens.isEmpty)
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            filtered ? 'ما لقينا نتائج مطابقة' : 'ما في مطابخ معروضة حالياً',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppDesign.mutedInk),
          ),
        )
      else
        _HomeRail(
          count: results.kitchens.length,
          wideCards: true,
          itemBuilder: (context, index, width) {
            final kitchen = results.kitchens[index];
            return CatalogKitchenCard(
              kitchen,
              key: ValueKey(kitchen.id),
              coverHeight: (width * .60).clamp(152.0, 248.0).toDouble(),
            );
          },
        ),
      if (results.dishes.isNotEmpty) ...[
        const SizedBox(height: 16),
        _SectionHeading(
          filtered || !appPreview ? 'الأطباق' : 'الأطباق الأشهر',
          actionLabel: 'كل الأكلات',
          onSeeAll: () => _discover(dishes: true),
        ),
        _HomeRail(
          count: results.dishes.length,
          itemBuilder: (context, index, _) {
            final entry = results.dishes[index];
            return CatalogDishCard(
              entry,
              key: ValueKey((entry.kitchen.id, entry.dish.id)),
            );
          },
        ),
      ],
    ];
  }
}

class _HomeHero extends StatelessWidget {
  const _HomeHero({required this.photo});

  final String photo;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppDesign.largeRadius),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 165),
      child: Stack(
        alignment: AlignmentDirectional.bottomStart,
        children: [
          Positioned.fill(child: DesignPhoto(source: photo)),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x10000000), Color(0xDD000000)],
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(17),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'مِن البَيت',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'كل لقمة إلها حكاية.',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'اكتشف أشهى الطبخات البيتية من حولك.',
                  style: TextStyle(color: Colors.white, fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(
    this.title, {
    required this.actionLabel,
    required this.onSeeAll,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 9),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppDesign.ink,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        TextButton(
          onPressed: onSeeAll,
          style: TextButton.styleFrom(
            foregroundColor: AppDesign.brand,
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: [
              Text(
                actionLabel,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const BuyerGlyphIcon(BuyerGlyph.forward, size: 16),
            ],
          ),
        ),
      ],
    ),
  );
}

class _HomeRail extends StatelessWidget {
  const _HomeRail({
    required this.count,
    required this.itemBuilder,
    this.wideCards = false,
  });

  final int count;
  final bool wideCards;
  final Widget Function(BuildContext context, int index, double width)
  itemBuilder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = count == 1
          ? constraints.maxWidth - 32
          : wideCards
          ? constraints.maxWidth - 48
          : (constraints.maxWidth * .76).clamp(235.0, 340.0).toDouble();
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            for (var index = 0; index < count; index++)
              SizedBox(width: width, child: itemBuilder(context, index, width)),
          ],
        ),
      );
    },
  );
}
