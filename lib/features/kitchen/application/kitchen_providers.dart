import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../management/data/management_api.dart';
import '../data/kitchen_details_repository.dart';
import '../data/public_menu_repository.dart';
import '../domain/kitchen_details.dart';

final _publicMenuProvider = Provider<PublicMenuRepository>(
  (ref) => PublicMenuRepository(
    ref.watch(backendApiProvider),
    includeSamples: includeSampleKitchens,
  ),
);

final _demoMenuProvider = Provider<DemoKitchenDetailsRepository>(
  (ref) => DemoKitchenDetailsRepository(ref.watch(previewManagementProvider)),
);

final kitchenDetailsRepositoryProvider = Provider<KitchenDetailsRepository>((
  ref,
) {
  return appPreview
      ? ref.watch(_demoMenuProvider)
      : ref.watch(_publicMenuProvider);
});

final kitchenDetailsProvider = FutureProvider.autoDispose
    .family<KitchenDetails, String>(
      (ref, kitchenId) =>
          ref.watch(kitchenDetailsRepositoryProvider).getDetails(kitchenId),
      retry: (count, error) => null,
    );

final kitchenCatalogRepositoryProvider = Provider<KitchenCatalogRepository>((
  ref,
) {
  if (appPreview) return ref.watch(_demoMenuProvider);
  return ref.watch(_publicMenuProvider);
});

final kitchenCatalogProvider = FutureProvider<List<KitchenSummary>>(
  (ref) => ref.watch(kitchenCatalogRepositoryProvider).listKitchens(),
  retry: (count, error) => null,
);

// Keep the test menu usable during a cold start or a server outage.
// Preserve the original provider's error so the UI can offer a retry.
final _sampleCatalogProvider = FutureProvider<List<KitchenSummary>>(
  (ref) => const DemoKitchenDetailsRepository.samples().listKitchens(),
);

AsyncValue<List<KitchenSummary>> catalogForDisplay(WidgetRef ref) {
  final catalog = ref.watch(kitchenCatalogProvider);
  if (!includeSampleKitchens || catalog.hasValue && !catalog.hasError) {
    return catalog;
  }
  return ref.watch(_sampleCatalogProvider);
}

class KitchenSelection {
  const KitchenSelection({this.categoryId, this.reviews = const []});

  final String? categoryId;
  final List<KitchenReview> reviews;

  ({double rating, int count}) reviewSummary(KitchenDetails details) {
    final count = details.reviewCount + reviews.length;
    if (count == 0) return (rating: 0, count: 0);
    final localStars = reviews.fold(0, (sum, review) => sum + review.stars);
    return (
      rating: (details.rating * details.reviewCount + localStars) / count,
      count: count,
    );
  }
}

final kitchenSelectionProvider =
    NotifierProvider.family<
      KitchenSelectionController,
      KitchenSelection,
      String
    >(KitchenSelectionController.new);

class KitchenSelectionController extends Notifier<KitchenSelection> {
  KitchenSelectionController(String _);

  @override
  KitchenSelection build() => const KitchenSelection();

  void selectCategory(String? id) {
    if (state.categoryId == id) return;
    state = KitchenSelection(categoryId: id, reviews: state.reviews);
  }

  void saveReview(KitchenReview review, {KitchenReview? original}) {
    if (review.stars < 1 || review.stars > 5) return;
    final updated = KitchenReview(
      stars: review.stars,
      comment: review.comment.trim(),
      guestName: review.guestName.trim(),
      context: original == null ? review.context : original.context,
    );
    final reviews = [...state.reviews];
    if (original == null) {
      reviews.insert(0, updated);
    } else {
      final index = reviews.indexOf(original);
      if (index < 0) return;
      reviews[index] = updated;
    }
    state = KitchenSelection(
      categoryId: state.categoryId,
      reviews: List.unmodifiable(reviews),
    );
  }
}
