import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';

import '../../../core/location/geo_point.dart';
import '../../management/data/management_api.dart';
import '../domain/kitchen_details.dart';
import '../domain/preview_kitchen_ids.dart';
import 'preview_kitchens.dart';

export '../domain/preview_kitchen_ids.dart' show referenceKitchenId;

class DemoKitchenDetailsRepository
    implements KitchenDetailsRepository, KitchenCatalogRepository {
  const DemoKitchenDetailsRepository(this._preview);
  const DemoKitchenDetailsRepository.samples() : _preview = null;

  final PreviewManagementApi? _preview;

  @override
  Future<KitchenDetails> getDetails(String kitchenId) async {
    if (kitchenId != referenceKitchenId) {
      for (final example in bundledKitchens(isSample: _preview == null)) {
        if (example.id == kitchenId) return example;
      }
      final menu = await _preview?.menu(kitchenId: kitchenId);
      if (menu != null) return menu;
      throw const KitchenNotFound();
    }
    final raw = await rootBundle.loadString('assets/kitchen/details.json');
    return _decodeDetails(
      jsonDecode(raw) as Map<String, dynamic>,
      isSample: _preview == null,
    );
  }

  @override
  Future<List<KitchenSummary>> listKitchens() async => List.unmodifiable([
    KitchenSummary.fromDetails(await getDetails(referenceKitchenId)),
    ...bundledKitchens(
      isSample: _preview == null,
    ).map(KitchenSummary.fromDetails),
    if (await _preview?.menu() case final menu?)
      KitchenSummary.fromDetails(menu),
  ]);
}

class DioKitchenDetailsRepository implements KitchenDetailsRepository {
  const DioKitchenDetailsRepository(this._client, this._pathTemplate);

  final Dio _client;
  final String _pathTemplate;

  @override
  Future<KitchenDetails> getDetails(String kitchenId) async {
    final path = _pathTemplate.replaceAll(
      '{id}',
      Uri.encodeComponent(kitchenId),
    );
    try {
      final response = await _client.get<Map<String, dynamic>>(path);
      final payload = response.data;
      if (payload == null) throw const FormatException('Missing kitchen data');
      return _decodeDetails(payload);
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) throw const KitchenNotFound();
      rethrow;
    }
  }
}

class DioKitchenCatalog implements KitchenCatalogRepository {
  const DioKitchenCatalog(this._client, this._path);

  final Dio _client;
  final String _path;

  @override
  Future<List<KitchenSummary>> listKitchens() async {
    final response = await _client.get<List<dynamic>>(_path);
    final kitchens = response.data;
    if (kitchens == null)
      throw const FormatException('Missing kitchen catalog');
    return List.unmodifiable(
      kitchens.cast<Map<String, dynamic>>().map(
        (json) => KitchenSummary(
          id: json['id'] as String,
          title: json['title'] as String,
          address: json['address'] as String,
          cover: json['cover'] as String? ?? '',
          portrait: json['portrait'] as String? ?? '',
          chefName: (json['chefName'] as String?)?.trim() ?? '',
          availableNow: json['availableNow'] as bool,
          preorderAvailable: json['preorderAvailable'] as bool,
          dishes: _decodeDishes(json['dishes'] as List<dynamic>? ?? const []),
          promotionLabel: (json['promotionLabel'] as String?)?.trim(),
        ),
      ),
    );
  }
}

KitchenDetails _decodeDetails(
  Map<String, dynamic> json, {
  bool isSample = false,
}) => KitchenDetails(
  id: json['id'] as String,
  isSample: isSample,
  title: json['title'] as String,
  address: json['address'] as String,
  cover: json['cover'] as String? ?? '',
  portrait: json['portrait'] as String? ?? '',
  verified: json['verified'] as bool,
  availableNow: json['availableNow'] as bool,
  preorderAvailable: json['preorderAvailable'] as bool,
  rating: (json['rating'] as num).toDouble(),
  reviewCount: json['reviewCount'] as int,
  deliveryMinMinutes: json['deliveryMinMinutes'] as int,
  deliveryMaxMinutes: json['deliveryMaxMinutes'] as int,
  deliveryFee: json['deliveryFee'] as int,
  distanceKm: (json['distanceKm'] as num).toDouble(),
  description: json['description'] as String? ?? '',
  chefBio: json['chefBio'] as String? ?? '',
  publicLocation: parseGeoPoint(json['latitude'], json['longitude']),
  workingHours: parseKitchenHours(
    json['opensAtMinute'],
    json['closesAtMinute'],
  ),
  preparationMinutes: json['preparationMinutes'] as int?,
  about: _decodeAbout(json['about'] as Map<String, dynamic>?),
  reviews: List.unmodifiable(
    (json['reviews'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(_decodeReview),
  ),
  viewerReviewContext: _decodeReviewContext(
    json['viewerReviewContext'] as Map<String, dynamic>?,
  ),
  dishes: _decodeDishes(json['dishes'] as List<dynamic>),
);

List<KitchenDish> _decodeDishes(List<dynamic> rows) => List.unmodifiable(
  rows.cast<Map<String, dynamic>>().map(
    (dish) => KitchenDish(
      id: dish['id'] as String,
      title: dish['title'] as String,
      description: dish['description'] as String? ?? '',
      photo: dish['photo'] as String,
      price: dish['price'] as int?,
      featured: dish['featured'] as bool? ?? false,
      categoryId: dish['categoryId'] as String?,
      categoryLabel: dish['categoryLabel'] as String?,
      prepMinutes: dish['prepMinutes'] as int?,
    ),
  ),
);

KitchenAbout? _decodeAbout(Map<String, dynamic>? json) {
  if (json == null) return null;
  return KitchenAbout(
    chefName: json['chefName'] as String? ?? '',
    headline: json['headline'] as String? ?? '',
    description: json['description'] as String? ?? '',
    ingredientsNote: json['ingredientsNote'] as String? ?? '',
    preparationNote: json['preparationNote'] as String? ?? '',
    standards: json['standards'] as String? ?? '',
    standardsLabel: json['standardsLabel'] as String? ?? '',
    workingHours: json['workingHours'] as String? ?? '',
    largeOrderNotice: json['largeOrderNotice'] as String? ?? '',
  );
}

KitchenReview _decodeReview(Map<String, dynamic> json) => KitchenReview(
  stars: json['stars'] as int,
  comment: json['comment'] as String? ?? '',
  context: _decodeReviewContext(json['context'] as Map<String, dynamic>?),
);

KitchenReviewContext? _decodeReviewContext(Map<String, dynamic>? json) {
  if (json == null) return null;
  final order = json['order'] as Map<String, dynamic>?;
  final dishes = (order?['dishes'] as List<dynamic>? ?? const [])
      .whereType<String>()
      .map((dish) => dish.trim())
      .where((dish) => dish.isNotEmpty)
      .toList(growable: false);
  return KitchenReviewContext(
    authorName: (json['authorName'] as String?)?.trim(),
    order: dishes.isEmpty
        ? null
        : KitchenReviewOrder(
            dishes: List.unmodifiable(dishes),
            orderedAt: DateTime.tryParse(order?['orderedAt'] as String? ?? ''),
          ),
  );
}
