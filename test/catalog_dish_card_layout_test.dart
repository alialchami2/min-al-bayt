import 'package:damascus_food/design/app_design.dart';
import 'package:damascus_food/design/design_widgets.dart';
import 'package:damascus_food/design/dish_glyph.dart';
import 'package:damascus_food/features/kitchen/domain/kitchen_details.dart';
import 'package:damascus_food/features/kitchen/presentation/catalog_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _kitchen = KitchenSummary(
  id: 'kitchen',
  title: 'مطبخ أم أحمد الشامي',
  address: 'دمشق',
  cover: '',
  availableNow: true,
  preorderAvailable: false,
);

void main() {
  setUpAll(() async {
    final fonts = FontLoader(AppDesign.fontFamily)
      ..addFont(rootBundle.load('assets/fonts/Zain-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Zain-Bold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Zain-ExtraBold.ttf'));
    await fonts.load();
  });

  const dish = KitchenDish(
    id: 'dish',
    title: 'شاكرية باللحمة البلدية',
    description: 'السعر للوجبة كاملة مع الأرز',
    photo: 'assets/kitchen/shakriye-clean.jpg',
    price: 38000,
    featured: true,
  );
  const card = CatalogDishCard((kitchen: _kitchen, dish: dish));
  final photo = find.byType(DesignPhoto);
  final add = find.ancestor(
    of: find.byTooltip('أضف للسلة'),
    matching: find.byType(IconButton),
  );

  Future<void> pumpCard(WidgetTester tester, Widget body, {double scale = 1}) =>
      tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(fontFamily: AppDesign.fontFamily),
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(body: body),
              ),
            ),
          ),
        ),
      );

  testWidgets('home dish uses an inset photo, a dish badge and a cart footer', (
    tester,
  ) async {
    await pumpCard(tester, const SizedBox(width: 358, child: card));

    final photoBounds = tester.getRect(photo);
    final nameBounds = tester.getRect(find.text(dish.title));
    expect(photoBounds.height, photoBounds.width);
    expect(photoBounds.width, lessThan(130));
    expect(photoBounds.left, greaterThan(nameBounds.right));
    expect(photoBounds.top, lessThan(nameBounds.bottom));
    expect(find.text('طبق مميّز'), findsOneWidget);
    expect(find.byType(DishGlyph), findsOneWidget);
    expect(find.byType(BrandMark), findsNothing);
    expect(tester.getRect(add).top, greaterThan(photoBounds.bottom));
    expect(
      tester.getRect(find.byType(CatalogDishCard)).bottom -
          tester.getRect(add).bottom,
      closeTo(9, 5),
    );
    expect(tester.widget<IconButton>(add).onPressed, isNotNull);
    expect(find.text('أضف للسلة'), findsNothing);
  });

  testWidgets('a kitchen or dish without a photo shows the brand logo', (
    tester,
  ) async {
    const dishWithoutPhoto = KitchenDish(
      id: 'without-photo',
      title: 'طبق بيتي',
      description: '',
      photo: ' ',
      price: 25000,
    );
    await pumpCard(
      tester,
      const SingleChildScrollView(
        child: SizedBox(
          width: 358,
          child: Column(
            children: [
              CatalogKitchenCard(_kitchen),
              CatalogDishCard((kitchen: _kitchen, dish: dishWithoutPhoto)),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(BrandMark), findsNWidgets(2));
    expect(
      find.descendant(of: photo, matching: find.byType(ColoredBox)),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'dish card lays out with large mobile text and in the catalog list',
    (tester) async {
      await pumpCard(
        tester,
        const SingleChildScrollView(child: SizedBox(width: 235, child: card)),
        scale: 2,
      );
      expect(tester.getSize(photo).height, greaterThan(0));
      expect(
        tester.getRect(add).bottom,
        lessThan(tester.getRect(find.byType(CatalogDishCard)).bottom),
      );
      expect(tester.takeException(), isNull);

      await pumpCard(
        tester,
        const SingleChildScrollView(child: SizedBox(width: 288, child: card)),
      );
      expect(tester.getSize(photo).height, tester.getSize(photo).width);
      expect(tester.takeException(), isNull);
    },
  );
}
