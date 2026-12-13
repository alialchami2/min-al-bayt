import 'package:damascus_food/app_router.dart';
import 'package:damascus_food/features/account/application/session_provider.dart';
import 'package:damascus_food/features/checkout/application/checkout_provider.dart';
import 'package:damascus_food/features/kitchen/application/kitchen_providers.dart';
import 'package:damascus_food/features/kitchen/domain/kitchen_details.dart';
import 'package:damascus_food/features/kitchen/presentation/kitchen_widgets.dart';
import 'package:damascus_food/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

const _kitchenId = 'menu-check';
const _appetizerName = 'يبرق شامي بلدي محشي بالرز واللحمة البلدية';
const _appetizerDescription =
    'ورق عنب محشي بالرز واللحمة، مع ليمون طازج. الحصّة تكفي شخصين.';

class _BuyerSession extends SessionController {
  @override
  Future<AccountUser?> build() async =>
      AccountUser.fromJson({'public_id': 'buyer-id'});
}

const _details = KitchenDetails(
  id: _kitchenId,
  title: 'مطبخ التجربة',
  address: 'دمشق، المزة القديمة',
  cover: '',
  portrait: '',
  verified: true,
  availableNow: true,
  preorderAvailable: false,
  rating: 0,
  reviewCount: 0,
  deliveryMinMinutes: 25,
  deliveryMaxMinutes: 40,
  deliveryFee: 3500,
  distanceKm: 1.8,
  description: 'أكلات بيتية طازجة.',
  chefBio: 'تعلّمت الطبخ من ستّي.',
  workingHours: (opensAt: 660, closesAt: 1230),
  preparationMinutes: 38,
  dishes: [
    KitchenDish(
      id: 'daily-1',
      title: 'شاكرية بلدية',
      description: '',
      photo: '',
      price: 25000,
      categoryId: 'daily',
    ),
    KitchenDish(
      id: 'appetizer-1',
      title: _appetizerName,
      description: _appetizerDescription,
      prepMinutes: 45,
      photo: '',
      price: 22000,
      categoryId: 'appetizers',
    ),
    KitchenDish(
      id: 'custom-1',
      title: 'فتة بالحمص',
      description: '',
      photo: '',
      price: 18000,
      categoryId: 'remote-category-id',
      categoryLabel: 'فطور البيت',
    ),
  ],
);

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Zain')
      ..addFont(rootBundle.load('assets/fonts/Zain-Regular.ttf'));
    await fonts.load();
  });

  testWidgets(
    'kitchen categories filter the menu and the profile opens its own page',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({
        'min-al-bayt.preview-intro-seen.v2': '1',
        'min-al-bayt.intro-seen.v2': '1',
      });
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = ProviderContainer(
        overrides: [
          kitchenDetailsProvider(
            _kitchenId,
          ).overrideWith((_) async => _details),
        ],
      );
      addTearDown(container.dispose);
      final router = container.read(appRouterProvider)
        ..go('/kitchens/$_kitchenId');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const DamascusFoodApp(),
        ),
      );
      await tester.pumpAndSettle();

      Finder chip(String name) => find.widgetWithText(ChoiceChip, name);
      expect(tester.widget<ChoiceChip>(chip('كل الأصناف')).selected, isTrue);
      expect(chip('فطور البيت'), findsOneWidget);
      expect(chip('حلويات'), findsNothing);
      expect(find.text('عن المطبخ وتجهيزاته'), findsNothing);
      expect(find.text('شاكرية بلدية'), findsOneWidget);
      expect(find.text('حوالي 38 دقيقة'), findsOneWidget);

      await tester.tap(chip('مقبلات'));
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(chip('مقبلات')).selected, isTrue);
      expect(find.text(_appetizerName), findsOneWidget);
      expect(find.text('شاكرية بلدية'), findsNothing);

      final card = find.byType(KitchenProfileCard);
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.text('معلومات المطبخ'), findsOneWidget);
      expect(find.text('دمشق، المزة القديمة'), findsOneWidget);
      expect(find.text('ابحث عن العنوان على الخريطة'), findsOneWidget);
      expect(find.text('بداية العمل'), findsOneWidget);
      expect(find.text('نهاية العمل'), findsOneWidget);
      expect(find.text('متوسط التحضير'), findsOneWidget);
      expect(find.text('وقت التوصيل المتوقع'), findsOneWidget);
      expect(find.text(_appetizerName), findsNothing);

      await tester.ensureVisible(find.text('تعلّمت الطبخ من ستّي.'));
      await tester.pumpAndSettle();
      expect(find.text('أكلات بيتية طازجة.'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('التقييمات'),
        220,
        scrollable: find.byType(Scrollable).first,
      );

      final addReview = find.text('أضف تقييم');
      await tester.ensureVisible(addReview);
      await tester.pumpAndSettle();
      await tester.tap(addReview);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('تقييم 5 من 5'));
      final saveReview = find.text('إضافة التقييم');
      await tester.ensureVisible(saveReview);
      await tester.pumpAndSettle();
      await tester.tap(saveReview);
      await tester.pumpAndSettle();
      expect(find.text('تقييمك'), findsOneWidget);

      await tester.tap(find.byTooltip('رجوع'));
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        '/kitchens/$_kitchenId',
      );
      expect(tester.widget<ChoiceChip>(chip('مقبلات')).selected, isTrue);
      expect(find.text(_appetizerName), findsOneWidget);

      router.go('/kitchens/$_kitchenId/info');
      await tester.pumpAndSettle();
      expect(find.text('معلومات المطبخ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'dish details show optional information and share menu quantity',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({
        'min-al-bayt.preview-intro-seen.v2': '1',
        'min-al-bayt.intro-seen.v2': '1',
      });
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = ProviderContainer(
        overrides: [
          sessionProvider.overrideWith(_BuyerSession.new),
          kitchenDetailsProvider(
            _kitchenId,
          ).overrideWith((_) async => _details),
        ],
      );
      addTearDown(container.dispose);
      final router = container.read(appRouterProvider)
        ..go('/kitchens/$_kitchenId');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const DamascusFoodApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'مقبلات'));
      await tester.pumpAndSettle();

      final title = find.text(_appetizerName);
      expect(tester.widget<Text>(title).maxLines, 2);
      await tester.tap(find.byTooltip('إضافة $_appetizerName'));
      await tester.pumpAndSettle();
      int quantity() =>
          container.read(basketProvider(_kitchenId)).quantityOf('appetizer-1');
      expect(quantity(), 1);
      expect(find.text('تفاصيل الطبق'), findsNothing);

      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(find.text('تفاصيل الطبق'), findsOneWidget);
      expect(tester.widget<Text>(title).maxLines, isNull);
      expect(find.text(_appetizerDescription), findsOneWidget);
      expect(find.text('حوالي 45 دقيقة'), findsOneWidget);
      expect(find.text('عرض السلة'), findsOneWidget);
      await tester.tap(find.byTooltip('زيادة الكمية'));
      await tester.pumpAndSettle();
      expect(quantity(), 2);
      await tester.tap(find.byTooltip('رجوع'));
      await tester.pumpAndSettle();
      expect(find.text(_appetizerName), findsOneWidget);
      await tester.tap(find.byTooltip('إنقاص $_appetizerName'));
      await tester.pumpAndSettle();
      expect(quantity(), 1);

      router.go('/kitchens/$_kitchenId/dishes/daily-1');
      await tester.pumpAndSettle();
      expect(find.text('شاكرية بلدية'), findsOneWidget);
      expect(find.text('عن الطبق'), findsNothing);
      expect(find.text('وقت التحضير'), findsNothing);
      expect(find.text('متوسط تحضير المطبخ'), findsOneWidget);
      expect(find.text('حوالي 38 دقيقة'), findsOneWidget);
      expect(find.byTooltip('أضف للسلة'), findsOneWidget);
      router.go('/kitchens/$_kitchenId/dishes/removed-dish');
      await tester.pumpAndSettle();
      expect(find.text('هالطبق غير متاح حالياً'), findsOneWidget);
      expect(find.byTooltip('أضف للسلة'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
