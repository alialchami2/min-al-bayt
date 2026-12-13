import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../kitchen/application/favorite_kitchens_provider.dart';
import '../../kitchen/application/kitchen_providers.dart';
import '../application/session_provider.dart';
import 'session_pages.dart';

class FavoriteKitchensPage extends ConsumerWidget {
  const FavoriteKitchensPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = favoriteKitchensProvider(
      ref.watch(accountStorageScopeProvider),
    );

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppDesign.maxContentWidth,
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDesign.pageGutter,
                  ),
                  child: SizedBox(
                    height: 64,
                    child: Row(
                      children: [
                        IconButton(
                          constraints: const BoxConstraints.tightFor(
                            width: 32,
                            height: 48,
                          ),
                          padding: EdgeInsets.zero,
                          tooltip: 'رجوع',
                          onPressed: () => context.canPop()
                              ? context.pop()
                              : context.goNamed('account'),
                          icon: const BuyerGlyphIcon(BuyerGlyph.back),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: const Text(
                              'مطابخي المفضّلة',
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                color: AppDesign.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ref
                      .watch(provider)
                      .when(
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (_, _) => Center(
                          child: TextButton(
                            onPressed: () => ref.invalidate(provider),
                            child: const Text(
                              'تعذّر تحميل المفضّلة. جرّب مرة تانية.',
                            ),
                          ),
                        ),
                        data: (favorites) {
                          final kitchens = favorites.entries.toList(
                            growable: false,
                          );
                          return ListView.separated(
                            padding: const EdgeInsets.fromLTRB(
                              AppDesign.pageGutter,
                              8,
                              AppDesign.pageGutter,
                              24,
                            ),
                            itemCount: kitchens.isEmpty ? 1 : kitchens.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              if (kitchens.isEmpty)
                                return const _EmptyFavorites();

                              final kitchen = kitchens[index];
                              return _FavoriteKitchenCard(
                                key: ValueKey(kitchen.key),
                                id: kitchen.key,
                                kitchen: kitchen.value,
                                onOpen: () => context.pushNamed(
                                  'kitchenDetails',
                                  pathParameters: {'kitchenId': kitchen.key},
                                ),
                                onRemove: () => runAccountAction(
                                  context,
                                  () => ref
                                      .read(provider.notifier)
                                      .remove(kitchen.key),
                                ),
                              );
                            },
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

class _FavoriteKitchenCard extends ConsumerWidget {
  const _FavoriteKitchenCard({
    super.key,
    required this.id,
    required this.kitchen,
    required this.onOpen,
    required this.onRemove,
  });

  final String id;
  final SavedKitchen kitchen;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = appPreview
        ? ref.watch(kitchenDetailsProvider(id)).value
        : null;
    final title = details?.title ?? kitchen.title;
    final address = details?.address ?? kitchen.address;
    final photo = details == null
        ? kitchen.photo
        : details.portrait.isEmpty
        ? details.cover
        : details.portrait;
    return DesignSurface(
      shadow: true,
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppDesign.cardRadius),
                  onTap: onOpen,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        SizedBox.square(
                          dimension: 58,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: DesignPhoto(source: photo),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: AppDesign.arabic(19, weight: 700),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                address,
                                style: AppDesign.arabic(
                                  14,
                                  color: AppDesign.mutedInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'إزالة $title من المفضّلة',
                onPressed: onRemove,
                icon: const BuyerGlyphIcon(BuyerGlyph.favorites),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyFavorites extends StatelessWidget {
  const _EmptyFavorites();

  @override
  Widget build(BuildContext context) => DesignSurface(
    radius: AppDesign.largeRadius,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
      child: Column(
        children: [
          const CircleAvatar(
            radius: 25,
            backgroundColor: AppDesign.softAmber,
            child: BuyerGlyphIcon(BuyerGlyph.favorites),
          ),
          const SizedBox(height: 14),
          const Text(
            'لسه ما عندك مطابخ مفضّلة',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'اضغط على القلب بصفحة المطبخ لينضاف لهون.',
            textAlign: TextAlign.center,
            style: AppDesign.arabic(15, color: AppDesign.mutedInk),
          ),
        ],
      ),
    ),
  );
}
