import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/location/geo_point.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../kitchen/domain/kitchen_details.dart';
import '../domain/order.dart';

OrderStatus apiOrderStatus(Object? status) => switch (status) {
  'accepted' => OrderStatus.confirmed,
  'preparing' => OrderStatus.preparing,
  'ready_for_pickup' => OrderStatus.ready,
  'picked_up' || 'out_for_delivery' => OrderStatus.onTheWay,
  'delivered' => OrderStatus.delivered,
  'cancelled' || 'canceled' => OrderStatus.canceled,
  'rejected' => OrderStatus.rejected,
  'failed' => OrderStatus.failed,
  'placed' => OrderStatus.pending,
  _ => throw const FormatException('Unknown order status'),
};

CustomerOrder decodeApiOrder(ApiObject json) {
  final id = apiId(json);
  if (id.isEmpty) throw const FormatException('Missing order id');
  final label = apiText(json['order_number']);
  final kitchen = apiObject(json['kitchen']);
  final address = json['address'] is Map
      ? apiObject(json['address'])
      : const <String, dynamic>{};
  final delivery = json['delivery'] is Map
      ? apiObject(json['delivery'])
      : const <String, dynamic>{};
  final placed = DateTime.parse(apiText(json['placed_at'])).toLocal();
  final items = apiRows(json['items']);
  final status = apiOrderStatus(json['status']);
  return CustomerOrder(
    number: int.tryParse(RegExp(r'\d+$').stringMatch(label) ?? '') ?? 0,
    publicId: id,
    serverNumber: label.isEmpty ? id : label,
    kitchenId: apiId(kitchen),
    kitchenName: apiText(kitchen['name_ar']),
    kitchenAddress: apiText(kitchen['city_name_ar']),
    createdAt: placed,
    basket: BasketDraft(
      timing: OrderTiming.now,
      address: DeliveryAddress(
        label: apiText(address['label']),
        area: [
          apiText(address['city_name_ar']),
          apiText(address['street_text']),
        ].where((part) => part.isNotEmpty).join(' · '),
        building: apiText(address['building_notes']),
        location: parseGeoPoint(address['latitude'], address['longitude']),
      ),
      deliveryNote: apiText(json['customer_notes']),
      lines: Map.unmodifiable({
        for (final (index, item) in items.indexed)
          '$index': BasketLine(
            dish: KitchenDish(
              id: apiText(item['dish_id']),
              title: apiText(item['name_ar']),
              description: '',
              photo: '',
            ),
            unitPrice: apiMoney(item['unit_price']),
            quantity: apiMoney(item['quantity']),
            note: apiText(item['notes']),
          ),
      }),
    ),
    deliveryFee: apiMoney(json['delivery_fee']),
    serverTotal: apiMoney(json['total']),
    serverDiscount: apiMoney(json['discount']),
    status: status,
    estimatedReadyAt: DateTime.tryParse(
      apiText(json['estimated_ready_at']),
    )?.toLocal(),
    estimatedArrival: DateTime.tryParse(
      apiText(delivery['estimated_at']),
    )?.toLocal(),
    milestones: {
      OrderStatus.pending: placed,
      for (final (key, stage) in [
        ('accepted_at', OrderStatus.confirmed),
        ('preparing_at', OrderStatus.preparing),
        ('ready_at', OrderStatus.ready),
        ('picked_up_at', OrderStatus.onTheWay),
        ('delivered_at', OrderStatus.delivered),
      ])
        if (DateTime.tryParse(apiText(json[key])) case final time?)
          stage: time.toLocal(),
    },
  );
}

class ApiOrdersRepository implements OrdersRepository {
  ApiOrdersRepository(this._api, {this.accountId, this.sessionActive});

  final BackendApi _api;
  final String? accountId;
  final bool Function()? sessionActive;
  static const _storage = FlutterSecureStorage(
    webOptions: WebOptions(useSessionStorage: true),
  );
  final _requests = <String, ({String id, String payload})>{};

  // Keep only an idempotency key and a fingerprint, never address or note text.
  String _key(String kitchen) =>
      'min-al-bayt.checkout:$apiBaseUrl:$accountId:$kitchen';

  Future<void> _restore(String kitchen) async {
    if (accountId == null || _requests.containsKey(kitchen)) return;
    try {
      final record = await _storage.read(key: _key(kitchen));
      if (record == null) return;
      final parts = record.split(':');
      if (parts.length == 2 &&
          parts.first.length == 36 &&
          parts.last.length == 64) {
        _requests[kitchen] = (id: parts.first, payload: parts.last);
      }
    } on Exception {
      // Fallback to the in-memory key when storage is disabled.
    }
  }

  Future<void> _persist(String kitchen) async {
    if (accountId == null) return;
    try {
      final entry = _requests[kitchen];
      if (entry == null) {
        await _storage.delete(key: _key(kitchen));
      } else {
        await _storage.write(
          key: _key(kitchen),
          value: '${entry.id}:${entry.payload}',
        );
      }
    } on Exception {
      // Storage availability must not change the result of a server order.
    }
  }

  void _verifyAccount() {
    if (sessionActive?.call() == false) {
      throw const ApiFailure('تغيّر الحساب. راجع طلباتك قبل المحاولة مجدداً.');
    }
  }

  @override
  Future<OrderHistory> loadHistory() async => OrderHistory(
    orders: List.unmodifiable(
      (await _api.list('/me/orders', authenticated: true)).map(decodeApiOrder),
    ),
  );

  Future<CustomerOrder> loadOrder(String id) async => decodeApiOrder(
    await _api.object('GET', '/me/orders/${apiPath(id)}', authenticated: true),
  );

  @override
  Future<CustomerOrder> placeOrder(
    KitchenDetails kitchen,
    BasketDraft basket,
  ) async {
    if (kitchen.isSample) {
      throw const ApiFailure('هالقائمة للمعاينة.');
    }
    if (basket.timing == OrderTiming.scheduled || basket.promoApplied) {
      throw const ApiFailure('هالنسخة تدعم الطلب الفوري والدفع نقداً.');
    }
    final addressId = basket.address?.publicId;
    if (addressId == null || addressId.isEmpty)
      throw const ApiFailure('اختار عنوان توصيل محفوظ.');
    if (basket.lines.isEmpty ||
        basket.lines.length > 30 ||
        basket.lines.values.any(
          (line) =>
              line.quantity < 1 || line.quantity > 99 || line.note.length > 200,
        ) ||
        basket.deliveryNote.length > 500) {
      throw const ApiFailure('راجع عدد الأصناف والكميات وطول ملاحظات الطلب.');
    }
    final body = {
      'kitchen_id': kitchen.id,
      'address_id': addressId,
      if (basket.deliveryNote.isNotEmpty) 'customer_notes': basket.deliveryNote,
      'items': [
        for (final line in basket.lines.values)
          {
            'dish_id': line.dish.id,
            'quantity': line.quantity,
            if (line.note.isNotEmpty) 'notes': line.note,
          },
      ],
    };
    final payload = sha256.convert(utf8.encode(jsonEncode(body))).toString();
    await _restore(kitchen.id);
    _verifyAccount();
    final previous = _requests[kitchen.id];
    if (previous != null && previous.payload != payload) {
      final history = await _api.list('/me/orders', authenticated: true);
      _verifyAccount();
      if (history.any((row) => row['client_request_id'] == previous.id)) {
        _requests.remove(kitchen.id);
        await _persist(kitchen.id);
        throw const ApiFailure(
          'الطلب السابق مسجّل. راجعه من طلباتي قبل إرسال السلة المعدّلة.',
          code: 'previous_order',
        );
      }
    }
    final requestId = previous?.payload == payload
        ? previous!.id
        : _requestId();
    _requests[kitchen.id] = (id: requestId, payload: payload);
    await _persist(kitchen.id);
    _verifyAccount();
    try {
      final order = decodeApiOrder(
        await _api.object(
          'POST',
          '/orders',
          authenticated: true,
          body: {...body, 'client_request_id': requestId},
        ),
      );
      if (order.kitchenId != kitchen.id) {
        throw const FormatException('Order kitchen mismatch');
      }
      _requests.remove(kitchen.id);
      await _persist(kitchen.id);
      return order;
    } on ApiFailure catch (error) {
      if (error.uncertain) {
        throw ApiFailure(
          'تعذّر تأكيد تسجيل الطلب. راجع طلباتي.',
          code: 'order_uncertain',
          status: error.status,
          uncertain: true,
        );
      }
      if (error.status != 401) {
        _requests.remove(kitchen.id);
        await _persist(kitchen.id);
      }
      rethrow;
    } on FormatException {
      throw const ApiFailure(
        'تعذّر تأكيد تسجيل الطلب. راجع طلباتي.',
        code: 'order_uncertain',
        uncertain: true,
      );
    }
  }

  @override
  Future<CustomerOrder> cancelOrder(String id) async {
    final result = decodeApiOrder(
      await _api.object(
        'POST',
        '/me/orders/${apiPath(id)}/cancel',
        authenticated: true,
      ),
    );
    if (result.id != id || result.status != OrderStatus.canceled) {
      throw const ApiFailure('تعذّر تأكيد الإلغاء. راجع حالة الطلب.');
    }
    return result;
  }

  @override
  Future<void> saveRating(int number, KitchenReview review) async =>
      throw const ApiFailure('إرسال التقييمات غير متاح حالياً.');
  @override
  Future<void> saveReport(int number, String report) async =>
      throw const ApiFailure('إرسال البلاغات غير متاح حالياً.');
}

String _requestId() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
