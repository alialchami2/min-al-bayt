import 'dart:ui' as ui;

import 'package:damascus_food/core/location/geo_point.dart';
import 'package:damascus_food/core/location/map_links.dart';
import 'package:damascus_food/core/network/backend_api.dart';
import 'package:damascus_food/core/network/api_client.dart';
import 'package:damascus_food/features/account/application/session_provider.dart';
import 'package:damascus_food/features/account/presentation/addresses_page.dart';
import 'package:damascus_food/features/checkout/domain/order.dart';
import 'package:damascus_food/features/checkout/presentation/checkout_widgets.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:damascus_food/features/checkout/presentation/delivery_pin.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

const GeoPoint _gps = (latitude: 33.517, longitude: 36.278);
const GeoPoint _manualPin = (latitude: 33.5185, longitude: 36.28);
const _address = DeliveryAddress(
  label: 'المنزل',
  area: 'البرامكة',
  building: 'طابق 4',
);

class _DeviceLocation extends GeolocatorPlatform {
  _DeviceLocation({this.granted = true});

  final bool granted;
  int permissionRequests = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.denied;

  @override
  Future<LocationPermission> requestPermission() async {
    permissionRequests++;
    return granted ? LocationPermission.whileInUse : LocationPermission.denied;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async => Position(
    latitude: _gps.latitude,
    longitude: _gps.longitude,
    timestamp: DateTime.utc(2026),
    accuracy: 5,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}

class _TestSession extends SessionController {
  @override
  Future<AccountUser?> build() async => AccountUser.fromJson({
    'public_id': 'customer-id',
    'roles': ['customer'],
  });
}

void main() {
  testWidgets('the Google Maps pin is solid brand green', (tester) async {
    await tester.runAsync(() async {
      final pin = await DeliveryPin.bitmap() as BytesMapBitmap;
      final codec = await ui.instantiateImageCodec(pin.byteData);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final pixels = (await image.toByteData())!;
      final center = ((image.height ~/ 4) * image.width + image.width ~/ 2) * 4;
      expect(pixels.getUint32(center), 0x1C5A35FF);
      expect(pixels.getUint32(0), 0);
      image.dispose();
      codec.dispose();
    });
  });

  test('Google Maps opens a search pin at the exact delivery coordinates', () {
    final link = googleMapsSearchUrl('${_gps.latitude},${_gps.longitude}');
    expect(link.scheme, 'https');
    expect(link.host, 'www.google.com');
    expect(link.path, '/maps/search/');
    expect(link.queryParameters, {'api': '1', 'query': '33.517,36.278'});
  });

  void useLocation(_DeviceLocation device) {
    final previous = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = device;
    addTearDown(() => GeolocatorPlatform.instance = previous);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  final marker = find.byType(DeliveryPin);
  final locate = find.text('استخدم موقعي');
  final save = find.text('حفظ العنوان');

  Finder coordinateField() => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(TextFormField),
  );
  Future<void> enterCoordinates(WidgetTester tester, String input) async {
    await tap(tester, find.textContaining('إحداثيات الدبوس'));
    await tester.enterText(coordinateField(), input);
    await tap(tester, find.text('تحديد الدبوس'));
  }

  Future<void> openPreview(
    WidgetTester tester,
    ValueChanged<DeliveryAddress?> onSaved, {
    DeliveryAddress? previous = _address,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  onSaved(await editDeliveryAddress(context, previous)),
              child: const Text('تعديل عنوان التوصيل'),
            ),
          ),
        ),
      ),
    );
    await tap(tester, find.text('تعديل عنوان التوصيل'));
  }

  testWidgets('a new address saves immediately after GPS without text', (
    tester,
  ) async {
    useLocation(_DeviceLocation());
    DeliveryAddress? saved;
    await openPreview(tester, (address) => saved = address, previous: null);
    await tap(tester, locate);
    expect(find.text('المنطقة والشارع'), findsNothing);
    expect(find.text('البناء والطابق'), findsNothing);
    expect(find.text('إدخال إحداثيات الدبوس'), findsNothing);
    await tap(tester, save);
    expect(saved?.label, 'المنزل');
    expect(saved?.area, DeliveryAddress.pinOnlyArea);
    expect(saved?.building, isEmpty);
    expect(saved?.location, _gps);
    expect(saved?.isComplete, isTrue);
  });

  testWidgets(
    'keyless preview requests permission and saves an adjusted Google pin',
    (tester) async {
      final device = _DeviceLocation();
      useLocation(device);
      DeliveryAddress? saved;
      await openPreview(tester, (address) => saved = address);
      expect(marker, findsNothing);
      expect(device.permissionRequests, 0);

      await tap(tester, locate);
      expect(device.permissionRequests, 1);
      expect(marker, findsOneWidget);
      expect(find.text('دقّة موقع الجهاز حوالي 5 متر.'), findsOneWidget);
      expect(find.text('عرض الدبوس بخرائط Google'), findsOneWidget);
      await enterCoordinates(
        tester,
        googleMapsSearchUrl('33.5185,36.28').toString(),
      );
      expect(find.text('دقّة موقع الجهاز حوالي 5 متر.'), findsNothing);
      expect(find.text('عرض الدبوس بخرائط Google'), findsOneWidget);

      await tap(tester, save);
      expect(saved?.area, _address.area);
      expect(saved?.building, _address.building);
      expect(saved?.location, _manualPin);
    },
  );

  testWidgets('denied permission leaves manual pin selection available', (
    tester,
  ) async {
    useLocation(_DeviceLocation(granted: false));
    DeliveryAddress? saved;
    await openPreview(tester, (address) => saved = address);
    await tap(tester, locate);
    expect(find.textContaining('اسمح بالوصول للموقع'), findsOneWidget);
    expect(marker, findsNothing);

    await tap(tester, save);
    expect(saved, isNull);
    await enterCoordinates(tester, '99, 36.28');
    expect(find.text('الصق إحداثيات الدبوس من Google Maps.'), findsOneWidget);
    await tester.enterText(coordinateField(), '33.5185, 36.28');
    await tap(tester, find.text('تحديد الدبوس'));
    expect(marker, findsOneWidget);
    await tap(tester, save);
    expect(saved?.location, _manualPin);
  });

  testWidgets(
    'connected address saves a pin without text and keeps optional details editable',
    (tester) async {
      useLocation(_DeviceLocation());
      const city = {'public_id': 'city-id', 'name_ar': 'دمشق'};
      ApiObject? savedOnServer;
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              Object? data;
              if (options.path == '/api/v1/cities') {
                data = {
                  'data': [city],
                };
              } else if (options.method == 'POST' ||
                  options.method == 'PATCH') {
                final payload = apiObject(options.data);
                if (options.method == 'POST') {
                  expect(payload['city_id'], 'city-id');
                  expect(payload['latitude'], _gps.latitude);
                  expect(payload['longitude'], _gps.longitude);
                } else {
                  expect(options.path, '/api/v1/me/addresses/address-id');
                  expect(payload.keys.toSet(), {
                    'street_text',
                    'building_notes',
                  });
                }
                expect(
                  payload['street_text'],
                  options.method == 'POST'
                      ? DeliveryAddress.pinOnlyArea
                      : _address.area,
                );
                expect(
                  payload['building_notes'],
                  options.method == 'POST' ? isNull : _address.building,
                );
                savedOnServer = {
                  ...?savedOnServer,
                  ...payload,
                  'public_id': 'address-id',
                  if (payload.containsKey('latitude'))
                    'latitude': '${payload['latitude']}',
                  if (payload.containsKey('longitude'))
                    'longitude': '${payload['longitude']}',
                  'city': city,
                };
                data = {'data': savedOnServer};
              } else {
                data = {
                  'data': [if (savedOnServer != null) savedOnServer],
                };
              }
              handler.resolve(
                Response(requestOptions: options, data: data, statusCode: 200),
              );
            },
          ),
        );
      addTearDown(() => dio.close(force: true));
      final api = BackendApi(dio, ApiCredentials()..token = 'buyer-token');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(_TestSession.new),
            backendApiProvider.overrideWithValue(api),
          ],
          child: const MaterialApp(home: AddressesPage()),
        ),
      );
      await tester.pumpAndSettle();
      if (appPreview) {
        expect(
          find.text('هذه الصفحة متاحة في النسخة المتصلة بالخادم.'),
          findsOneWidget,
        );
        expect(savedOnServer, isNull);
        return;
      }
      await tap(tester, find.text('إضافة عنوان'));
      await tap(tester, locate);
      expect(find.text('المدينة · دمشق'), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      await tap(tester, save);
      expect(savedOnServer, isNotNull);

      await tap(tester, find.text('دمشق · ${DeliveryAddress.pinOnlyArea}'));
      expect(marker, findsOneWidget);
      await tap(tester, find.text('تفاصيل العنوان (اختياري)'));
      final street = find.widgetWithText(TextFormField, 'المنطقة والشارع');
      await tester.ensureVisible(street);
      await tester.enterText(street, _address.area);
      final building = find.widgetWithText(TextFormField, 'البناء والطابق');
      await tester.ensureVisible(building);
      await tester.enterText(building, _address.building);
      await tap(tester, find.text('تفاصيل العنوان (اختياري)'));
      await tap(tester, save);
      expect(savedOnServer?['street_text'], _address.area);
      expect(savedOnServer?['building_notes'], _address.building);
      expect(savedOnServer?['latitude'], '${_gps.latitude}');
      expect(savedOnServer?['longitude'], '${_gps.longitude}');
    },
  );
}
