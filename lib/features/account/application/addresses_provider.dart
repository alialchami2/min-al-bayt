import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/geo_point.dart';
import '../../../core/network/backend_api.dart';
import '../../checkout/domain/order.dart';
import 'session_provider.dart';

final citiesProvider = FutureProvider<List<ApiObject>>(
  (ref) => ref.watch(backendApiProvider).list('/cities'),
  retry: (_, _) => null,
);

final addressesProvider = FutureProvider.autoDispose<List<ApiObject>>((ref) {
  final user = ref.watch(sessionProvider.select((value) => value.value?.id));
  return user == null
      ? []
      : ref
            .watch(backendApiProvider)
            .list('/me/addresses', authenticated: true);
}, retry: (_, _) => null);

DeliveryAddress deliveryAddress(ApiObject row) => DeliveryAddress(
  label: apiText(row['label']).isEmpty
      ? 'عنوان التوصيل'
      : apiText(row['label']),
  area: apiText(row['street_text']),
  building: apiText(row['building_notes']),
  publicId: apiId(row),
  cityId: row['city'] is Map ? apiId(apiObject(row['city'])) : null,
  cityName: row['city'] is Map
      ? apiText(apiObject(row['city'])['name_ar'])
      : '',
  location: parseGeoPoint(row['latitude'], row['longitude']),
);
