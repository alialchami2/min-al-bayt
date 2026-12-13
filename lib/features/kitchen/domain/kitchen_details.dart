import '../../../core/location/geo_point.dart';

typedef KitchenHours = ({int opensAt, int closesAt});

KitchenHours? parseKitchenHours(Object? opens, Object? closes) {
  final opensAt = int.tryParse('$opens');
  final closesAt = int.tryParse('$closes');
  if (opensAt == null ||
      closesAt == null ||
      opensAt < 0 ||
      closesAt < 0 ||
      opensAt >= 1440 ||
      closesAt >= 1440 ||
      opensAt == closesAt) {
    return null;
  }
  return (opensAt: opensAt, closesAt: closesAt);
}

class KitchenDetails {
  const KitchenDetails({
    required this.id,
    required this.title,
    required this.address,
    required this.cover,
    required this.portrait,
    required this.verified,
    required this.availableNow,
    required this.preorderAvailable,
    required this.rating,
    required this.reviewCount,
    required this.deliveryMinMinutes,
    required this.deliveryMaxMinutes,
    required this.deliveryFee,
    required this.distanceKm,
    required this.dishes,
    this.description = '',
    this.chefBio = '',
    this.cookName = '',
    this.cuisines = const [],
    this.publicLocation,
    this.cityId,
    this.workingHours,
    this.preparationMinutes,
    this.about,
    this.reviews = const [],
    this.viewerReviewContext,
    this.isLiveMenu = false,
    this.isSample = false,
  });

  final String id;
  final String title;
  final String address;
  final String cover;
  final String portrait;
  final bool verified;
  final bool availableNow;
  final bool preorderAvailable;
  final double rating;
  final int reviewCount;
  final int deliveryMinMinutes;
  final int deliveryMaxMinutes;
  final int deliveryFee;
  final double distanceKm;
  final List<KitchenDish> dishes;
  final String description;
  final String chefBio;
  final String cookName;
  final List<String> cuisines;
  // Live kitchens may receive orders while closed. Only acceptance needs opening.
  bool get acceptsOrders => isLiveMenu || availableNow || preorderAvailable;
  final GeoPoint? publicLocation;
  final String? cityId;
  final KitchenHours? workingHours;
  final int? preparationMinutes;

  int? get averagePreparationMinutes {
    final estimate = preparationMinutes;
    if (estimate != null && estimate > 0) return estimate;
    var total = 0;
    var count = 0;
    for (final dish in dishes) {
      final minutes = dish.prepMinutes;
      if (minutes == null || minutes < 0) continue;
      total += minutes;
      count++;
    }
    return count == 0 ? null : (total / count).round();
  }

  String? get deliveryTimeLabel {
    if (deliveryMaxMinutes <= 0) return null;
    if (deliveryMinMinutes <= 0 || deliveryMinMinutes >= deliveryMaxMinutes) {
      return 'حوالي $deliveryMaxMinutes دقيقة';
    }
    return '\u2066$deliveryMinMinutes–$deliveryMaxMinutes\u2069 دقيقة';
  }

  final KitchenAbout? about;
  final List<KitchenReview> reviews;
  final KitchenReviewContext? viewerReviewContext;
  final bool isLiveMenu;
  final bool isSample;
}

class KitchenAbout {
  const KitchenAbout({
    required this.chefName,
    required this.headline,
    required this.description,
    required this.ingredientsNote,
    required this.preparationNote,
    required this.standards,
    required this.standardsLabel,
    required this.workingHours,
    required this.largeOrderNotice,
  });

  final String chefName;
  final String headline;
  final String description;
  final String ingredientsNote;
  final String preparationNote;
  final String standards;
  final String standardsLabel;
  final String workingHours;
  final String largeOrderNotice;

  bool get hasContent =>
      headline.isNotEmpty ||
      description.isNotEmpty ||
      ingredientsNote.isNotEmpty ||
      preparationNote.isNotEmpty ||
      standards.isNotEmpty ||
      largeOrderNotice.isNotEmpty;
}

class KitchenDish {
  const KitchenDish({
    required this.id,
    required this.title,
    required this.description,
    required this.photo,
    this.price,
    this.featured = false,
    this.categoryId,
    this.categoryLabel,
    this.prepMinutes,
  });

  final String id;
  final String title;
  final String description;
  final String photo;
  final int? price;
  final bool featured;
  final String? categoryId;
  final String? categoryLabel;
  final int? prepMinutes;
}

abstract interface class KitchenDetailsRepository {
  Future<KitchenDetails> getDetails(String kitchenId);
}

class KitchenSummary {
  const KitchenSummary({
    required this.id,
    required this.title,
    required this.address,
    required this.cover,
    required this.availableNow,
    required this.preorderAvailable,
    this.portrait = '',
    this.chefName = '',
    this.cuisines = const [],
    this.isLiveMenu = false,
    this.menuUnavailable = false,
    this.dishes = const [],
    this.promotionLabel,
    this.isSample = false,
  });

  factory KitchenSummary.fromDetails(
    KitchenDetails kitchen, {
    bool menuUnavailable = false,
  }) => KitchenSummary(
    id: kitchen.id,
    title: kitchen.title,
    address: kitchen.address,
    cover: kitchen.cover,
    portrait: kitchen.portrait,
    chefName: kitchen.about?.chefName.trim() ?? kitchen.cookName,
    cuisines: kitchen.cuisines,
    isLiveMenu: kitchen.isLiveMenu,
    menuUnavailable: menuUnavailable,
    availableNow: kitchen.availableNow,
    preorderAvailable: kitchen.preorderAvailable,
    dishes: kitchen.dishes,
    isSample: kitchen.isSample,
  );

  final String id;
  final String title;
  final String address;
  final String cover;
  final String portrait;
  final String chefName;
  final bool availableNow;
  final bool preorderAvailable;
  final List<KitchenDish> dishes;
  final String? promotionLabel;
  final bool isSample;

  final List<String> cuisines;
  final bool isLiveMenu;
  final bool menuUnavailable;
  bool get acceptsOrders => isLiveMenu || availableNow || preorderAvailable;
}

abstract interface class KitchenCatalogRepository {
  Future<List<KitchenSummary>> listKitchens();
}

class KitchenReview {
  const KitchenReview({
    required this.stars,
    this.comment = '',
    this.guestName = '',
    this.context,
  });

  static const maxCommentLength = 500;
  static const maxGuestNameLength = 80;

  final int stars;
  final String comment;
  final String guestName;
  final KitchenReviewContext? context;
}

class KitchenReviewContext {
  const KitchenReviewContext({this.authorName, this.order});

  final String? authorName;
  final KitchenReviewOrder? order;
}

class KitchenReviewOrder {
  const KitchenReviewOrder({required this.dishes, this.orderedAt});

  final List<String> dishes;
  final DateTime? orderedAt;
}

class KitchenNotFound implements Exception {
  const KitchenNotFound();
}
