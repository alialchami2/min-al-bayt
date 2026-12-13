import 'package:damascus_food/app_router.dart';
import 'package:damascus_food/core/network/api_client.dart';
import 'package:damascus_food/core/network/backend_api.dart';
import 'package:damascus_food/design/design_widgets.dart';
import 'package:damascus_food/features/account/application/session_provider.dart';
import 'package:damascus_food/features/checkout/data/preview_orders_repository.dart';
import 'package:damascus_food/features/management/application/preview_cook_session.dart';
import 'package:damascus_food/features/management/data/management_api.dart';
import 'package:damascus_food/features/management/presentation/preview_photo_field.dart';
import 'package:damascus_food/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('empty kitchen image fields only show their pickers', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              PreviewPhotoField(
                label: 'الصورة الشخصية',
                photo: '',
                kind: PreviewPhotoKind.portrait,
                onChanged: (_) {},
              ),
              PreviewPhotoField(
                label: 'غلاف المطبخ',
                photo: '',
                kind: PreviewPhotoKind.cover,
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('اختار صورة شخصية'), findsOneWidget);
    expect(find.text('اختار غلاف'), findsOneWidget);
    expect(find.byType(DesignPhoto), findsNothing);
    expect(find.byType(BrandMark), findsNothing);
  });

  testWidgets('the preview application leads to approval and cook sign-in', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'min-al-bayt.preview-intro-seen.v2': '1',
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const phone = '+963944000002';
    const email = 'approval@example.test';
    const password = 'preview-pass';
    await container.read(sessionProvider.future);
    final buyer = container.read(sessionProvider.notifier);
    await buyer.sendCode(phone);
    await buyer.verify(phone, previewSignInCode);
    final api = container.read(previewManagementProvider);
    await api.saveKitchen({
      'name_ar': 'مطبخ قيد المراجعة',
      'area_name_ar': 'المهاجرين',
      'contact_phone': phone,
    }, existing: false);
    final router = container.read(appRouterProvider)..go('/cook/apply');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const DamascusFoodApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('بانتظار المراجعة'), findsOneWidget);
    expect(find.text('سحب الطلب'), findsOneWidget);
    expect(find.text('حذف المطبخ'), findsNothing);
    await tester.tap(find.text('إدارة المعاينة'));
    await tester.pumpAndSettle();
    expect(find.text('لوحة الإدارة'), findsOneWidget);
    await tester.tap(find.text('اعتماد وتعيين بيانات الدخول'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'الإيميل'), email);
    await tester.enterText(
      find.widgetWithText(TextField, 'كلمة السر'),
      password,
    );
    await tester.tap(find.text('اعتماد المطبخ وحفظ الدخول'));
    await tester.pumpAndSettle();
    expect((await api.ownKitchen())?['status'], 'approved');
    expect(container.read(sessionProvider).value?.isAdmin, isFalse);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('تم اعتماد مطبخك.'), findsOneWidget);
    await tester.tap(find.text('دخول لوحة المطبخ'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/cook-sign-in');
    await tester.enterText(find.widgetWithText(TextField, 'الإيميل'), email);
    await tester.enterText(
      find.widgetWithText(TextField, 'كلمة السر'),
      password,
    );
    await tester.tap(find.text('دخول لوحة المطبخ'));
    await tester.pumpAndSettle();
    expect(find.text('لوحة المطبخ'), findsOneWidget);
  }, skip: !appPreview);

  testWidgets('cook profile changes persist and appear on the customer page', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'min-al-bayt.preview-intro-seen.v2': '1',
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const email = 'cook@example.test';
    const password = 'preview-pass';
    final api = container.read(previewManagementProvider);
    await api.saveKitchen({
      'name_ar': 'مطبخ التجربة',
      'area_name_ar': 'المزة',
      'area_description_ar': 'قرب الحديقة',
      'contact_phone': '+963944000001',
      'portrait': 'assets/kitchen/portrait.png',
      'cover': 'assets/kitchen/preview-sit-al-sham-cover.jpg',
      'latitude': 33.51,
      'longitude': 36.27,
    }, existing: false);
    await api.issueCookLogin(email, password);
    await container.read(previewCookSessionProvider.future);
    await container
        .read(previewCookSessionProvider.notifier)
        .signIn(email, password);
    final kitchenId = apiId(await api.ownKitchen() ?? {});
    final router = container.read(appRouterProvider)..go('/cook');
    tester.view.physicalSize = const Size(390, 844);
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
    await tester.tap(find.text('تعديل بيانات المطبخ'));
    await tester.pumpAndSettle();
    Future<void> fill(String label, String value) async {
      final field = find.widgetWithText(TextFormField, label);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
    }

    await fill('نبذة عن المطبخ (اختياري)', 'أكلات بيتية على الطريقة الشامية.');
    await fill('نبذة عنك (اختياري)', 'بحب ألّم العيلة على سفرة وحدة.');
    await fill('متوسط التحضير بالدقائق (اختياري)', '35');
    final selectHours = find.text('تحديد ساعات العمل (اختياري)');
    await tester.ensureVisible(selectHours);
    await tester.tap(selectHours);
    await tester.pumpAndSettle();
    for (final prompt in ['اختاري وقت بداية العمل', 'اختاري وقت نهاية العمل']) {
      expect(find.text(prompt), findsOneWidget);
      final picker = find.byType(TimePickerDialog);
      final labels = MaterialLocalizations.of(tester.element(picker));
      await tester.tap(
        find.descendant(of: picker, matching: find.text(labels.okButtonLabel)),
      );
      await tester.pumpAndSettle();
    }
    final save = find.text('حفظ');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    final reloaded = await PreviewManagementApi(
      PreviewOrdersRepository(),
    ).menu(kitchenId: kitchenId);
    expect(reloaded?.preparationMinutes, 35);
    expect(reloaded?.workingHours, (opensAt: 660, closesAt: 1230));
    expect(reloaded?.publicLocation, isNull);
    expect(reloaded?.portrait, 'assets/kitchen/portrait.png');
    expect(reloaded?.cover, 'assets/kitchen/preview-sit-al-sham-cover.jpg');
    expect(reloaded?.chefBio, 'بحب ألّم العيلة على سفرة وحدة.');

    router.go('/kitchens/$kitchenId');
    await tester.pumpAndSettle();
    expect(
      tester.widget<CookPortrait>(find.byType(CookPortrait)).source,
      reloaded?.portrait,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is DesignPhoto && widget.source == reloaded?.cover,
      ),
      findsOneWidget,
    );

    router.go('/kitchens/$kitchenId/info');
    await tester.pumpAndSettle();
    expect(find.text('دمشق · المزة · قرب الحديقة'), findsOneWidget);
    expect(find.text('حوالي 35 دقيقة'), findsOneWidget);
    expect(find.text('بحب ألّم العيلة على سفرة وحدة.'), findsOneWidget);
    expect(find.text('أكلات بيتية على الطريقة الشامية.'), findsOneWidget);
  }, skip: !appPreview);
}
