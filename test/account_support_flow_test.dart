import 'package:damascus_food/app_router.dart';
import 'package:damascus_food/features/account/application/support_contact.dart';
import 'package:damascus_food/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Arabic account keeps one support entry and opens WhatsApp', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'min-al-bayt.intro-seen.v2': '1',
      'min-al-bayt.preview-intro-seen.v2': '1',
    });
    Uri? opened;
    final container = ProviderContainer(
      overrides: [
        whatsAppLauncherProvider.overrideWithValue((uri) async {
          opened = uri;
          return true;
        }),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(appRouterProvider)..go('/account');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const DamascusFoodApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('حسابي'), findsWidgets);
    expect(find.text('Hisabi'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('من البيت'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('تذاكر الدعم'), findsNothing);
    expect(find.text('الدعم الفني على واتساب'), findsNothing);
    expect(find.text('من البيت'), findsOneWidget);
    await tester.ensureVisible(find.text('الدعم الفني'));
    await tester.tap(find.text('الدعم الفني'));
    await tester.pumpAndSettle();

    final whatsapp = find.text('افتح واتساب');
    await tester.ensureVisible(whatsapp);
    await tester.tap(whatsapp);
    await tester.pumpAndSettle();
    expect(opened?.host, 'wa.me');
    expect(opened?.path, '/4917643823000');

    router.go('/account/tickets');
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/account/whatsapp-support',
    );
    expect(find.text('افتح واتساب'), findsOneWidget);
    router.go('/account/about');
    await tester.pumpAndSettle();
    expect(find.text('من البيت'), findsOneWidget);
  });
}
