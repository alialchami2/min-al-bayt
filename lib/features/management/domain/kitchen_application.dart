import '../../../core/location/geo_point.dart';
import '../../../core/network/backend_api.dart';

typedef KitchenLocation = GeoPoint;

KitchenLocation? kitchenLocationFromRow(ApiObject row) =>
    parseGeoPoint(row['latitude'], row['longitude']);

KitchenLocation? publicKitchenLocationFromRow(ApiObject row) =>
    parseGeoPoint(row['public_latitude'], row['public_longitude']);

const _areaLabel = 'المنطقة: ';
const _detailsLabel = '\nوصف المنطقة: ';

ApiObject kitchenApplicationFields(ApiObject row) {
  if (row.containsKey('area_name_ar')) return row;
  final bio = apiText(row['bio_ar']);
  final separator = bio.lastIndexOf('\n\n$_areaLabel');
  final area = separator >= 0 ? bio.substring(separator + 2) : bio;
  if (!area.startsWith(_areaLabel)) return row;
  final details = area.indexOf(_detailsLabel);
  return {
    ...row,
    'bio_ar': separator < 0 ? null : bio.substring(0, separator),
    'area_name_ar': area.substring(
      _areaLabel.length,
      details < 0 ? null : details,
    ),
    if (details >= 0)
      'area_description_ar': area.substring(details + _detailsLabel.length),
  };
}

ApiObject kitchenApplicationPayload(ApiObject fields) {
  final bio = apiText(fields['bio_ar']);
  final area = apiText(fields['area_name_ar']);
  final details = apiText(fields['area_description_ar']);
  final combined = [
    if (bio.isNotEmpty) bio,
    if (area.isNotEmpty)
      '$_areaLabel$area${details.isEmpty ? '' : '$_detailsLabel$details'}',
  ].join('\n\n');
  if (combined.runes.length > 2000) {
    throw const ApiFailure('اختصر نبذة المطبخ أو وصف المنطقة قبل الحفظ.');
  }
  return {
    'name_ar': fields['name_ar'],
    'bio_ar': combined.isEmpty ? null : combined,
    'city_id': fields['city_id'],
    'latitude': fields['latitude'],
    'longitude': fields['longitude'],
  };
}

ApiObject withKitchenLocation(ApiObject fields, KitchenLocation? location) {
  if (location == null) {
    throw const ApiFailure('حدّد موقع المطبخ قبل إرسال الطلب.');
  }
  return {
    ...fields,
    'latitude': location.latitude,
    'longitude': location.longitude,
  };
}
