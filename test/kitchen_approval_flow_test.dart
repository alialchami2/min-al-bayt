import 'package:damascus_food/app_router.dart';
import 'package:damascus_food/core/network/api_client.dart';
import 'package:damascus_food/design/design_widgets.dart';
import 'package:damascus_food/features/account/application/session_provider.dart';
import 'package:damascus_food/features/management/data/management_api.dart';
import 'package:damascus_food/main.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

const _city = {'public_id': 'city-1', 'name_ar': 'دمشق'};
const _kitchenId = 'c6ac0f01-0dfa-49ce-ba60-dc500bd31098';
const _dishId = '6f1c0e3a-1b2c-4d5e-8f90-a1b2c3d4e5f6';
const _approval = 'تم اعتماد مطبخك';

class _Location extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async => Position(
    latitude: 33.51,
    longitude: 36.27,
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

class _KitchenApi extends Interceptor {
  Map<String, dynamic>? application;
  Map<String, dynamic>? dish;
  bool approved = false;
  bool open = false;

  Map<String, dynamic> _user(bool admin) => {
    'public_id': admin ? 'admin-id' : 'cook-id',
    'phone': admin ? '+963944000002' : '+963944000001',
    'roles': ['customer', if (admin) 'admin' else if (approved) 'cook'],
  };

  Map<String, dynamic> get _kitchen => {
    ...?application,
    'public_id': _kitchenId,
    'status': approved ? 'approved' : 'pending',
    'is_open_now': open,
    'city': _city,
  };

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = options.headers['Authorization'];
    final admin = token == 'Bearer admin-token';
    void reply(Object? data, [int status = 200]) {
      final response = Response(
        requestOptions: options,
        data: data,
        statusCode: status,
      );
      if (status >= 400) {
        handler.reject(
          DioException.badResponse(
            statusCode: status,
            requestOptions: options,
            response: response,
          ),
        );
      } else {
        handler.resolve(response);
      }
    }

    switch (options.path) {
      case '/api/v1/auth/verify':
        final isAdmin = (options.data as Map)['phone'] == _user(true)['phone'];
        reply({
          'token': isAdmin ? 'admin-token' : 'cook-token',
          'user': _user(isAdmin),
        });
      case '/api/v1/auth/logout':
        reply(null, 204);
      case '/api/v1/me':
        reply({'data': _user(admin)});
      case '/api/v1/cities':
        reply({
          'data': [_city],
        });
      case '/api/v1/kitchens/$_kitchenId':
        expect(token, isNull);
        reply(_kitchen);
      case '/api/v1/me/kitchen/open':
        expect(token, 'Bearer cook-token');
        expect(options.method, 'PATCH');
        open = (options.data as Map)['is_open_now'] as bool;
        reply(_kitchen);
      case '/api/v1/me/kitchen/wallet':
        expect(token, 'Bearer cook-token');
        reply({'balance': '5000.00', 'currency': 'SYP'});
      case '/api/v1/kitchens':
        if (options.method == 'GET') {
          expect(token, isNull);
          reply({
            'data': [if (approved) _kitchen],
          });
          return;
        }
        expect(token, 'Bearer cook-token');
        application = Map<String, dynamic>.from(options.data as Map);
        expect(application!.keys.toSet(), {
          'name_ar',
          'bio_ar',
          'city_id',
          'latitude',
          'longitude',
        });
        expect(application!['city_id'], 'city-1');
        expect(application!['latitude'], 33.51);
        expect(application!['longitude'], 36.27);
        reply({'data': _kitchen}, 201);
      case '/api/v1/me/kitchen':
        if (application == null || token != 'Bearer cook-token') {
          reply({'message': 'لا يوجد مطبخ', 'code': 'kitchen_not_found'}, 404);
        } else {
          reply({'data': _kitchen});
        }
      case '/api/v1/admin/kitchens':
        expect(admin, isTrue);
        reply({
          'data': [
            if (application != null &&
                options.queryParameters['status'] == _kitchen['status'])
              {..._kitchen, 'owner': _user(false)},
          ],
        });
      case '/api/v1/admin/kitchens/$_kitchenId/approve':
        expect(admin, isTrue);
        expect(options.method, 'POST');
        approved = true;
        reply({'data': _kitchen});
      case '/api/v1/me/dishes':
        expect(token, 'Bearer cook-token');
        if (options.method == 'POST') {
          dish = {
            'public_id': _dishId,
            ...options.data as Map<String, dynamic>,
          };
          reply({'data': dish}, 201);
        } else {
          reply({
            'data': [?dish],
          });
        }
      case '/api/v1/me/dishes/$_dishId':
        expect(token, 'Bearer cook-token');
        expect(options.method, 'PATCH');
        dish!.addAll(options.data as Map<String, dynamic>);
        reply({'data': dish});
      case '/api/v1/kitchens/$_kitchenId/dishes':
        reply({
          'data': [if (dish?['is_active'] == true) dish],
        });
      case '/api/v1/me/orders':
      case '/api/v1/me/kitchen/orders':
      case '/api/v1/cuisines':
      case '/api/v1/dish-categories':
        reply({'data': []});
      default:
        reply({'message': 'Unknown mock request'}, 404);
    }
  }
}

void main() {
  Future<ProviderContainer> session(
    _KitchenApi backend, {
    required bool admin,
  }) async {
    final container = ProviderContainer(
      overrides: [
        dioProvider.overrideWith((ref) {
          final dio = Dio()..interceptors.add(backend);
          ref.onDispose(() => dio.close(force: true));
          return dio;
        }),
      ],
    );
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);
    await container
        .read(sessionProvider.notifier)
        .verify(admin ? '+963944000002' : '+963944000001', '123456');
    return container;
  }

  Future<void> launch(
    WidgetTester tester,
    ProviderContainer container,
    String path,
  ) async {
    container.read(appRouterProvider).go(path);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const DamascusFoodApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'min-al-bayt.intro-seen.v2': '1',
    });
  });

  testWidgets('customer submission and approval alert use the shared API', (
    tester,
  ) async {
    final platform = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = _Location();
    addTearDown(() => GeolocatorPlatform.instance = platform);
    final backend = _KitchenApi();
    final customer = (await tester.runAsync(
      () => session(backend, admin: false),
    ))!;
    final admin = (await tester.runAsync(() => session(backend, admin: true)))!;
    await launch(tester, customer, '/cook/apply');

    await tester.tap(find.text('اختار من القائمة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('دمشق').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'اسم المطبخ'),
      'مطبخ التجربة',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'اسم المنطقة'),
      'المزة',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    final locate = find.text('استخدم موقعي لتحديد المطبخ');
    await tester.ensureVisible(locate);
    await tester.tap(locate);
    await tester.pumpAndSettle();
    final submit = find.text('إرسال طلب فتح المطبخ');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(backend.application?['bio_ar'], 'المنطقة: المزة');
    expect(find.text('بانتظار المراجعة'), findsOneWidget);

    customer.read(appRouterProvider).go('/account');
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => admin
          .read(managementApiProvider)
          .reviewKitchen(_kitchenId, approve: true),
    );
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    final bell = find.byTooltip('الإشعارات');
    final badge = find.descendant(of: bell, matching: find.byType(Badge));
    expect(tester.widget<Badge>(badge).isLabelVisible, isTrue);
    await tester.tap(bell);
    await tester.pumpAndSettle();
    await tester.tap(find.text(_approval));
    await tester.pumpAndSettle();
    expect(find.text('تم اعتماد مطبخك.'), findsOneWidget);
    await tester.tap(find.text('دخول لوحة المطبخ'));
    await tester.pumpAndSettle();
    expect(customer.read(sessionProvider).value?.isCook, isTrue);
    expect(find.text('لوحة المطبخ'), findsOneWidget);
  }, skip: adminOnly || appPreview);

  testWidgets('admin dashboard opens and approves a server application', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = _KitchenApi()..application = {'name_ar': 'مطبخ التجربة'};
    final admin = (await tester.runAsync(() => session(backend, admin: true)))!;
    await launch(tester, admin, adminOnly ? '/' : '/admin');
    expect(find.text('لوحة الإدارة'), findsOneWidget);
    expect(find.text('مطبخ التجربة'), findsOneWidget);
    final approve = find.widgetWithText(FilledButton, 'اعتماد');
    await tester.ensureVisible(approve);
    await tester.pumpAndSettle();
    await tester.tap(approve);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: approve),
    );
    await tester.pumpAndSettle();
    expect(backend.approved, isTrue);
    if (adminOnly) {
      await tester.tap(find.byTooltip('تسجيل الخروج'));
      await tester.pumpAndSettle();
      expect(find.text('سجّل الدخول للمتابعة'), findsOneWidget);
    }
  }, skip: appPreview);

  testWidgets('cook can add, edit and clear the public dish description', (
    tester,
  ) async {
    final backend = _KitchenApi()
      ..application = {'name_ar': 'مطبخ التجربة'}
      ..approved = true;
    final cook = (await tester.runAsync(() => session(backend, admin: false)))!;
    await launch(tester, cook, '/cook');

    Future<void> tapText(String label) async {
      final target = find.text(label).first;
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    expect(find.text('محفظة المطبخ'), findsOneWidget);
    expect(find.textContaining('5,000'), findsOneWidget);
    await tapText('فتح المطبخ');
    expect(backend.open, isTrue);
    await tapText('قائمة الأكل');
    await tapText('إضافة طبق');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'اسم الطبق'),
      'ورق عنب',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'السعر بالليرة السورية'),
      '22000',
    );
    await tapText('حفظ');
    expect(backend.dish?['description_ar'], isNull);
    expect(backend.dish?['price'], 22000);
    expect(backend.dish?['prep_minutes'], isNull);

    const description = 'محشي بالرز واللحمة. الحصّة تكفي شخصين.';
    final details = find.widgetWithText(
      TextFormField,
      'تفاصيل الطبق (اختياري)',
    );
    await tapText('تعديل');
    final prep = find.widgetWithText(
      TextFormField,
      'وقت التحضير بالدقائق (اختياري)',
    );
    await tester.enterText(prep, '25');
    await tester.enterText(details, description);
    await tapText('حفظ');
    expect(backend.dish?['description_ar'], description);
    expect(backend.dish?['prep_minutes'], 25);
    final router = cook.read(appRouterProvider)
      ..go('/kitchens/$_kitchenId/dishes/$_dishId');
    await tester.pumpAndSettle();
    expect(find.text(description), findsOneWidget);
    expect(find.byType(BrandMark), findsOneWidget);

    router.go('/cook');
    await tester.pumpAndSettle();
    await tapText('قائمة الأكل');
    await tapText('تعديل');
    await tester.enterText(details, '');
    await tester.enterText(prep, '');
    await tapText('حفظ');
    expect(backend.dish?['description_ar'], isNull);
    expect(backend.dish?['prep_minutes'], isNull);
    router.go('/kitchens/$_kitchenId/dishes/$_dishId');
    await tester.pumpAndSettle();
    expect(find.text('ورق عنب'), findsOneWidget);
    expect(find.text('عن الطبق'), findsNothing);
  }, skip: adminOnly || appPreview);
}
