import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

final googleMapsAuthFailed = ValueNotifier(false);

Future<void> prepareGoogleMaps(String key) async {
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
      return;
    case TargetPlatform.iOS:
      const channel = MethodChannel('min_al_bayt/google_maps');
      if (await channel.invokeMethod<bool>('configure', key) == true) return;
      throw StateError('Google Maps could not be configured.');
    default:
      throw UnsupportedError('Google Maps is unavailable on this platform.');
  }
}
