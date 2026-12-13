part of 'management_api.dart';

const ApiObject previewCity = {
  'public_id': 'preview-damascus',
  'name_ar': 'دمشق',
};

typedef _PreviewKitchen = ({
  ApiObject? kitchen,
  Map<String, ApiObject> dishes,
  int nextDish,
});

class PreviewManagementApi implements ManagementApi {
  PreviewManagementApi(this._orders);

  final PreviewOrdersRepository _orders;
  static const _unavailable = ApiFailure(
    'هالإجراء متاح بالنسخة المتصلة بالخادم.',
  );
  static const _cuisines = <ApiObject>[
    {'public_id': 'home-cooking', 'name_ar': 'طبخ بيتي'},
    {'public_id': 'damascene', 'name_ar': 'مطبخ شامي'},
  ];
  final _categories = <ApiObject>[
    for (final category in FoodCategory.values)
      {'public_id': category.id, 'name_ar': category.label},
  ];
  final _store = PreviewStateStore<_PreviewKitchen>(
    key: 'min-al-bayt.preview-kitchen.v1',
    empty: (kitchen: null, dishes: const {}, nextDish: 1),
    decode: (json) => (
      kitchen: json['kitchen'] == null ? null : apiObject(json['kitchen']),
      dishes: Map.unmodifiable(
        apiObject(
          json['dishes'],
        ).map((id, row) => MapEntry(id, apiObject(row))),
      ),
      nextDish: json['nextDish'] as int,
    ),
    encode: (state) => {
      'kitchen': state.kitchen,
      'dishes': state.dishes,
      'nextDish': state.nextDish,
    },
  );

  @override
  Future<List<ApiObject>> rows(ManagementList list, String? status) async =>
      switch (list) {
        ManagementList.categories => List.unmodifiable(_categories),
        ManagementList.cuisines => _cuisines,
        ManagementList.dishes => List.unmodifiable(
          (await _store.read()).dishes.values,
        ),
        ManagementList.orders => await _kitchenOrders(),
        ManagementList.applications => throw _unavailable,
      };

  @override
  Future<ApiObject?> ownKitchen() async {
    final kitchen = await _activeKitchen(await _store.read());
    return kitchen == null ? null : (Map.of(kitchen)..remove('_cook_verifier'));
  }

  Future<ApiObject?> _activeKitchen(_PreviewKitchen state) async {
    final kitchen = state.kitchen;
    if (kitchen == null || await _orders.isKitchenRetired(apiId(kitchen))) {
      return null;
    }
    return kitchen;
  }

  Future<List<ApiObject>> _kitchenOrders() async {
    final kitchen = await ownKitchen();
    if (kitchen == null) return const [];
    final id = apiId(kitchen);
    return [
      for (final order in (await _orders.loadHistory()).orders)
        if (order.kitchenId == id) _orderRow(order),
    ];
  }

  String _randomId(int bytes) {
    final random = Random.secure();
    return base64UrlEncode(List.generate(bytes, (_) => random.nextInt(256)));
  }

  @override
  Future<void> saveKitchen(ApiObject fields, {required bool existing}) =>
      _store.update((state) async {
        final kitchen = await _activeKitchen(state);
        if (existing != (kitchen != null))
          throw const ApiFailure('تغيّرت بيانات المطبخ. حدّث الصفحة.');
        final ownerPhone = kitchen == null
            ? previewKitchenPhone(fields['contact_phone'])
            : previewKitchenOwnerPhone(kitchen);
        if (kitchen == null && ownerPhone == null) {
          throw const ApiFailure('أدخل رقم تواصل صالح للمطبخ.');
        }
        return (
          (
            kitchen: Map<String, dynamic>.unmodifiable({
              ...?kitchen,
              ...fields,
              'public_id': kitchen == null
                  ? '$previewKitchenId-${_randomId(12)}'
                  : apiId(kitchen),
              'owner_phone': ownerPhone,
              'status': kitchen?['status'] ?? 'pending',
              'city': previewCity,
              'is_open_now': kitchen?['is_open_now'] ?? true,
            }),
            dishes: kitchen == null
                ? const <String, ApiObject>{}
                : state.dishes,
            nextDish: state.nextDish,
          ),
          null,
        );
      });

  Future<void> linkLegacyKitchen({
    required String kitchenId,
    required String phone,
    required String? cookSession,
  }) => _store.update((state) async {
    final kitchen = await _activeKitchen(state);
    if (kitchen == null ||
        apiId(kitchen) != kitchenId ||
        !canLinkPreviewKitchen(kitchen, phone, cookSession)) {
      throw const ApiFailure('ما فيك تربط هالمطبخ بهالرقم.');
    }
    return (
      (
        kitchen: Map<String, dynamic>.unmodifiable({
          ...kitchen,
          'owner_phone': previewKitchenPhone(phone),
        }),
        dishes: state.dishes,
        nextDish: state.nextDish,
      ),
      null,
    );
  });

  Future<void> deleteOwnedKitchen({
    required String kitchenId,
    required String phone,
  }) => _store.update((state) async {
    final kitchen = state.kitchen;
    if (kitchen == null) return (state, null);
    if (apiId(kitchen) != kitchenId || !ownsPreviewKitchen(kitchen, phone)) {
      throw const ApiFailure('حذف المطبخ متاح لصاحب رقم التواصل المسجّل.');
    }
    await _orders.retireKitchen(kitchenId);
    return (
      (
        kitchen: null,
        dishes: const <String, ApiObject>{},
        nextDish: state.nextDish,
      ),
      null,
    );
  });

  Future<void> issueCookLogin(
    String email,
    String password, {
    String? kitchenId,
  }) => _store.update((state) async {
    final kitchen = await _activeKitchen(state);
    if (kitchen == null || (kitchenId != null && apiId(kitchen) != kitchenId)) {
      throw const ApiFailure('تغيّر طلب فتح المطبخ. حدّث القائمة.');
    }
    final normalizedEmail = email.trim().toLowerCase();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(normalizedEmail)) {
      throw const ApiFailure('أدخل إيميل صالح.');
    }
    if (password.length < 8) {
      throw const ApiFailure('كلمة السر لازم تكون 8 أحرف على الأقل.');
    }
    final version = _randomId(24);
    return (
      (
        kitchen: Map<String, dynamic>.unmodifiable({
          ...kitchen,
          'status': 'approved',
          'cook_email': normalizedEmail,
          'cook_login_version': version,
          '_cook_verifier': _demoPasswordVerifier(version, password),
        }),
        dishes: state.dishes,
        nextDish: state.nextDish,
      ),
      null,
    );
  });

  Future<String> authenticateCook(String email, String password) async {
    final kitchen = await _activeKitchen(await _store.read());
    final version = apiText(kitchen?['cook_login_version']);
    if (kitchen?['status'] != 'approved' ||
        email.trim().toLowerCase() != kitchen?['cook_email'] ||
        version.isEmpty ||
        _demoPasswordVerifier(version, password) !=
            kitchen?['_cook_verifier']) {
      throw const ApiFailure(
        'تأكد من الإيميل وكلمة السر اللي عطتك ياها الإدارة.',
      );
    }
    return version;
  }

  String _demoPasswordVerifier(String salt, String password) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  @override
  Future<void> setKitchenOpen(bool open) => _store.update((state) {
    final kitchen = state.kitchen;
    if (kitchen == null) throw const ApiFailure('أنشئ مطبخك أولاً.');
    return (
      (
        kitchen: Map<String, dynamic>.unmodifiable({
          ...kitchen,
          'is_open_now': open,
        }),
        dishes: state.dishes,
        nextDish: state.nextDish,
      ),
      null,
    );
  });

  @override
  Future<void> saveCuisines(Set<String> ids) => _store.update((state) {
    if (state.kitchen == null) throw _unavailable;
    return (
      (
        kitchen: Map<String, dynamic>.unmodifiable({
          ...state.kitchen!,
          'cuisines': _cuisines
              .where((cuisine) => ids.contains(apiId(cuisine)))
              .toList(),
        }),
        dishes: state.dishes,
        nextDish: state.nextDish,
      ),
      null,
    );
  });

  @override
  Future<void> saveDish(String id, ApiObject fields) => _store.update((state) {
    if (state.kitchen == null) throw _unavailable;
    if (id.isNotEmpty && !state.dishes.containsKey(id))
      throw const ApiFailure('الطبق مو موجود.');
    final dishId = id.isEmpty ? 'preview-dish-${state.nextDish}' : id;
    final dish = <String, dynamic>{
      ...fields,
      'public_id': dishId,
      'category': _categories
          .where((category) => apiId(category) == fields['category_id'])
          .firstOrNull,
    };
    return (
      (
        kitchen: state.kitchen,
        dishes: Map<String, ApiObject>.unmodifiable({
          ...state.dishes,
          dishId: dish,
        }),
        nextDish: id.isEmpty ? state.nextDish + 1 : state.nextDish,
      ),
      null,
    );
  });

  @override
  Future<void> deleteDish(String id) => _store.update(
    (state) => (
      (
        kitchen: state.kitchen,
        dishes: Map<String, ApiObject>.unmodifiable(
          {...state.dishes}..remove(id),
        ),
        nextDish: state.nextDish,
      ),
      null,
    ),
  );

  Future<KitchenDetails?> menu({String? kitchenId}) async {
    final state = await _store.read();
    final kitchen = await _activeKitchen(state);
    if (kitchen == null || kitchen['status'] != 'approved') return null;
    final id = apiId(kitchen);
    if (kitchenId != null && id != kitchenId) return null;
    final area = apiText(kitchen['area_name_ar']);
    final areaDetails = apiText(kitchen['area_description_ar']);
    final city = apiText(previewCity['name_ar']);
    return KitchenDetails(
      id: id,
      title: apiText(kitchen['name_ar']),
      address: [
        city,
        area,
        areaDetails,
      ].where((part) => part.isNotEmpty).join(' · '),
      description: apiText(kitchen['bio_ar']),
      chefBio: apiText(kitchen['chef_bio_ar']),
      publicLocation: publicKitchenLocationFromRow(kitchen),
      workingHours: parseKitchenHours(
        kitchen['opens_at_minute'],
        kitchen['closes_at_minute'],
      ),
      preparationMinutes: kitchen['average_prep_minutes'] as int?,
      cover: apiText(kitchen['cover']),
      portrait: apiText(kitchen['portrait']),
      verified: false,
      availableNow: kitchen['is_open_now'] != false,
      preorderAvailable: await _orders.hasPreorderWindows(id),
      rating: 0,
      reviewCount: 0,
      deliveryMinMinutes: 0,
      deliveryMaxMinutes: 0,
      deliveryFee: 0,
      distanceKm: 0,
      isLiveMenu: true,
      dishes: List.unmodifiable([
        for (final dish in state.dishes.values)
          if (dish['is_active'] == true)
            KitchenDish(
              id: apiId(dish),
              title: apiText(dish['name_ar']),
              description: apiText(dish['description_ar']),
              photo: apiText(dish['photo']),
              price: apiMoney(dish['price']),
              categoryId: dish['category_id'] as String?,
              prepMinutes: dish['prep_minutes'] as int?,
            ),
      ]),
    );
  }

  ApiObject _orderRow(CustomerOrder order) => {
    'public_id': order.id,
    'order_number': order.label,
    'placed_at': order.createdAt.toIso8601String(),
    if (order.basket.timing == OrderTiming.scheduled) ...{
      'scheduled_start': order.basket.scheduledFor?.toIso8601String(),
      'scheduled_end': order.basket.scheduledUntil?.toIso8601String(),
    },
    'kitchen_name': order.kitchenName,
    'status': switch (order.status) {
      OrderStatus.pending => 'placed',
      OrderStatus.confirmed => 'accepted',
      OrderStatus.ready => 'ready_for_pickup',
      OrderStatus.onTheWay => 'picked_up',
      _ => order.status.name,
    },
    'items': [
      for (final line in order.basket.lines.values)
        {
          'name_ar': line.dish.title,
          'quantity': line.quantity,
          'notes': line.note,
        },
    ],
    'customer_notes': order.basket.deliveryNote,
    'total': order.total,
    'prep_minutes': order.confirmedPrepMinutes ?? order.basket.prepMinutes,
  };

  @override
  Future<void> moveOrder(String id, String action, {ApiObject? fields}) =>
      _orders.changeStatus(id, switch ((action, fields?['status'])) {
        ('accept', _) => OrderStatus.confirmed,
        ('reject', _) => OrderStatus.rejected,
        ('status', 'preparing') => OrderStatus.preparing,
        ('status', 'ready_for_pickup') => OrderStatus.ready,
        ('status', 'picked_up') => OrderStatus.onTheWay,
        ('status', 'delivered') => OrderStatus.delivered,
        _ => throw _unavailable,
      }, prepMinutes: fields?['prep_minutes'] as int?);

  @override
  Future<void> reviewKitchen(
    String id, {
    required bool approve,
    String? notes,
  }) async => throw _unavailable;

  @override
  Future<ApiObject> changeRole(
    String userId,
    String role, {
    required bool grant,
  }) async => throw _unavailable;

  @override
  Future<void> saveTaxonomy(
    ManagementList list,
    String id,
    ApiObject fields,
  ) async => throw _unavailable;
}
