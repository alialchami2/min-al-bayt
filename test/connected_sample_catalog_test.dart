import 'package:damascus_food/app_router.dart';
import 'package:damascus_food/core/network/api_client.dart';
import 'package:damascus_food/core/network/backend_api.dart';
import 'package:damascus_food/design/design_widgets.dart';
import 'package:damascus_food/features/account/application/session_provider.dart';
import 'package:damascus_food/features/checkout/application/checkout_provider.dart';
import 'package:damascus_food/features/checkout/application/orders_provider.dart';
import 'package:damascus_food/features/checkout/data/api_orders_repository.dart';
import 'package:damascus_food/features/checkout/domain/order.dart';
import 'package:damascus_food/features/checkout/presentation/basket_dish_card.dart';
import 'package:damascus_food/features/checkout/presentation/baskets_page.dart';
import 'package:damascus_food/features/kitchen/application/kitchen_providers.dart';
import 'package:damascus_food/features/kitchen/domain/preview_kitchen_ids.dart';
import 'package:damascus_food/features/kitchen/presentation/catalog_widgets.dart';
import 'package:damascus_food/main.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'a 405 on the live directory keeps the test kitchens visible and allows retry',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1050);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      FlutterSecureStorage.setMockInitialValues({
        'min-al-bayt.intro-seen.v2': '1',
      });
      addTearDown(() => rootBundle.evict('assets/kitchen/details.json'));
      var attempts = 0;
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              if (options.path == '/api/v1/kitchens' && attempts++ == 0) {
                handler.reject(
                  DioException.badResponse(
                    statusCode: 405,
                    requestOptions: options,
                    response: Response(
                      requestOptions: options,
                      statusCode: 405,
                    ),
                  ),
                );
                return;
              }
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {'data': []},
                ),
              );
            },
          ),
        );
      addTearDown(() => dio.close(force: true));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [dioProvider.overrideWithValue(dio)],
          child: const DamascusFoodApp(),
        ),
      );
      await tester.pumpAndSettle();
      final retry = find.textContaining('إعادة تحميل المطابخ الفعلية');
      expect(retry, findsOneWidget);
      expect(find.text('مطبخ تجريبي'), findsWidgets);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(retry, findsNothing);
      expect(find.text('مطبخ تجريبي'), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    skip: !includeSampleKitchens,
  );

  testWidgets('the connected build includes the bundled dishes and real OTP', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1050);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const yasmin = 'preview-yasmin-damascus';
    const liveKitchen = 'ccbbefb5-acbc-4482-b338-9fefb71ec6d5';
    final requests = <RequestOptions>[];
    final client = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            final (status, data) = switch (options.path) {
              '/api/v1/kitchens/$liveKitchen' => (
                200,
                {
                  'public_id': liveKitchen,
                  'name_ar': 'مطبخ الاختبار',
                  'is_open_now': true,
                },
              ),
              '/api/v1/auth/otp' => (202, null),
              '/api/v1/auth/verify' => (
                200,
                {
                  'token': 'sample-token',
                  'user': {
                    'public_id': 'sample-buyer',
                    'phone': '+963944000001',
                  },
                },
              ),
              _ => (200, {'data': []}),
            };
            handler.resolve(
              Response(requestOptions: options, statusCode: status, data: data),
            );
          },
        ),
      );
    addTearDown(() => client.close(force: true));
    FlutterSecureStorage.setMockInitialValues({
      'min-al-bayt.intro-seen.v2': '1',
    });
    final container = ProviderContainer(
      overrides: [dioProvider.overrideWithValue(client)],
    );
    addTearDown(container.dispose);
    final router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const DamascusFoodApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('تسجيل الدخول'), findsOneWidget);
    expect(find.byTooltip('السلة'), findsNothing);
    expect(find.byTooltip('الإشعارات'), findsNothing);
    router.goNamed('baskets');
    await tester.pumpAndSettle();
    expect(find.text('سجّل الدخول للمتابعة'), findsOneWidget);
    router.goNamed('home');
    await tester.pumpAndSettle();
    final catalog = container.read(kitchenCatalogProvider).requireValue;
    final samples = catalog.where((kitchen) => kitchen.isSample);
    expect(
      samples.map((kitchen) => kitchen.id),
      unorderedEquals([referenceKitchenId, yasmin, 'preview-sit-al-sham']),
    );
    expect(
      samples.every(
        (kitchen) => kitchen.cover.isNotEmpty && kitchen.acceptsOrders,
      ),
      isTrue,
    );
    expect(
      samples.expand((kitchen) => kitchen.dishes).map((dish) => dish.title),
      containsAll(['فتّة حمص شامية', 'صفيحة شامية باللحمة', 'معمول تمر']),
    );
    expect(find.text('مطبخ تجريبي'), findsWidgets);
    expect(find.text('فتح قائمة مطبخ'), findsNothing);
    const dishName = 'فتّة حمص شامية';
    router.goNamed(
      'discover',
      queryParameters: {'view': 'dishes', 'q': dishName},
    );
    await tester.pumpAndSettle();
    expect(find.text('فتح قائمة مطبخ'), findsNothing);
    expect(find.text('تسجيل الدخول'), findsOneWidget);
    expect(find.byTooltip('السلة'), findsNothing);
    expect(find.byTooltip('الإشعارات'), findsNothing);
    final catalogDishTitle = find.descendant(
      of: find.byType(CatalogDishCard),
      matching: find.text(dishName),
    );
    expect(catalogDishTitle, findsOneWidget);
    expect(find.text('طبق تجريبي'), findsOneWidget);
    final add = find.byTooltip('أضف للسلة');
    expect(find.text('أضف للسلة'), findsNothing);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sign-in-phone')), findsOneWidget);
    expect(container.read(checkoutProvider).itemCount, 0);
    await tester.tap(find.byTooltip('رجوع'));
    await tester.pumpAndSettle();
    expect(catalogDishTitle, findsOneWidget);
    expect(container.read(checkoutProvider).itemCount, 0);

    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('sign-in-phone')),
      '0944000001',
    );
    await tester.tap(find.text('إرسال الرمز'));
    await tester.pumpAndSettle();
    expect(requests.last.path, '/api/v1/auth/otp');
    expect(find.text('ادخل الرقم المرسل اليك عالواتساب'), findsOneWidget);
    expect(find.textContaining('رمز المعاينة'), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('sign-in-code')),
      '012345',
    );
    await tester.tap(find.text('تأكيد الرمز'));
    await tester.pumpAndSettle();
    expect(catalogDishTitle, findsOneWidget);
    expect(find.text('تسجيل الدخول'), findsNothing);
    expect(find.byTooltip('الإشعارات'), findsOneWidget);
    expect(container.read(checkoutProvider).itemCount, 1);
    await tester.tap(find.byTooltip('السلة (1)'));
    await tester.pumpAndSettle();
    expect(find.byType(BasketsPage), findsOneWidget);
    final card = find.byType(BasketDishCard);
    expect(card, findsOneWidget);
    final photo = find.descendant(of: card, matching: find.byType(DesignPhoto));
    final title = find.descendant(of: card, matching: find.text(dishName));
    expect(tester.widget<DesignPhoto>(photo).source, isNotEmpty);
    expect(
      tester.getRect(photo).left,
      greaterThan(tester.getRect(title).right),
    );
    expect(find.text('حمص ولبن وخبز محمّص مع الصنوبر'), findsOneWidget);
    await tester.tap(find.byTooltip('زيادة $dishName'));
    await tester.pumpAndSettle();
    expect(tester.widget<BasketDishCard>(card).line.quantity, 2);
    await tester.tap(find.byTooltip('إنقاص $dishName'));
    await tester.pumpAndSettle();
    expect(tester.widget<BasketDishCard>(card).line.quantity, 1);
    await tester.tap(find.text('متابعة الطلب'));
    await tester.pumpAndSettle();
    expect(find.text('عنوان تجريبي'), findsOneWidget);
    expect(find.byType(BasketDishCard), findsOneWidget);
    await tester.tap(find.textContaining('تأكيد طلب تجريبي ·'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('نعم، أكّد الطلب'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/orders');
    final saved =
        (await container.read(sampleOrdersRepositoryProvider).loadHistory())
            .orders
            .single;
    expect(saved.kitchenId, yasmin);
    expect(saved.basket.address?.label, DeliveryAddress.sample.label);
    expect(find.text('طلب تجريبي ${saved.label}'), findsOneWidget);
    await tester.tap(find.text('تتبّع طلبك'));
    await tester.pumpAndSettle();
    expect(find.text('تم حفظ الطلب التجريبي بهالمتصفح.'), findsOneWidget);
    router.go('/orders');
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء الطلب'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('نعم، ألغي الطلب'));
    await tester.pumpAndSettle();
    expect(
      container.read(ordersProvider).requireValue.orders.single.status,
      OrderStatus.canceled,
    );
    final postPaths = requests
        .where((request) => request.method == 'POST')
        .map((request) => request.path);
    expect(postPaths, ['/api/v1/auth/otp', '/api/v1/auth/verify']);

    final menus = container.read(kitchenDetailsRepositoryProvider);
    final sample = await menus.getDetails(yasmin);
    await expectLater(
      ApiOrdersRepository(
        container.read(backendApiProvider),
      ).placeOrder(sample, const BasketDraft()),
      throwsA(isA<ApiFailure>()),
    );
    expect(postPaths, ['/api/v1/auth/otp', '/api/v1/auth/verify']);
    final liveMenu = (await tester.runAsync(
      () => menus.getDetails(liveKitchen),
    ))!;
    expect(liveMenu.isSample, isFalse);
    expect(liveMenu.availableNow, isTrue);
    expect(requests.last.path, '/api/v1/kitchens/$liveKitchen/dishes');

    await tester.runAsync(
      () => container.read(sessionProvider.notifier).signOut(),
    );
    router.goNamed('home');
    await tester.pumpAndSettle();
    expect(find.text('تسجيل الدخول'), findsOneWidget);
    expect(find.byTooltip('السلة'), findsNothing);
    expect(find.byTooltip('الإشعارات'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  }, skip: !includeSampleKitchens);
}
