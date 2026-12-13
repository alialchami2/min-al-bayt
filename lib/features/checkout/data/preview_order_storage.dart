part of 'preview_orders_repository.dart';

_PreviewOrdersState _decodeState(ApiObject json) => (
  history: _decodeHistory(json),
  retiredKitchenIds: Set<String>.from(
    json['retiredKitchenIds'] as List? ?? const [],
  ),
  schedules: {
    for (final entry in apiObject(
      json['preorderSchedules'] ?? const <String, dynamic>{},
    ).entries)
      entry.key: [
        for (final row in apiRows(entry.value))
          PreorderWindow(
            start: DateTime.parse(apiText(row['start'])).toLocal(),
            end: DateTime.parse(apiText(row['end'])).toLocal(),
            capacity: row['capacity'] as int,
            enabled: row['enabled'] == true,
          ),
      ],
  },
);

Map<String, Object?> _encodeState(_PreviewOrdersState state) => {
  ..._encodeHistory(state.history),
  'retiredKitchenIds': state.retiredKitchenIds.toList(),
  'preorderSchedules': {
    for (final entry in state.schedules.entries)
      entry.key: [
        for (final window in entry.value)
          {
            'start': window.start.toUtc().toIso8601String(),
            'end': window.end.toUtc().toIso8601String(),
            'capacity': window.capacity,
            'enabled': window.enabled,
          },
      ],
  },
};

Map<String, Object?> _encodeHistory(OrderHistory history) => {
  'orders': history.orders.map(_encodeOrder).toList(),
  'ratings': {
    for (final entry in history.ratings.entries)
      '${entry.key}': _encodeReview(entry.value),
  },
  'reports': {
    for (final entry in history.reports.entries) '${entry.key}': entry.value,
  },
};

OrderHistory _decodeHistory(ApiObject json) => OrderHistory(
  orders: List.unmodifiable(apiRows(json['orders']).map(_decodeOrder)),
  ratings: Map.unmodifiable(
    apiObject(
      json['ratings'],
    ).map((id, row) => MapEntry(int.parse(id), _decodeReview(apiObject(row)))),
  ),
  reports: Map.unmodifiable(
    apiObject(
      json['reports'],
    ).map((id, value) => MapEntry(int.parse(id), apiText(value))),
  ),
);

Map<String, Object?> _encodeOrder(CustomerOrder order) => {
  'number': order.number,
  'kitchenId': order.kitchenId,
  'kitchenName': order.kitchenName,
  'kitchenAddress': order.kitchenAddress,
  'kitchenPortrait': order.kitchenPortrait,
  'kitchenVerified': order.kitchenVerified,
  'createdAt': order.createdAt.toIso8601String(),
  'deliveryFee': order.deliveryFee,
  'status': order.status.name,
  'estimatedReadyAt': order.estimatedReadyAt?.toIso8601String(),
  'confirmedPrepMinutes': order.confirmedPrepMinutes,
  'milestones': order.milestones.map(
    (status, date) => MapEntry(status.name, date.toIso8601String()),
  ),
  'timing': order.basket.timing?.name,
  'scheduledFor': order.basket.scheduledFor?.toUtc().toIso8601String(),
  'scheduledUntil': order.basket.scheduledUntil?.toUtc().toIso8601String(),
  'deliveryNote': order.basket.deliveryNote,
  'promoApplied': order.basket.promoApplied,
  if (order.basket.address case final address?)
    'address': {
      'label': address.label,
      'area': address.area,
      'building': address.building,
      if (address.location case final location?) ...{
        'latitude': location.latitude,
        'longitude': location.longitude,
      },
    },
  'lines': [
    for (final line in order.basket.lines.values)
      {
        'dishId': line.dish.id,
        'title': line.dish.title,
        'description': line.dish.description,
        'photo': line.dish.photo.startsWith('assets/') ? line.dish.photo : '',
        'prepMinutes': line.dish.prepMinutes,
        'unitPrice': line.unitPrice,
        'quantity': line.quantity,
        'note': line.note,
      },
  ],
};

CustomerOrder _decodeOrder(ApiObject json) {
  final kitchenName = apiText(json['kitchenName']);
  final address = json['address'] == null ? null : apiObject(json['address']);
  return CustomerOrder(
    number: apiMoney(json['number']),
    kitchenId: apiText(json['kitchenId']),
    kitchenName: kitchenName,
    kitchenAddress: apiText(json['kitchenAddress']),
    kitchenPortrait: json['kitchenPortrait'] as String?,
    kitchenVerified: json['kitchenVerified'] == true,
    createdAt: DateTime.parse(apiText(json['createdAt'])),
    deliveryFee: apiMoney(json['deliveryFee']),
    status: OrderStatus.values.byName(apiText(json['status'])),
    estimatedReadyAt: _storedTime(json['estimatedReadyAt']),
    confirmedPrepMinutes: json['confirmedPrepMinutes'] as int?,
    milestones: Map.unmodifiable(
      apiObject(json['milestones']).map(
        (name, date) => MapEntry(
          OrderStatus.values.byName(name),
          DateTime.parse(apiText(date)),
        ),
      ),
    ),
    isPreview: true,
    basket: BasketDraft(
      kitchenName: kitchenName,
      timing: json['timing'] == null
          ? null
          : OrderTiming.values.byName(apiText(json['timing'])),
      scheduledFor: _storedTime(json['scheduledFor'])?.toLocal(),
      scheduledUntil: _storedTime(json['scheduledUntil'])?.toLocal(),
      deliveryNote: apiText(json['deliveryNote']),
      promoApplied: json['promoApplied'] == true,
      address: address == null
          ? null
          : DeliveryAddress(
              label: apiText(address['label']),
              area: apiText(address['area']),
              building: apiText(address['building']),
              location: parseGeoPoint(
                address['latitude'],
                address['longitude'],
              ),
            ),
      lines: Map.unmodifiable({
        for (final line in apiRows(json['lines']))
          apiText(line['dishId']): BasketLine(
            dish: KitchenDish(
              id: apiText(line['dishId']),
              title: apiText(line['title']),
              description: apiText(line['description']),
              photo: apiText(line['photo']),
              prepMinutes: line['prepMinutes'] as int?,
              price: apiMoney(line['unitPrice']),
            ),
            unitPrice: apiMoney(line['unitPrice']),
            quantity: apiMoney(line['quantity']),
            note: apiText(line['note']),
          ),
      }),
    ),
  );
}

Map<String, Object?> _encodeReview(KitchenReview review) => {
  'stars': review.stars,
  'comment': review.comment,
  'guestName': review.guestName,
  if (review.context case final context?)
    'context': {
      'authorName': context.authorName,
      if (context.order case final order?)
        'order': {
          'dishes': order.dishes,
          'orderedAt': order.orderedAt?.toIso8601String(),
        },
    },
};

KitchenReview _decodeReview(ApiObject json) {
  final context = json['context'] == null ? null : apiObject(json['context']);
  final order = context?['order'] == null ? null : apiObject(context!['order']);
  return KitchenReview(
    stars: apiMoney(json['stars']),
    comment: apiText(json['comment']),
    guestName: apiText(json['guestName']),
    context: context == null
        ? null
        : KitchenReviewContext(
            authorName: context['authorName'] as String?,
            order: order == null
                ? null
                : KitchenReviewOrder(
                    dishes: List<String>.from(order['dishes'] as List),
                    orderedAt: _storedTime(order['orderedAt']),
                  ),
          ),
  );
}

DateTime? _storedTime(Object? value) => DateTime.tryParse(apiText(value));
