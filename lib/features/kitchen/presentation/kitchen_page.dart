import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../design/app_design.dart';
import '../../account/application/session_provider.dart';
import '../../account/presentation/session_pages.dart';
import '../../checkout/application/checkout_provider.dart';
import '../../checkout/presentation/add_dish_button.dart';
import '../../checkout/domain/order.dart';
import '../application/favorite_kitchens_provider.dart';
import '../application/kitchen_providers.dart';
import '../domain/catalog.dart';
import '../domain/kitchen_details.dart';
import 'dish_details_page.dart';
import 'kitchen_widgets.dart';

class KitchenPage extends ConsumerStatefulWidget {
  const KitchenPage({super.key, required this.kitchenId});

  final String kitchenId;

  @override
  ConsumerState<KitchenPage> createState() => _KitchenPageState();
}

class _KitchenPageState extends ConsumerState<KitchenPage> {
  final _scroll = ScrollController();
  final _overviewKey = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _share(KitchenDetails kitchen) async {
    final box = context.findRenderObject() as RenderBox?;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: kitchen.isLiveMenu
              ? (Uri.base.scheme.startsWith('http')
                    ? Uri.base
                          .replace(fragment: '/kitchens/${kitchen.id}')
                          .toString()
                    : kitchen.id)
              : '${kitchen.title}\n${kitchen.address}',
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } on Exception {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذّرت مشاركة المطبخ')));
    }
  }

  void _openInfo() => context.pushNamed(
    'kitchenInfo',
    pathParameters: {'kitchenId': widget.kitchenId},
  );

  void _selectCategory(String? id) {
    final provider = kitchenSelectionProvider(widget.kitchenId);
    if (ref.read(provider).categoryId == id) return;
    ref.read(provider.notifier).selectCategory(id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_scroll.hasClients ||
          ref.read(provider).categoryId != id) {
        return;
      }
      final overviewHeight = _overviewKey.currentContext?.size?.height;
      if (overviewHeight == null) return;
      final target = overviewHeight.clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      if ((_scroll.offset - target).abs() < 1) return;
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final details = ref.watch(kitchenDetailsProvider(widget.kitchenId));
    final selection = ref.watch(kitchenSelectionProvider(widget.kitchenId));
    final kitchen = details.value;
    final signedIn = ref.watch(sessionProvider).value != null;
    final basket = ref.watch(basketProvider(kitchen?.id ?? widget.kitchenId));
    final favorites = favoriteKitchensProvider(
      ref.watch(accountStorageScopeProvider),
    );
    final favorite = ref.watch(
      favorites.select((stored) => stored.value?.containsKey(kitchen?.id)),
    );
    return Scaffold(
      backgroundColor: AppDesign.canvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppDesign.maxContentWidth,
            ),
            child: Column(
              children: [
                KitchenHeader(
                  title: kitchen?.title ?? '',
                  favorite: favorite ?? false,
                  signedIn: signedIn,
                  basketCount: basket.itemCount,
                  onBasket: () => context.pushNamed(
                    'basket',
                    pathParameters: {'kitchenId': widget.kitchenId},
                  ),
                  onBack: () => context.canPop()
                      ? context.pop()
                      : context.goNamed('discover'),
                  onFavorite: kitchen == null || favorite == null
                      ? null
                      : () => runAccountAction(
                          context,
                          () => ref.read(favorites.notifier).toggle(kitchen),
                        ),
                  onShare: kitchen == null ? null : () => _share(kitchen),
                  onDetails: kitchen == null ? null : _openInfo,
                  onAccount: () => context.pushNamed('account'),
                ),
                Expanded(
                  child: details.when(
                    data: (data) => _buildDetails(data, selection, basket),
                    loading: () => const Center(
                      child: CircularProgressIndicator(color: AppDesign.brand),
                    ),
                    error: (error, stack) => KitchenLoadError(
                      notFound: error is KitchenNotFound,
                      onRetry: () => ref.invalidate(
                        kitchenDetailsProvider(widget.kitchenId),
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

  Widget _buildDetails(
    KitchenDetails details,
    KitchenSelection selection,
    BasketDraft basket,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final coverHeight = (constraints.maxWidth * 340 / 591)
          .clamp(170.0, 290.0)
          .toDouble();
      final pinOffset =
          coverHeight -
          KitchenOverview.overlap +
          KitchenOverview.profileExtent +
          KitchenOverview.bottomGap;
      final categories = kitchenMenuCategories(details.dishes);
      final selected = categories.containsKey(selection.categoryId)
          ? selection.categoryId
          : null;
      final dishes = selected == null
          ? details.dishes
          : details.dishes
                .where((dish) => dish.categoryId?.trim() == selected)
                .toList(growable: false);
      final extraText = (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(
        0.0,
        double.infinity,
      );
      final summary = selection.reviewSummary(details);
      return CustomScrollView(
        key: PageStorageKey('kitchen-${details.id}'),
        controller: _scroll,
        scrollBehavior: ScrollConfiguration.of(
          context,
        ).copyWith(scrollbars: false),
        slivers: [
          SliverToBoxAdapter(
            child: KitchenOverview(
              key: _overviewKey,
              details: details,
              coverHeight: coverHeight,
              rating: summary.rating,
              reviewCount: summary.count,
              onOpenInfo: _openInfo,
            ),
          ),
          if (categories.isNotEmpty)
            SliverPersistentHeader(
              pinned: true,
              delegate: KitchenMenuHeader(
                categories: categories,
                selected: selected,
                onSelected: _selectCategory,
                height: 58 + extraText,
              ),
            ),
          if (dishes.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(AppDesign.pageGutter),
                child: Text(
                  'لا توجد أطباق متاحة حالياً',
                  style: AppDesign.arabic(16),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppDesign.pageGutter,
                0,
                AppDesign.pageGutter,
                20,
              ),
              sliver: SliverList.separated(
                itemCount: dishes.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  final dish = dishes[index];
                  Widget card(bool highlighted) => KitchenDishCard(
                    key: ValueKey(dish.id),
                    dish: dish,
                    quantity: basket.quantityOf(dish.id),
                    highlighted: highlighted,
                    onOpenDetails: () => openDishDetails(
                      context,
                      kitchenId: details.id,
                      dishId: dish.id,
                    ),
                    onIncrement: details.acceptsOrders
                        ? () => addDishForBuyer(
                            context,
                            ref,
                            kitchenId: details.id,
                            kitchenName: details.title,
                            dish: dish,
                          )
                        : null,
                    onDecrement: () => _changeQuantity(details, dish, -1),
                  );
                  return index == 0 && dish.featured
                      ? ListenableBuilder(
                          listenable: _scroll,
                          builder: (context, child) => card(
                            _scroll.hasClients &&
                                _scroll.offset >= pinOffset - 1,
                          ),
                        )
                      : card(false);
                },
              ),
            ),
        ],
      );
    },
  );

  void _changeQuantity(KitchenDetails kitchen, KitchenDish dish, int delta) =>
      ref
          .read(checkoutProvider.notifier)
          .changeQuantity(kitchen.id, dish, delta, kitchenName: kitchen.title);
}
