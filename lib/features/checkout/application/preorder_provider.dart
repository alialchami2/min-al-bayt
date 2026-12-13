import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/preorder.dart';
import 'orders_provider.dart';

final preorderRepositoryProvider = Provider<PreorderAvailabilityRepository>(
  (ref) => ref.watch(
    includeSampleKitchens
        ? sampleOrdersRepositoryProvider
        : previewOrdersRepositoryProvider,
  ),
);

final preorderAvailabilityProvider = FutureProvider.autoDispose
    .family<PreorderAvailability, String>(
      (ref, kitchenId) => ref.watch(preorderRepositoryProvider).load(kitchenId),
      retry: (count, error) => null,
    );
