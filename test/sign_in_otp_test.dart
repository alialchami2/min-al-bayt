import 'package:damascus_food/core/network/api_client.dart';
import 'package:damascus_food/core/network/backend_api.dart';
import 'package:damascus_food/features/account/application/session_provider.dart';
import 'package:damascus_food/features/account/presentation/session_pages.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  const phone = '0944000001';
  final phoneField = find.byKey(const ValueKey('sign-in-phone'));
  final codeField = find.byKey(const ValueKey('sign-in-code'));

  Future<void> startSignIn(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    final router = GoRouter(
      initialLocation: '/sign-in',
      routes: [
        GoRoute(path: '/sign-in', builder: (_, _) => const SignInPage()),
        GoRoute(
          path: '/',
          name: 'home',
          builder: (_, _) => const Scaffold(body: Text('الرئيسية')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(phoneField, phone);
    await tester.tap(find.text('إرسال الرمز'));
    await tester.pumpAndSettle();
    expect(codeField, findsOneWidget);
    expect(container.read(sessionProvider).value, isNull);
  }

  Future<void> enterCode(WidgetTester tester, String code) async {
    await tester.enterText(codeField, code);
    await tester.tap(find.text('تأكيد الرمز'));
    await tester.pumpAndSettle();
  }

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('WhatsApp code is requested and verified as six digits', (
    tester,
  ) async {
    final requests = <RequestOptions>[];
    final client = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            if (options.path == '/api/v1/auth/otp') {
              handler.resolve(
                Response(requestOptions: options, statusCode: 202),
              );
            } else if (options.data['code'] == '012345') {
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'token': 'test-token',
                    'user': {'public_id': 'buyer-id', 'phone': '+963944000001'},
                  },
                ),
              );
            } else {
              handler.reject(
                DioException.badResponse(
                  statusCode: 422,
                  requestOptions: options,
                  response: Response(
                    requestOptions: options,
                    statusCode: 422,
                    data: {
                      'code': 'otp_expired',
                      'message': 'انتهت صلاحية رمز التحقق.',
                    },
                  ),
                ),
              );
            }
          },
        ),
      );
    final container = ProviderContainer(
      overrides: [dioProvider.overrideWithValue(client)],
    );
    addTearDown(container.dispose);
    addTearDown(() => client.close(force: true));
    await startSignIn(tester, container);
    expect(requests.single.path, '/api/v1/auth/otp');
    expect(requests.single.data, {'phone': phone});

    await enterCode(tester, '12345');
    expect(find.text('اكتب رمز التحقق من 6 أرقام.'), findsOneWidget);
    expect(requests, hasLength(1));
    await enterCode(tester, '123456');
    expect(find.text('انتهت صلاحية رمز التحقق.'), findsOneWidget);
    expect(container.read(sessionProvider).value, isNull);

    final resend = find.widgetWithText(TextButton, 'إعادة الإرسال');
    expect(resend, findsNothing);
    await tester.pump(const Duration(seconds: 60));
    await tester.tap(resend);
    await tester.pumpAndSettle();
    expect(requests.last.path, '/api/v1/auth/otp');
    expect(tester.widget<TextField>(codeField).controller!.text, isEmpty);

    await enterCode(tester, '٠١٢٣۴۵');
    expect(requests.last.path, '/api/v1/auth/verify');
    expect(requests.last.data, {'phone': phone, 'code': '012345'});
    expect(requests.every((request) => request.method == 'POST'), isTrue);
    expect(
      requests.every((request) => request.headers['Authorization'] == null),
      isTrue,
    );
    expect(container.read(sessionProvider).value?.id, 'buyer-id');
    expect(container.read(apiCredentialsProvider).token, 'test-token');
    expect(find.text('الرئيسية'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  }, skip: appPreview);

  testWidgets('preview requires the on-screen six-digit code', (tester) async {
    final container = ProviderContainer(
      overrides: [
        dioProvider.overrideWith(
          (_) => throw StateError('Preview attempted a network request'),
        ),
      ],
    );
    addTearDown(container.dispose);
    await startSignIn(tester, container);
    expect(find.text('رمز المعاينة هو $previewSignInCode.'), findsOneWidget);
    await enterCode(tester, '999999');
    expect(find.text('رمز التحقق غير صحيح.'), findsOneWidget);
    expect(container.read(sessionProvider).value, isNull);
    await enterCode(tester, previewSignInCode);
    expect(container.read(sessionProvider).value?.phone, phone);
    expect(find.text('الرئيسية'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  }, skip: !appPreview);
}
