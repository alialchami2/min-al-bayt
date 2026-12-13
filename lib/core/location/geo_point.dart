typedef GeoPoint = ({double latitude, double longitude});

GeoPoint? parseGeoPoint(Object? latitude, Object? longitude) {
  final lat = double.tryParse('$latitude');
  final lng = double.tryParse('$longitude');
  if (lat == null ||
      lng == null ||
      !lat.isFinite ||
      !lng.isFinite ||
      lat.abs() > 90 ||
      lng.abs() > 180) {
    return null;
  }
  return (latitude: lat, longitude: lng);
}
