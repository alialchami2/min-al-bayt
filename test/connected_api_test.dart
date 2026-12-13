import 'package:damascus_food/core/network/backend_api.dart';
import 'package:damascus_food/features/checkout/data/api_orders_repository.dart';
import 'package:damascus_food/features/checkout/domain/order.dart';
import 'package:damascus_food/features/kitchen/data/public_menu_repository.dart';
import 'package:damascus_food/features/kitchen/domain/catalog.dart';
import 'package:damascus_food/features/kitchen/domain/kitchen_details.dart';
import 'package:damascus_food/features/management/data/management_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const _kitchenId = 'c6ac0f01-0dfa-49ce-ba60-dc500bd31098';
const _dishId = '6f1c0e3a-1b2c-4d5e-8f90-a1b2c3d4e5f6';
const _orderId = '11111111-2222-4333-8444-555555555555';
const _addressId = '77777777-2222-4333-8444-555555555555';

const _kitchen = {
  'public_id': _kitchenId,
  'name_ar': 'مطبخ الشام',
  'bio_ar': 'أكل بيتي\n\nالمنطقة: المزة',
  'is_open_now': false,
  'latitude': '33.5100',
  'longitude': '36.2700',
  'rating_count': 7,
  'rating_avg': '4.50',
  'cook': {'name': 'نور'},
  'city': {'name_ar': 'دمشق'},
  'cuisines': [
    {'name_ar': 'شامي'},
  ],
};
const _dish = {
  'public_id': _dishId,
  'name_ar': 'كبة',
  'price': '8000.00',
  'prep_minutes': 25,
  'is_active': true,
  'category': {'public_id': 'uuid-category', 'name_ar': 'مقبلات'},
};
ApiObject _order(String status) => {
  'public_id': _orderId,
  'order_number': 'MB-1042',
  'status': status,
  'placed_at': '2026-12-01T10:00:00Z',
  'kitchen': {'public_id': _kitchenId, 'name_ar': 'مطبخ الشام'},
  'items': [
    {'name_ar': 'كبة', 'quantity': 2, 'unit_price': '8000.00'},
  ],
  'address': {'street_text': 'المزة', 'city_name_ar': 'دمشق'},
  'delivery_fee': '1500.00',
  'total': '17500.00',
  if (status == 'accepted') 'estimated_ready_at': '2026-12-01T10:25:00Z',
};

BackendApi _mock((int, Object?) Function(RequestOptions) answer) {
  final dio = Dio();
  addTearDown(() => dio.close(force: true));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (request, handler) {
        final (status, data) = answer(request);
        final response = Response(
          requestOptions: request,
          statusCode: status,
          data: data,
        );
        if (status >= 400) {
          handler.reject(
            DioException.badResponse(
              statusCode: status,
              requestOptions: request,
              response: response,
            ),
          );
        } else {
          handler.resolve(response);
        }
      },
    ),
  );
  return BackendApi(dio, ApiCredentials()..token = 'test-only');
}

void main() {
  test(
    'public catalog uses live metadata and menus without sending a bearer token',
    () async {
      final repo = PublicMenuRepository(
        _mock((r) {
          expect(r.headers.containsKey('Authorization'), isFalse);
          expect(r.method, 'GET');
          return switch (r.path) {
            '/api/v1/kitchens' => (
              200,
              {
                'data': [_kitchen],
              },
            ),
            '/api/v1/kitchens/$_kitchenId' => (200, _kitchen),
            '/api/v1/kitchens/$_kitchenId/dishes' => (
              200,
              {
                'data': [
                  _dish,
                  {..._dish, 'is_active': false},
                ],
              },
            ),
            _ => (404, {}),
          };
        }),
      );
      final catalog = await repo.listKitchens();
      final entry = catalog.single;
      expect(entry.chefName, 'نور');
      expect(entry.availableNow, isFalse);
      expect(entry.acceptsOrders, isTrue);
      expect(entry.address, 'دمشق · المزة');
      expect(
        CatalogResults(
          catalog,
          query: 'شامي',
          category: FoodCategory.appetizers,
        ).dishes.single.dish.id,
        _dishId,
      );
      expect(CatalogResults(catalog, readyOnly: true).kitchens, isEmpty);
      final kitchen = await repo.getDetails(_kitchenId);
      expect(kitchen.rating, 4.5);
      expect(kitchen.reviewCount, 7);
      expect(kitchen.description, 'أكل بيتي');
      expect(kitchen.publicLocation?.latitude, 33.51);
      expect(kitchen.averagePreparationMinutes, 25);
      expect(kitchen.dishes.single.price, 8000);
      expect(kitchen.dishes.single.categoryId, 'uuid-category');
      await expectLater(
        repo.getDetails(_addressId),
        throwsA(isA<KitchenNotFound>()),
      );
    },
  );

  test('one unavailable menu leaves the other kitchens usable', () async {
    final repo = PublicMenuRepository(
      _mock(
        (r) => switch (r.path) {
          '/api/v1/kitchens' => (
            200,
            {
              'data': [
                _kitchen,
                {..._kitchen, 'public_id': _addressId},
              ],
            },
          ),
          '/api/v1/kitchens/$_kitchenId/dishes' => (503, {}),
          _ => (
            200,
            {
              'data': [_dish],
            },
          ),
        },
      ),
    );
    final catalog = await repo.listKitchens();
    expect(catalog.first.menuUnavailable, isTrue);
    expect(catalog.last.dishes.single.id, _dishId);
  });

  test(
    'retry retains the checkout UUID, cancellation uses the server order ID',
    () async {
      final ids = <String>[];
      final api = _mock((r) {
        if (r.path == '/api/v1/kitchens/$_kitchenId') return (200, _kitchen);
        if (r.path == '/api/v1/kitchens/$_kitchenId/dishes')
          return (
            200,
            {
              'data': [_dish],
            },
          );
        expect(r.headers['Authorization'], 'Bearer test-only');
        if (r.path == '/api/v1/orders') {
          expect(r.method, 'POST');
          final body = apiObject(r.data);
          expect(body['kitchen_id'], _kitchenId);
          expect(body['address_id'], _addressId);
          expect(body['items'], [
            {'dish_id': _dishId, 'quantity': 2},
          ]);
          ids.add(body['client_request_id'] as String);
          if (ids.length == 1) return (503, {});
          return (200, _order('placed'));
        }
        if (r.path == '/api/v1/me/orders/$_orderId/cancel') {
          expect(r.method, 'POST');
          return (200, _order('cancelled'));
        }
        return (404, {});
      });
      final repo = ApiOrdersRepository(api);
      final kitchen = await PublicMenuRepository(api).getDetails(_kitchenId);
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
      expect(basket.issueFor(kitchen, DateTime.now()), isNull);
      await expectLater(
        repo.placeOrder(kitchen, basket),
        throwsA(isA<ApiFailure>()),
      );
      final placed = await repo.placeOrder(kitchen, basket);
      expect(ids.length, 2);
      expect(ids.toSet().length, 1);
      expect(isPublicId(ids.first), isTrue);
      expect(placed.canCancel, isTrue);
      expect(placed.label, 'MB-1042');
      expect(placed.total, 17500);
      final canceled = await repo.cancelOrder(placed.id);
      expect(canceled.status, OrderStatus.canceled);
      expect(canceled.canCancel, isFalse);
      final accepted = decodeApiOrder(_order('accepted'));
      expect(
        accepted.estimatedReadyAt?.toUtc(),
        DateTime.utc(2026, 12, 1, 10, 25),
      );
      expect(accepted.estimatedArrival, isNull);
      expect(accepted.canCancel, isFalse);
    },
  );

  test(
    'cook actions and customer cancellation conflicts reach authenticated endpoints',
    () async {
      final actions = <String>[];
      final api = _mock((r) {
        expect(r.headers['Authorization'], 'Bearer test-only');
        if (r.path == '/api/v1/me/orders/$_orderId/cancel')
          return (
            409,
            {
              'code': 'order_not_placed',
              'message': 'لا يمكن إلغاء الطلب في هذه الحالة.',
            },
          );
        expect(r.method, 'POST');
        final action = r.path.split('/').last;
        expect(r.path, '/api/v1/me/kitchen/orders/$_orderId/$action');
        actions.add(action);
        if (action == 'accept') expect(r.data, {'prep_minutes': 25});
        return (
          200,
          _order(
            action == 'accept'
                ? 'accepted'
                : apiObject(r.data)['status'] as String,
          ),
        );
      });
      final cook = BackendManagementApi(api);
      await cook.moveOrder(_orderId, 'accept', fields: {'prep_minutes': 25});
      await cook.moveOrder(_orderId, 'status', fields: {'status': 'preparing'});
      await cook.moveOrder(
        _orderId,
        'status',
        fields: {'status': 'ready_for_pickup'},
      );
      expect(actions, ['accept', 'status', 'status']);
      await expectLater(
        ApiOrdersRepository(api).cancelOrder(_orderId),
        throwsA(
          isA<ApiFailure>().having((e) => e.code, 'code', 'order_not_placed'),
        ),
      );
    },
  );
}
