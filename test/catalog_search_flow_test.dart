import 'package:damascus_food/app_router.dart';
import 'package:damascus_food/core/network/api_client.dart';
import 'package:damascus_food/design/design_widgets.dart';
import 'package:damascus_food/features/kitchen/application/kitchen_providers.dart';
import 'package:damascus_food/features/kitchen/domain/kitchen_details.dart';
import 'package:damascus_food/features/kitchen/presentation/catalog_category_rail.dart';
import 'package:damascus_food/features/kitchen/presentation/catalog_widgets.dart';
import 'package:damascus_food/features/kitchen/presentation/kitchen_page.dart';
import 'package:damascus_food/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

const _kitchens = [
  KitchenSummary(
    id: 'kitchen',
    title: 'مطبخ الياسمين',
    address: 'دمشق',
    cover: '',
    availableNow: true,
    preorderAvailable: false,
    dishes: [
      KitchenDish(
        id: 'shakriye',
        title: 'شاكرية مع الأرز',
        description: 'وجبة بيتية',
        photo: '',
        price: 25000,
        categoryId: 'daily',
        featured: true,
      ),
      KitchenDish(
        id: 'yabraq',
        title: 'يبرق شامي',
        description: 'محشي ورق العنب',
        photo: '',
        price: 22000,
        categoryId: 'appetizers',
      ),
    ],
  ),
];

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Zain')
      ..addFont(rootBundle.load('assets/fonts/Zain-Regular.ttf'));
    await fonts.load();
  });
  setUp(() => rootBundle.evict('assets/kitchen/details.json'));

  testWidgets('home search and photo categories work without a filter sheet', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'min-al-bayt.preview-intro-seen.v2': '1',
      'min-al-bayt.preview-buyer-phone': '+963944000001',
    });
    tester.view.physicalSize = const Size(390, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          kitchenCatalogProvider.overrideWith((_) async => _kitchens),
        ],
        child: const DamascusFoodApp(),
      ),
    );
    await tester.pumpAndSettle();

    final search = find.descendant(
      of: find.byType(CatalogSearchBar),
      matching: find.byType(TextField),
    );
    expect(
      tester.widget<TextField>(search).decoration?.hintText,
      'ابحث عن أكلة أو مطبخ',
    );
    expect(find.byTooltip('تصفية النتائج'), findsNothing);
    expect(find.byType(CatalogCategoryRail), findsOneWidget);

    final bell = find.byTooltip('الإشعارات');
    final bellBottom = tester.getRect(bell).bottom;
    await tester.tap(bell);
    await tester.pumpAndSettle();
    final notifications = find.text('الإشعارات');
    expect(
      tester.getTopLeft(notifications).dy,
      inExclusiveRange(bellBottom, bellBottom + 55),
    );
    expect(find.text('ما في إشعارات حالياً.'), findsOneWidget);
    await tester.tapAt(const Offset(380, 780));
    await tester.pumpAndSettle();
    expect(notifications, findsNothing);

    await tester.enterText(search, 'يبرق');
    await tester.pumpAndSettle();
    expect(find.text('يبرق شامي'), findsOneWidget);
    expect(find.text('شاكرية مع الأرز'), findsNothing);
    await tester.tap(find.byTooltip('امسح البحث'));
    await tester.pumpAndSettle();
    expect(find.text('شاكرية مع الأرز'), findsOneWidget);

    await tester.tap(find.text('مقبلات'));
    await tester.pumpAndSettle();
    expect(find.text('يبرق شامي'), findsOneWidget);
    await tester.tap(find.text('كل الأقسام'));
    await tester.pumpAndSettle();
    expect(find.byType(CatalogCategoryRail), findsOneWidget);
    expect(find.byTooltip('تصفية النتائج'), findsNothing);
    expect(tester.takeException(), isNull);
  }, skip: !appPreview);

  testWidgets('Explore shows cook portraits and opens their kitchens', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'min-al-bayt.preview-intro-seen.v2': '1',
    });
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = container.read(appRouterProvider)..go('/discover');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const DamascusFoodApp(),
      ),
    );
    await tester.pumpAndSettle();

    final kitchenName = find.text('مطبخ أم أحمد الشامي');
    final portrait = find.byWidgetPredicate(
      (widget) =>
          widget is DesignPhoto &&
          widget.source == 'assets/kitchen/portrait.png',
    );
    expect(portrait, findsOneWidget);
    expect(
      tester.getCenter(portrait).dx,
      greaterThan(tester.getCenter(kitchenName).dx),
    );

    final tabHighlight = find.descendant(
      of: find.byType(AnimatedAlign),
      matching: find.byType(FractionallySizedBox),
    );
    final kitchensPosition = tester.getCenter(tabHighlight).dx;
    final cooksPosition = tester.getCenter(find.text('الطباخين')).dx;
    await tester.tap(find.text('الطباخين'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 110));
    expect(
      tester.getCenter(tabHighlight).dx,
      inExclusiveRange(cooksPosition, kitchensPosition),
    );
    await tester.pumpAndSettle();
    final cook = find.descendant(
      of: find.byType(CatalogCookCard),
      matching: find.text('أم أحمد'),
    );
    expect(cook, findsOneWidget);
    expect(portrait, findsOneWidget);
    final portraits = find.byType(CookPortrait);
    expect(portraits, findsNWidgets(3));
    final portraitBounds = [
      for (var index = 0; index < 3; index++)
        tester.getRect(portraits.at(index)),
    ];
    expect(
      portraitBounds.map((bounds) => bounds.size),
      everyElement(const Size.square(68)),
    );
    expect(portraitBounds.map((bounds) => bounds.right).toSet(), hasLength(1));
    final yasmin = find.ancestor(
      of: find.text('مطبخ الياسمين'),
      matching: find.byType(CatalogCookCard),
    );
    expect(
      find.descendant(of: yasmin, matching: find.byType(BrandMark)),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), 'أم أحمد');
    await tester.pumpAndSettle();
    expect(yasmin, findsNothing);
    await tester.tap(cook);
    await tester.pumpAndSettle();
    expect(
      tester.widget<KitchenPage>(find.byType(KitchenPage)).kitchenId,
      container.read(kitchenCatalogProvider).requireValue.first.id,
    );
    router.pop();
    await tester.pumpAndSettle();
    expect(cook, findsOneWidget);
    expect(tester.takeException(), isNull);
  }, skip: !appPreview);

  testWidgets(
    'catalog links open all kitchens, all dishes, or one kitchen menu',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({
        'min-al-bayt.preview-intro-seen.v2': '1',
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final router = container.read(appRouterProvider);
      tester.view.physicalSize = const Size(390, 1250);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const DamascusFoodApp(),
        ),
      );
      await tester.pumpAndSettle();

      final catalog = container.read(kitchenCatalogProvider).requireValue;
      expect(catalog, hasLength(3));
      expect(catalog.skip(1).expand((kitchen) => kitchen.dishes), hasLength(3));
      final allKitchens = find.text('كل المطابخ');
      final allDishes = find.text('كل الأكلات');
      expect(find.text('أطباق بيتية من المطابخ القريبة'), findsNothing);
      expect(find.text('وجبات بيتية تُطبخ حسب الطلب'), findsNothing);
      expect(
        tester.getTopLeft(allKitchens).dy,
        lessThan(tester.getTopLeft(allDishes).dy),
      );
      final kitchenCard = find.byType(CatalogKitchenCard).first;
      final dishCard = find.byType(CatalogDishCard).first;
      expect(
        tester.getSize(kitchenCard).width,
        greaterThan(tester.getSize(dishCard).width),
      );
      expect(
        tester.getSize(kitchenCard).height,
        greaterThan(tester.getSize(dishCard).height),
      );
      final status = find.descendant(
        of: kitchenCard,
        matching: find.text('جاهز للطلب'),
      );
      expect(
        tester.getRect(kitchenCard).bottom - tester.getRect(status).bottom,
        closeTo(12, 2),
      );
      final cover = find.descendant(
        of: kitchenCard,
        matching: find.byType(DesignPhoto),
      );
      expect(tester.getSize(cover).height, greaterThan(200));

      final verticalScroll = find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      );
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(allKitchens);
      expect(router.routeInformationProvider.value.uri.path, '/discover');
      expect(find.byType(CatalogKitchenCard), findsWidgets);
      expect(find.byType(CatalogDishCard), findsNothing);
      await tester.scrollUntilVisible(
        find.text('مطبخ ست الشام'),
        320,
        scrollable: verticalScroll,
      );

      router.goNamed('home');
      await tester.pumpAndSettle();
      await tap(allDishes);
      expect(router.routeInformationProvider.value.uri.queryParameters, {
        'view': 'dishes',
      });
      expect(find.byType(CatalogDishCard), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('يبرق شامي بلدي عيار أول'),
        320,
        scrollable: verticalScroll,
      );

      const source = 'preview-yasmin-damascus';
      container
          .read(kitchenSelectionProvider(source).notifier)
          .selectCategory('bakery');
      final sfiha = find.text('صفيحة شامية باللحمة');
      await tester.scrollUntilVisible(sfiha, 240, scrollable: verticalScroll);
      final dish = find.ancestor(
        of: sfiha,
        matching: find.byType(CatalogDishCard),
      );
      await tap(
        find.descendant(of: dish, matching: find.text('مطبخ الياسمين')),
      );
      expect(
        tester.widget<KitchenPage>(find.byType(KitchenPage)).kitchenId,
        source,
      );
      expect(
        container.read(kitchenSelectionProvider(source)).categoryId,
        isNull,
      );
      expect(find.text('فتّة حمص شامية'), findsOneWidget);
      expect(sfiha, findsOneWidget);
      expect(find.text('معمول تمر'), findsNothing);
    },
    skip: !appPreview,
  );
}
