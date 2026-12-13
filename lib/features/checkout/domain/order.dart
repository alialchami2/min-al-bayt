import 'dart:math' as math;

import '../../../core/location/geo_point.dart';
import '../../kitchen/domain/kitchen_details.dart';

enum OrderTiming { now, scheduled }

enum OrderStatus {
  pending,
  confirmed,
  preparing,
  ready,
  onTheWay,
  delivered,
  canceled,
  rejected,
  failed;

  bool get isActive => this != delivered && !isStopped;
  bool get isStopped => this == canceled || this == rejected || this == failed;
}

enum CheckoutIssue { signIn, empty, unavailable, address, schedule, submitting }

class DeliveryAddress {
  const DeliveryAddress({
    required this.label,
    required this.area,
    required this.building,
    this.publicId,
    this.location,
    this.cityId,
    this.cityName = '',
  });

  static const pinOnlyArea = 'الموقع المحدد على الخريطة';
  static const sample = DeliveryAddress(
    label: 'عنوان تجريبي',
    area: 'دمشق، المزة',
    building: 'عنوان للمعاينة',
  );

  final String label;
  final String area;
  final String building;
  final String? publicId;
  final GeoPoint? location;
  final String? cityId;
  final String cityName;

  bool matchesCity(KitchenDetails kitchen) =>
      cityId == null ||
      cityId!.isEmpty ||
      kitchen.cityId == null ||
      kitchen.cityId!.isEmpty ||
      cityId == kitchen.cityId;

  bool get isComplete =>
      location != null ||
      (area.trim().isNotEmpty &&
          (publicId != null || building.trim().isNotEmpty));
}

class BasketLine {
  const BasketLine({
    required this.dish,
    required this.unitPrice,
    required this.quantity,
    this.note = '',
  });

  final KitchenDish dish;
  final int unitPrice;
  final int quantity;
  final String note;

  int get total => quantity * unitPrice;

  BasketLine copyWith({int? quantity, int? unitPrice, String? note}) =>
      BasketLine(
        dish: dish,
        unitPrice: unitPrice ?? this.unitPrice,
        quantity: quantity ?? this.quantity,
        note: note ?? this.note,
      );
}

class BasketDraft {
  const BasketDraft({
    this.lines = const {},
    this.kitchenName,
    this.timing,
    this.scheduledFor,
    this.scheduledUntil,
    this.address,
    this.deliveryNote = '',
    this.promoApplied = false,
  });

  static const promoCode = 'BEIT10';
  static const promoAmount = 5000;

  final Map<String, BasketLine> lines;
  final String? kitchenName;
  final OrderTiming? timing;
  final DateTime? scheduledFor;
  final DateTime? scheduledUntil;
  final DeliveryAddress? address;
  final String deliveryNote;
  final bool promoApplied;

  int quantityOf(String dishId) => lines[dishId]?.quantity ?? 0;
  int get itemCount => lines.values.fold(0, (sum, line) => sum + line.quantity);
  int get subtotal => lines.values.fold(0, (sum, line) => sum + line.total);
  int? get prepMinutes {
    if (lines.isEmpty ||
        lines.values.any((line) => line.dish.prepMinutes == null))
      return null;
    return lines.values.fold<int>(
      0,
      (longest, line) => math.max(longest, line.dish.prepMinutes!),
    );
  }

  int get discount => promoApplied ? math.min(subtotal, promoAmount) : 0;
  int deliveryFee(KitchenDetails kitchen) =>
      lines.isEmpty ? 0 : kitchen.deliveryFee;
  int total(KitchenDetails kitchen) =>
      subtotal - discount + deliveryFee(kitchen);

  OrderTiming effectiveTiming(KitchenDetails kitchen) =>
      timing ??
      (kitchen.isLiveMenu || kitchen.availableNow
          ? OrderTiming.now
          : OrderTiming.scheduled);

  CheckoutIssue? issueFor(KitchenDetails kitchen, DateTime now) {
    if (lines.isEmpty) return CheckoutIssue.empty;
    final mode = effectiveTiming(kitchen);
    if (mode == OrderTiming.now
        ? !kitchen.isLiveMenu && !kitchen.availableNow
        : !kitchen.preorderAvailable) {
      return CheckoutIssue.unavailable;
    }
    if (mode == OrderTiming.scheduled &&
        !(scheduledFor?.isAfter(now) ?? false)) {
      return CheckoutIssue.schedule;
    }
    if (!(address?.isComplete ?? false)) return CheckoutIssue.address;
    return null;
  }

  BasketDraft copyWith({
    Map<String, BasketLine>? lines,
    String? kitchenName,
    OrderTiming? timing,
    DateTime? scheduledFor,
    DateTime? scheduledUntil,
    DeliveryAddress? address,
    bool clearAddress = false,
    String? deliveryNote,
    bool? promoApplied,
  }) => BasketDraft(
    lines: lines ?? this.lines,
    kitchenName: kitchenName ?? this.kitchenName,
    timing: timing ?? this.timing,
    scheduledFor: scheduledFor ?? this.scheduledFor,
    scheduledUntil: scheduledFor == null ? this.scheduledUntil : scheduledUntil,
    address: clearAddress ? null : address ?? this.address,
    deliveryNote: deliveryNote ?? this.deliveryNote,
    promoApplied: promoApplied ?? this.promoApplied,
  );
}

class CustomerOrder {
  const CustomerOrder({
    required this.number,
    required this.kitchenId,
    required this.kitchenName,
    required this.kitchenAddress,
    required this.createdAt,
    required this.basket,
    required this.deliveryFee,
    required this.status,
    this.kitchenPortrait,
    this.kitchenVerified = false,
    this.estimatedArrival,
    this.estimatedReadyAt,
    this.confirmedPrepMinutes,
    this.milestones = const {},
    this.isPreview = false,
    this.publicId,
    this.serverNumber,
    this.serverTotal,
    this.serverDiscount,
  });

  final int number;
  final String kitchenId;
  final String kitchenName;
  final String kitchenAddress;
  final DateTime createdAt;
  final BasketDraft basket;
  final int deliveryFee;
  final OrderStatus status;
  final String? kitchenPortrait;
  final bool kitchenVerified;
  final DateTime? estimatedArrival;
  final DateTime? estimatedReadyAt;
  final int? confirmedPrepMinutes;
  final Map<OrderStatus, DateTime> milestones;
  final bool isPreview;
  final String? publicId;
  final String? serverNumber;
  final int? serverTotal;
  final int? serverDiscount;

  String get id => publicId ?? '$number';
  String get label => serverNumber ?? '$number';
  int get discount => serverDiscount ?? basket.discount;
  int get total => serverTotal ?? basket.subtotal - discount + deliveryFee;

  bool get canCancel =>
      status == OrderStatus.pending ||
      (publicId == null && status == OrderStatus.confirmed);

  CustomerOrder withStatus(
    OrderStatus status, {
    Map<OrderStatus, DateTime>? milestones,
    DateTime? estimatedReadyAt,
    int? confirmedPrepMinutes,
  }) => CustomerOrder(
    number: number,
    kitchenId: kitchenId,
    kitchenName: kitchenName,
    kitchenAddress: kitchenAddress,
    createdAt: createdAt,
    basket: basket,
    deliveryFee: deliveryFee,
    status: status,
    kitchenPortrait: kitchenPortrait,
    kitchenVerified: kitchenVerified,
    estimatedArrival: estimatedArrival,
    estimatedReadyAt: estimatedReadyAt ?? this.estimatedReadyAt,
    confirmedPrepMinutes: confirmedPrepMinutes ?? this.confirmedPrepMinutes,
    milestones: milestones ?? this.milestones,
    isPreview: isPreview,
    publicId: publicId,
    serverNumber: serverNumber,
    serverTotal: serverTotal,
    serverDiscount: serverDiscount,
  );
}

class OrderHistory {
  const OrderHistory({
    this.orders = const [],
    this.ratings = const {},
    this.reports = const {},
    this.liveUnavailable = false,
  });

  final List<CustomerOrder> orders;
  final Map<int, KitchenReview> ratings;
  final Map<int, String> reports;
  final bool liveUnavailable;

  OrderHistory copyWith({
    List<CustomerOrder>? orders,
    Map<int, KitchenReview>? ratings,
    Map<int, String>? reports,
    bool? liveUnavailable,
  }) => OrderHistory(
    orders: orders ?? this.orders,
    ratings: ratings ?? this.ratings,
    reports: reports ?? this.reports,
    liveUnavailable: liveUnavailable ?? this.liveUnavailable,
  );
}

abstract interface class OrdersRepository {
  Future<OrderHistory> loadHistory();

  Future<CustomerOrder> placeOrder(KitchenDetails kitchen, BasketDraft basket);

  Future<CustomerOrder?> cancelOrder(String id);

  Future<void> saveRating(int number, KitchenReview review);

  Future<void> saveReport(int number, String report);
}
