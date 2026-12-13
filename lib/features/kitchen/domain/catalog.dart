import 'kitchen_details.dart';

enum CatalogView { kitchens, dishes, cooks }

enum FoodCategory {
  daily('daily', 'طبخات'),
  appetizers('appetizers', 'مقبلات'),
  bakery('bakery', 'معجنات'),
  sweets('sweets', 'حلويات'),
  pantry('pantry', 'مونة');

  const FoodCategory(this.id, this.label);
  final String id;
  final String label;

  static FoodCategory? fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    return null;
  }
}

typedef CatalogDish = ({KitchenSummary kitchen, KitchenDish dish});

Map<String, String> kitchenMenuCategories(Iterable<KitchenDish> dishes) {
  final categories = <String, String>{};
  for (final dish in dishes) {
    final id = dish.categoryId?.trim();
    if (id == null || id.isEmpty) continue;
    final label = dish.categoryLabel?.trim();
    final name = label == null || label.isEmpty
        ? FoodCategory.fromId(id)?.label
        : label;
    if (name != null) categories.putIfAbsent(id, () => name);
  }
  return categories;
}

class CatalogResults {
  CatalogResults(
    Iterable<KitchenSummary> source, {
    String query = '',
    FoodCategory? category,
    bool readyOnly = false,
    bool featuredOnly = false,
  }) {
    final search = _normalize(query);
    for (final kitchen in source) {
      if (readyOnly && !kitchen.availableNow) continue;
      final kitchenMatches = _normalize(
        '${kitchen.title} ${kitchen.chefName} ${kitchen.address} ${kitchen.cuisines.join(' ')}',
      ).contains(search);
      var hasMatchingDish = false;
      for (final dish in kitchen.dishes) {
        if (category != null &&
            dish.categoryId != category.id &&
            _normalize(dish.categoryLabel ?? '') != _normalize(category.label))
          continue;
        if (!kitchenMatches &&
            !_normalize(
              '${dish.title} ${dish.description} ${dish.categoryLabel ?? ''}',
            ).contains(search)) {
          continue;
        }
        hasMatchingDish = true;
        if (!featuredOnly || dish.featured) {
          dishes.add((kitchen: kitchen, dish: dish));
        }
      }
      if (hasMatchingDish || (category == null && kitchenMatches)) {
        kitchens.add(kitchen);
      }
    }
  }

  final kitchens = <KitchenSummary>[];
  final dishes = <CatalogDish>[];

  static final _marks = RegExp(r'[\u0640\u064B-\u065F\u0670]');
  static final _alefs = RegExp(r'[أإآٱ]');
  static final _spaces = RegExp(r'\s+');

  static String _normalize(String input) => input
      .replaceAll(_marks, '')
      .replaceAll(_alefs, 'ا')
      .replaceAll(_spaces, ' ')
      .toLowerCase()
      .trim();
}
