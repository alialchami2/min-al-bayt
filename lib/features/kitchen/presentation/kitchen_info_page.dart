import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../design/app_design.dart';
import '../../../design/design_widgets.dart';
import '../../checkout/presentation/checkout_widgets.dart';
import '../application/kitchen_providers.dart';
import '../domain/kitchen_details.dart';
import 'kitchen_facts.dart';
import 'kitchen_tabs_content.dart';
import 'kitchen_widgets.dart';

class KitchenInfoPage extends ConsumerWidget {
  const KitchenInfoPage({super.key, required this.kitchenId});

  final String kitchenId;

  Future<void> _openReviewForm(
    BuildContext context,
    WidgetRef ref, {
    KitchenReview? original,
    KitchenReviewContext? reviewContext,
  }) async {
    final review = await showModalBottomSheet<KitchenReview>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppDesign.card,
      constraints: const BoxConstraints(maxWidth: AppDesign.maxContentWidth),
      builder: (context) => KitchenReviewForm(
        original: original,
        reviewContext: original == null ? reviewContext : original.context,
      ),
    );
    if (!context.mounted || review == null) return;
    ref
        .read(kitchenSelectionProvider(kitchenId).notifier)
        .saveReview(review, original: original);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = kitchenDetailsProvider(kitchenId);
    return Scaffold(
      backgroundColor: AppDesign.canvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppDesign.maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CheckoutHeader(
                  title: 'معلومات المطبخ',
                  onBack: () => context.canPop()
                      ? context.pop()
                      : context.goNamed(
                          'kitchenDetails',
                          pathParameters: {'kitchenId': kitchenId},
                        ),
                ),
                Expanded(
                  child: ref
                      .watch(provider)
                      .when(
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (error, _) => KitchenLoadError(
                          notFound: error is KitchenNotFound,
                          onRetry: () => ref.invalidate(provider),
                        ),
                        data: (details) => _buildInfo(context, ref, details),
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfo(
    BuildContext context,
    WidgetRef ref,
    KitchenDetails details,
  ) {
    final selection = ref.watch(kitchenSelectionProvider(kitchenId));
    final summary = selection.reviewSummary(details);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppDesign.pageGutter,
        14,
        AppDesign.pageGutter,
        24,
      ),
      children: [
        KitchenProfileCard(
          details: details,
          rating: summary.rating,
          reviewCount: summary.count,
          showHighlights: false,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: KitchenFacts(details),
        ),
        if (details.cookName.isNotEmpty || details.cuisines.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: DesignSurface(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 5,
                  children: [
                    if (details.cookName.isNotEmpty)
                      Text(
                        'الطبّاخ · ${details.cookName}',
                        style: AppDesign.arabic(17, weight: 700),
                      ),
                    if (details.cuisines.isNotEmpty)
                      Text(details.cuisines.join(' · ')),
                  ],
                ),
              ),
            ),
          ),
        if (details.chefBio.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          DesignSurface(
            color: AppDesign.softGreen,
            border: null,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 5,
                children: [
                  Text(
                    'عن صاحبة المطبخ',
                    style: AppDesign.arabic(
                      19,
                      weight: 800,
                      color: AppDesign.brand,
                    ),
                  ),
                  Text(
                    details.chefBio,
                    style: AppDesign.arabic(16, height: 1.45),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (details.chefBio.trim().isEmpty ||
            details.description.trim().isNotEmpty ||
            details.about?.hasContent == true) ...[
          const SizedBox(height: 12),
          KitchenAboutPanel(
            about: details.about,
            description: details.description,
          ),
        ],
        if (!details.isLiveMenu) ...[
          const SizedBox(height: 22),
          Semantics(
            header: true,
            child: Text('التقييمات', style: AppDesign.arabic(21, weight: 800)),
          ),
          const SizedBox(height: 8),
          KitchenReviewsPanel(
            reviews: selection.reviews,
            details: details,
            onAddReview: () => _openReviewForm(
              context,
              ref,
              reviewContext: details.viewerReviewContext,
            ),
            onEditReview: (review) =>
                _openReviewForm(context, ref, original: review),
          ),
        ],
      ],
    );
  }
}
