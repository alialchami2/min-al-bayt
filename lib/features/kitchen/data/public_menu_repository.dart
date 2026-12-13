import '../../../core/location/geo_point.dart';
import '../../../core/network/backend_api.dart';
import '../../management/domain/kitchen_application.dart';
import '../domain/kitchen_details.dart';
import 'kitchen_details_repository.dart';

final _uuidPattern = RegExp(
  r'^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$',
  caseSensitive: false,
);
bool isPublicId(String value) => _uuidPattern.hasMatch(value);

class PublicMenuRepository
    implements KitchenDetailsRepository, KitchenCatalogRepository {
  const PublicMenuRepository(this._api, {bool includeSamples = false})
    : _samples = includeSamples
          ? const DemoKitchenDetailsRepository.samples()
          : null;
  final BackendApi _api;
  final DemoKitchenDetailsRepository? _samples;

  @override
  Future<List<KitchenSummary>> listKitchens() async {
    final rows = await _api.list('/kitchens');
    final byId = {
      for (final row in rows)
        if (isPublicId(apiId(row))) apiId(row): row,
    };
    final live = <KitchenSummary>[];
    // There is no global dishes endpoint. Bound concurrent menu requests,
    // keeping the server's ordering and avoiding one failed menu hiding all.
    final entries = byId.values.toList();
    for (var start = 0; start < entries.length; start += 4) {
      final batch = await Future.wait(
        entries.skip(start).take(4).map(_summary),
      );
      live.addAll(batch.nonNulls);
    }
    return List.unmodifiable([...live, ...?await _samples?.listKitchens()]);
  }

  Future<KitchenSummary?> _summary(ApiObject row) async {
    try {
      final dishes = await _dishes(apiId(row));
      return KitchenSummary.fromDetails(_details(row, dishes));
    } on ApiFailure catch (error) {
      if (error.status == 404) return null;
    } on FormatException {
      // Opening the kitchen retries the full menu.
    }
    return KitchenSummary.fromDetails(
      _details(row, const []),
      menuUnavailable: true,
    );
  }

  @override
  Future<KitchenDetails> getDetails(String kitchenId) async {
    if (!isPublicId(kitchenId)) {
      if (_samples case final samples?) return samples.getDetails(kitchenId);
      throw const KitchenNotFound();
    }
    try {
      final row = await _api.object('GET', '/kitchens/${apiPath(kitchenId)}');
      if (apiId(row) != kitchenId) throw const KitchenNotFound();
      return _details(row, await _dishes(kitchenId));
    } on ApiFailure catch (error) {
      if (error.status == 404) throw const KitchenNotFound();
      rethrow;
    }
  }

  Future<List<KitchenDish>> _dishes(String id) async {
    final dishes = <KitchenDish>[];
    for (final dish in await _api.list('/kitchens/${apiPath(id)}/dishes')) {
      if (dish['is_active'] == false || !isPublicId(apiId(dish))) continue;
      final category = dish['category'] is Map
          ? apiObject(dish['category'])
          : null;
      final price = num.tryParse('${dish['price']}');
      if (price == null || !price.isFinite || price < 0) continue;
      dishes.add(
        KitchenDish(
          id: apiId(dish),
          title: apiText(dish['name_ar']),
          description: apiText(dish['description_ar']),
          photo: apiText(dish['image_url']),
          price: price.round(),
          categoryId: category == null ? null : apiId(category),
          categoryLabel: category == null ? null : apiText(category['name_ar']),
          prepMinutes: int.tryParse('${dish['prep_minutes']}'),
        ),
      );
    }
    return List.unmodifiable(dishes);
  }

  KitchenDetails _details(ApiObject row, List<KitchenDish> dishes) {
    final entry = kitchenApplicationFields(row);
    final city = entry['city'] is Map ? apiObject(entry['city']) : null;
    final cook = entry['cook'] is Map ? apiObject(entry['cook']) : null;
    return KitchenDetails(
      id: apiId(entry),
      cityId: city == null ? null : apiId(city),
      title: apiText(entry['name_ar']),
      address: [
        apiText(city?['name_ar']),
        apiText(entry['area_name_ar']),
        apiText(entry['area_description_ar']),
      ].where((part) => part.isNotEmpty).join(' · '),
      description: apiText(entry['bio_ar']),
      cookName: apiText(cook?['name']).trim(),
      cuisines: List.unmodifiable([
        for (final item in apiRows(entry['cuisines'] ?? []))
          if (apiText(item['name_ar']).isNotEmpty) apiText(item['name_ar']),
      ]),
      publicLocation: parseGeoPoint(entry['latitude'], entry['longitude']),
      cover: '',
      portrait: '',
      verified: true,
      availableNow: entry['is_open_now'] == true,
      preorderAvailable: false,
      rating: double.tryParse('${entry['rating_avg']}') ?? 0,
      reviewCount: apiMoney(entry['rating_count']),
      deliveryMinMinutes: 0,
      deliveryMaxMinutes: 0,
      deliveryFee: 0,
      distanceKm: 0,
      dishes: dishes,
      isLiveMenu: true,
    );
  }
}
