import 'package:damascus_food/app_router.dart';
import 'package:damascus_food/core/network/api_client.dart';
import 'package:damascus_food/core/network/backend_api.dart';
import 'package:damascus_food/features/account/application/addresses_provider.dart';
import 'package:damascus_food/features/account/application/session_provider.dart';
import 'package:damascus_food/features/checkout/application/checkout_provider.dart';
import 'package:damascus_food/features/checkout/application/orders_provider.dart';
import 'package:damascus_food/features/checkout/data/api_orders_repository.dart';
import 'package:damascus_food/features/checkout/domain/order.dart';
import 'package:damascus_food/features/kitchen/application/kitchen_providers.dart';
import 'package:damascus_food/main.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

const _kitchenId = 'c6ac0f01-0dfa-49ce-ba60-dc500bd31098';
const _dishId = '6f1c0e3a-1b2c-4d5e-8f90-a1b2c3d4e5f6';
const _addressId = '77777777-2222-4333-8444-555555555555';
const _city = {
  'public_id': 'c45ab361-13c4-48ef-81bf-65751e2cd77f',
  'name_ar': 'دمشق',
};
const _address = {
  'public_id': _addressId,
  'street_text': 'المزة',
  'city': _city,
  'is_default': true,
};
const _kitchen = {
  'public_id': _kitchenId,
  'name_ar': 'مطبخ التجربة',
  'city': _city,
  'is_open_now': true,
  'status': 'approved',
};
const _buyer = '0944000001', _cook = '0944000002';

// The only shared state between the two independent Flutter containers.
class _Server extends Interceptor {
  final orders = <ApiObject>[];
  int price = 8000, cookReads = 0;
  bool offline = false, loseReply = false;
  final requests = <String>[];
  ApiObject get dish => {
    'public_id': _dishId,
    'name_ar': 'كبة',
    'price': '$price.00',
    'is_active': true,
  };

  @override
  void onRequest(RequestOptions r, RequestInterceptorHandler handler) {
    final path = r.path.replaceFirst('/api/v1', '');
    final body = r.data as ApiObject? ?? {};
    final auth = r.headers['Authorization'];
    void send(Object? data, [int code = 200]) {
      final result = Response(data: data, statusCode: code, requestOptions: r);
      if (code >= 400) {
        handler.reject(
          DioException.badResponse(
            statusCode: code,
            requestOptions: r,
            response: result,
          ),
        );
      } else {
        handler.resolve(result);
      }
    }

    if (path == '/auth/verify') {
      expectSync(body['code'], '012345');
      final cook = body['phone'] == _cook;
      final id = cook ? 'owner' : 'buyer';
      send({
        'user': {
          'public_id': id,
          'phone': body['phone'],
          'roles': ['customer', if (cook) 'cook'],
        },
        'token': id,
      });
      return;
    }
    if (path.startsWith('/kitchens')) {
      expectSync(auth, isNull);
      send(switch (path) {
        '/kitchens' => {
          'data': [_kitchen],
        },
        '/kitchens/$_kitchenId' => _kitchen,
        '/kitchens/$_kitchenId/dishes' => {
          'data': [dish],
        },
        _ => throw StateError(path),
      });
      return;
    }
    if (path == '/me/kitchen' && auth == 'Bearer buyer') {
      send({'code': 'kitchen_not_found'}, 404);
      return;
    }
    if (path == '/me/addresses') {
      send({
        'data': [if (auth == 'Bearer buyer') _address],
      });
      return;
    }
    if (path == '/cuisines' || path == '/dish-categories') {
      send({'data': []});
      return;
    }
    if (path.startsWith('/me/kitchen') || path == '/me/dishes') {
      expectSync(auth, 'Bearer owner');
      if (path == '/me/kitchen') return send(_kitchen);
      if (path == '/me/kitchen/wallet')
        return send({'balance': '5000.00', 'currency': 'SYP'});
      if (path == '/me/dishes')
        return send({
          'data': [dish],
        });
      if (path == '/me/kitchen/orders') {
        cookReads++;
        return send({
          'data': [
            for (final row in orders.reversed)
              {
                ...row,
                'customer': {'name': 'نور', 'phone': _buyer},
              },
          ],
        });
      }
      final row = orders.singleWhere(
        (o) => o['public_id'] == path.split('/')[4],
      );
      expectSync(r.method, 'POST');
      final action = path.split('/').last;
      if (row['status'] == 'cancelled')
        return send({'code': 'order_not_placed'}, 409);
      if (action == 'accept') {
        expectSync(body['prep_minutes'], 25);
        row['estimated_ready_at'] = '2026-12-01T10:25:00Z';
        row['status'] = 'accepted';
      } else if (action == 'reject') {
        expectSync(body['reason'], 'الكمية خلصت');
        row['status'] = 'rejected';
      } else {
        expectSync(
          body['status'],
          row['status'] == 'accepted' ? 'preparing' : 'ready_for_pickup',
        );
        row['status'] = body['status'];
      }
      return send({...row});
    }
    expectSync(auth, 'Bearer buyer');
    if (path == '/orders') {
      expectSync(r.method, 'POST');
      expectSync(body['address_id'], _addressId);
      expectSync(body['kitchen_id'], _kitchenId);
      final item = apiRows(body['items']).single;
      expectSync(item['dish_id'], _dishId);
      expectSync(item['quantity'], 2);
      final key = body['client_request_id'] as String;
      requests.add(key);
      final existing = orders
          .where((o) => o['client_request_id'] == key)
          .firstOrNull;
      if (existing != null) return send({...existing});
      final row = <String, dynamic>{
        'order_number': 'MB-${1042 + orders.length}',
        'public_id': '11111111-2222-4333-8444-55555555555${orders.length}',
        'kitchen': _kitchen,
        'status': 'placed',
        'items': [
          {
            'name_ar': 'كبة',
            'quantity': 2,
            'unit_price': '$price.00',
            'notes': item['notes'],
          },
        ],
        'client_request_id': key,
        'total': '${2 * price + 1500}.00',
        'delivery_fee': '1500.00',
        'placed_at': '2026-12-01T10:00:00Z',
        'address': _address,
      };
      orders.add(row);
      if (loseReply) {
        loseReply = false;
        return send({}, 503);
      }
      return send({...row}, 201);
    }
    if (path == '/me/orders') {
      if (offline) return send({}, 503);
      return send({
        'data': [
          for (final row in orders.reversed) {...row},
        ],
      });
    }
    if (path.startsWith('/me/orders/')) {
      final row = orders.singleWhere(
        (o) => o['public_id'] == path.split('/')[3],
      );
      if (path.endsWith('/cancel')) {
        if (row['status'] != 'placed')
          return send({'code': 'order_not_placed'}, 409);
        row['status'] = 'cancelled';
      }
      return send({...row});
    }
    throw StateError(path);
  }
}

Future<ProviderContainer> _device(_Server server, String phone) async {
  FlutterSecureStorage.setMockInitialValues({'min-al-bayt.intro-seen.v2': '1'});
  final dio = Dio()..interceptors.add(server);
  final scope = ProviderContainer(
    overrides: [dioProvider.overrideWithValue(dio)],
  );
  addTearDown(() {
    scope.dispose();
    dio.close(force: true);
  });
  await scope.read(sessionProvider.future);
  await scope.read(sessionProvider.notifier).verify(phone, '012345');
  return scope;
}

void main() {
  testWidgets(
    'two mobile sessions place, cancel, accept, prepare and reject through the API',
    (tester) async {
      tester.view.physicalSize = const Size(780, 870);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final server = _Server();
      final buyer = (await tester.runAsync(() => _device(server, _buyer)))!;
      final cook = (await tester.runAsync(() => _device(server, _cook)))!;
      final shop = buyer.read(appRouterProvider);
      cook.read(appRouterProvider).go('/cook');
      shop.go('/kitchens/$_kitchenId/basket');
      final checkout = buyer.read(checkoutProvider.notifier);
      final kitchen = (await tester.runAsync(
        () =>
            buyer.read(kitchenDetailsRepositoryProvider).getDetails(_kitchenId),
      ))!;
      void fill() {
        checkout.changeQuantity(
          _kitchenId,
          kitchen.dishes.single,
          2,
          kitchenName: kitchen.title,
        );
        checkout.setItemNote(_kitchenId, _dishId, 'بدون بصل');
      }

      fill();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              for (final device in [buyer, cook])
                Expanded(
                  child: UncontrolledProviderScope(
                    container: device,
                    child: const DamascusFoodApp(),
                  ),
                ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String text) async {
        expect(find.text(text), findsWidgets, reason: text);
        final button = find.text(text).last;
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      Future<void> poll() async {
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
      }

      Future<void> submit() async {
        await tap('مراجعة وتأكيد الطلب');
        await tap('نعم، أكّد الطلب');
        expect(buyer.read(checkoutProvider).itemCount, 0);
        expect(find.textContaining('الإجمالي مع التوصيل'), findsOneWidget);
        await poll();
      }

      expect(
        buyer.read(basketProvider(_kitchenId)).address?.publicId,
        _addressId,
      );
      expect(server.cookReads, greaterThan(0));
      final beforePause = server.cookReads;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await poll();
      expect(server.cookReads, beforePause);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      for (
        var frame = 0;
        frame < 10 && server.cookReads == beforePause;
        frame++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
      expect(server.cookReads, greaterThan(beforePause));
      await submit();
      expect(server.orders.length, 1);
      await tap('الطلبات');
      expect(find.text('MB-1042'), findsOneWidget);
      expect(find.textContaining('بدون بصل'), findsWidgets);
      await tap('إلغاء الطلب');
      await tap('نعم، ألغي الطلب');
      await poll();
      expect(server.orders.first['status'], 'cancelled');
      expect(find.text('ملغى'), findsWidgets);
      shop.go('/kitchens/$_kitchenId/basket');
      fill();
      await tester.pumpAndSettle();
      await submit();
      expect(server.requests.toSet().length, 2);
      await tap('قبول الطلب');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'وقت التحضير بالدقائق (اختياري)'),
        '25',
      );
      await tap('تأكيد القبول');
      await poll();
      expect(find.text('وقت الجاهزية المتوقع'), findsOneWidget);
      expect(find.text('إلغاء الطلب'), findsNothing);
      expect(buyer.read(ordersProvider).requireValue.orders.first.total, 17500);
      server.offline = true;
      await tap('بدء التحضير');
      await poll();
      expect(buyer.read(ordersProvider).requireValue.liveUnavailable, true);
      expect(
        buyer.read(ordersProvider).requireValue.orders.first.status,
        OrderStatus.confirmed,
      );
      server.offline = false;
      await poll();
      expect(
        buyer.read(ordersProvider).requireValue.orders.first.status,
        OrderStatus.preparing,
      );
      await tap('جاهز للاستلام');
      await poll();
      expect(
        buyer.read(ordersProvider).requireValue.orders.first.status,
        OrderStatus.ready,
      );
      shop.go('/kitchens/$_kitchenId/basket');
      fill();
      await tester.pumpAndSettle();
      await submit();
      await tap('رفض الطلب');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'السبب (اختياري)'),
        'الكمية خلصت',
      );
      await tap('رفض الطلب');
      await poll();
      expect(
        buyer.read(ordersProvider).requireValue.orders.first.status,
        OrderStatus.rejected,
      );
      expect(find.text('رفض المطبخ الطلب'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
    skip: appPreview,
  );

  test(
    'a previously loaded address book preselects the default on first checkout',
    () async {
      final device = await _device(_Server(), _buyer);
      final book = device.listen(addressesProvider, (_, _) {});
      await device.read(addressesProvider.future);
      expect(
        device.read(basketProvider(_kitchenId)).address?.publicId,
        _addressId,
      );
      book.close();
    },
    skip: appPreview,
  );

  test(
    'lost response retains the request UUID even after repository recreation',
    () async {
      final server = _Server()..loseReply = true;
      final buyer = await _device(server, _buyer);
      final kitchen = await buyer
          .read(kitchenDetailsRepositoryProvider)
          .getDetails(_kitchenId);
      final basket = BasketDraft(
        address: const DeliveryAddress(
          publicId: _addressId,
          label: 'البيت',
          area: 'المزة',
          building: '',
        ),
        lines: {
          _dishId: BasketLine(
            dish: kitchen.dishes.single,
            unitPrice: 8000,
            quantity: 2,
          ),
        },
      );
      ApiOrdersRepository session() => ApiOrdersRepository(
        buyer.read(backendApiProvider),
        accountId: 'buyer',
      );
      await expectLater(
        session().placeOrder(kitchen, basket),
        throwsA(isA<ApiFailure>()),
      );
      final recovered = await session().placeOrder(kitchen, basket);
      expect(server.requests.toSet().length, 1);
      expect(recovered.label, 'MB-1042');
      final next = await session().placeOrder(kitchen, basket);
      expect(server.requests.toSet().length, 2);
      expect(next.label, 'MB-1043');
    },
    skip: appPreview,
  );

  test(
    'city mismatch and changed prices never submit or clear a basket',
    () async {
      final server = _Server();
      final buyer = await _device(server, _buyer);
      final checkout = buyer.read(checkoutProvider.notifier);
      final kitchen = await buyer
          .read(kitchenDetailsRepositoryProvider)
          .getDetails(_kitchenId);
      checkout.changeQuantity(_kitchenId, kitchen.dishes.single, 2);
      checkout.setDeliveryAddress(
        const DeliveryAddress(
          publicId: _addressId,
          cityId: 'other',
          label: '',
          area: 'دمشق',
          building: '',
        ),
      );
      await expectLater(
        checkout.placeOrder(kitchen),
        throwsA(
          isA<ApiFailure>().having((e) => e.code, 'city', 'city_mismatch'),
        ),
      );
      checkout.setDeliveryAddress(
        const DeliveryAddress(
          publicId: _addressId,
          label: '',
          area: 'دمشق',
          building: '',
        ),
      );
      server.price = 9500;
      await expectLater(
        checkout.placeOrder(kitchen),
        throwsA(
          isA<ApiFailure>().having((e) => e.code, 'menu', 'menu_changed'),
        ),
      );
      expect(server.requests, isEmpty);
      expect(buyer.read(checkoutProvider).itemCount, 2);
    },
    skip: appPreview,
  );
}
