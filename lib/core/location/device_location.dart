import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'geo_point.dart';

Future<GeoPoint> currentDeviceLocation() async =>
    (await currentDeviceLocationFix()).point;

Future<({GeoPoint point, double? accuracyMeters})>
currentDeviceLocationFix() async {
  if (!kIsWeb) {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationServiceDisabledException();
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw PermissionDeniedException('Location permission denied');
    }
  }
  // On the web the browser asks for permission as part of this call.
  final position = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: Duration(seconds: 25),
    ),
  );
  final point = parseGeoPoint(position.latitude, position.longitude);
  if (point == null)
    throw StateError('The device returned an invalid location.');
  final accuracy = position.accuracy;
  return (
    point: point,
    accuracyMeters: accuracy.isFinite && accuracy > 0 ? accuracy : null,
  );
}

String deviceLocationError(Object error) => switch (error) {
  PermissionDeniedException() =>
    'اسمح بالوصول للموقع من إعدادات المتصفح أو الجهاز وجرّب مرة تانية.',
  LocationServiceDisabledException() =>
    'فعّل خدمة الموقع على جهازك وجرّب مرة تانية.',
  TimeoutException() => 'أخذ تحديد الموقع وقت طويل. جرّب مرة تانية.',
  _ => 'تعذّر تحديد الموقع. تأكّد من إعدادات الموقع وجرّب مرة تانية.',
};
