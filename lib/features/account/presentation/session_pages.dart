import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../checkout/presentation/checkout_widgets.dart';
import '../../management/application/preview_cook_session.dart';
import '../application/session_provider.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppDesign.maxContentWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CheckoutHeader(
                title: title,
                onBack: () => context.canPop()
                    ? context.pop()
                    : context.goNamed(adminOnly ? 'adminDashboard' : 'account'),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    ),
  );
}

class BuyerSignInButton extends StatelessWidget {
  const BuyerSignInButton({super.key});

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => context.pushNamed('signIn'),
    style: TextButton.styleFrom(
      backgroundColor: AppDesign.softGreen,
      foregroundColor: AppDesign.brand,
      textStyle: AppDesign.arabic(14, weight: 700),
      minimumSize: const Size(0, 40),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    ),
    child: const Text('تسجيل الدخول'),
  );
}

class SignedInGate extends ConsumerWidget {
  const SignedInGate({
    super.key,
    required this.builder,
    this.admin = false,
    this.allowPreview = false,
  });

  final Widget Function(AccountUser user) builder;
  final bool admin;
  final bool allowPreview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (appPreview && !allowPreview)
      return const Center(
        child: Text('هذه الصفحة متاحة في النسخة المتصلة بالخادم.'),
      );
    return ref
        .watch(sessionProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(sessionProvider),
              child: Text(apiMessage(error)),
            ),
          ),
          data: (user) {
            if (user == null)
              return Center(
                child: FilledButton(
                  onPressed: () => context.pushNamed('signIn'),
                  child: const Text('سجّل الدخول للمتابعة'),
                ),
              );
            if (admin && !user.isAdmin) return const _AdminAccessRequired();
            return builder(user);
          },
        );
  }
}

class _AdminAccessRequired extends ConsumerStatefulWidget {
  const _AdminAccessRequired();

  @override
  ConsumerState<_AdminAccessRequired> createState() =>
      _AdminAccessRequiredState();
}

class _AdminAccessRequiredState extends ConsumerState<_AdminAccessRequired> {
  bool _checking = false;
  String? _feedback;

  Future<void> _refresh() async {
    setState(() {
      _checking = true;
      _feedback = null;
    });
    try {
      await ref.read(sessionProvider.notifier).refresh();
      if (mounted && ref.read(sessionProvider).value?.isAdmin == false) {
        _feedback = 'صلاحية المشرف غير مفعّلة لهالحساب بعد.';
      }
    } on Exception catch (error) {
      _feedback = apiMessage(error);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 470),
        child: DesignSurface(
          radius: AppDesign.largeRadius,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                const Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: CircleAvatar(
                    backgroundColor: AppDesign.softGreen,
                    child: BuyerGlyphIcon(BuyerGlyph.care),
                  ),
                ),
                const Text(
                  'حسابك بحاجة لصلاحية مشرف',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const Text(
                  'بعد ما يفعّل مسؤول الخادم صلاحية المشرف لحسابك، اضغط تحديث الصلاحيات لفتح لوحة الإدارة.',
                ),
                if (_feedback case final message?)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      message,
                      style: const TextStyle(color: AppDesign.danger),
                    ),
                  ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    FilledButton(
                      onPressed: _checking ? null : _refresh,
                      child: Text(
                        _checking ? 'جاري التحقق…' : 'تحديث الصلاحيات',
                      ),
                    ),
                    if (!adminOnly)
                      TextButton(
                        onPressed: () => context.goNamed('account'),
                        child: const Text('العودة إلى حسابي'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> runAccountAction(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (context.mounted && success != null) _notice(context, success);
  } on Exception catch (error) {
    if (context.mounted) _notice(context, apiMessage(error));
  }
}

Future<void> signOutAccount(WidgetRef ref) async {
  final buyer = ref.read(sessionProvider.notifier);
  if (appPreview) {
    await Future.wait([
      buyer.signOut(),
      ref.read(previewCookSessionProvider.notifier).signOut(),
    ]);
  } else {
    await buyer.signOut();
  }
}

void _notice(BuildContext context, String message) => ScaffoldMessenger.of(
  context,
).showSnackBar(SnackBar(content: Text(message)));

class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});
  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  Timer? _resendTimer;
  int _resendSeconds = 0;
  String? _sentTo;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _resendSeconds--);
      if (_resendSeconds == 0) timer.cancel();
    });
  }

  void _changePhone() {
    _resendTimer?.cancel();
    _code.clear();
    setState(() {
      _sentTo = null;
      _error = null;
      _resendSeconds = 0;
    });
  }

  Future<void> _submit({bool resend = false}) async {
    if (_busy || (resend && _resendSeconds > 0)) return;
    final phone = _sentTo ?? _phone.text.trim();
    final sending = _sentTo == null || resend;
    if (phone.isEmpty) {
      setState(() => _error = 'اكتب رقم الهاتف.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = ref.read(sessionProvider.notifier);
      if (sending) {
        await session.sendCode(phone);
        if (mounted) {
          _code.clear();
          setState(() => _sentTo = phone);
          _startResendCountdown();
        }
      } else {
        await session.verify(phone, _code.text);
        if (mounted && ref.read(sessionProvider).value != null) _finish();
      }
    } on Exception catch (error) {
      if (!mounted) return;
      if (resend && error is ApiFailure && error.status == 429) {
        _startResendCountdown();
      }
      setState(() {
        _error = switch (error) {
          ApiFailure(code: 'otp_send_failed') =>
            'تعذّر إرسال الرمز على واتساب. جرّب مرة تانية.',
          ApiFailure(code: 'otp_unavailable') =>
            'خدمة إرسال الرمز غير متاحة حالياً.',
          _ => apiMessage(error),
        };
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _finish() {
    if (context.canPop()) {
      context.pop();
    } else {
      Router.neglect(
        context,
        () => context.goNamed(adminOnly ? 'adminDashboard' : 'home'),
      );
    }
  }

  @override
  Widget build(BuildContext context) => AccountScreen(
    title: 'تسجيل الدخول',
    child: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const Center(child: BrandMark(width: 208)),
        const SizedBox(height: 18),
        Text(
          _sentTo == null ? 'أهلاً في من البيت' : 'رمز التحقق',
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        if (_sentTo != null)
          const Text(
            appPreview
                ? 'رمز المعاينة هو $previewSignInCode.'
                : 'ادخل الرقم المرسل اليك عالواتساب',
          )
        else if (appPreview)
          const Text('أدخل رقم تجريبي لتجربة تسجيل الدخول.'),
        const SizedBox(height: 18),
        if (_sentTo == null)
          TextField(
            key: const ValueKey('sign-in-phone'),
            controller: _phone,
            readOnly: _busy,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: 'رقم واتساب',
              border: OutlineInputBorder(),
            ),
          )
        else
          TextField(
            key: const ValueKey('sign-in-code'),
            controller: _code,
            autofocus: true,
            readOnly: _busy,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, letterSpacing: 8),
            autofillHints: const [AutofillHints.oneTimeCode],
            maxLength: 6,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩۰-۹]')),
            ],
            decoration: const InputDecoration(
              labelText: 'رمز التحقق',
              border: OutlineInputBorder(),
            ),
          ),
        if (_error case final message?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                message,
                style: const TextStyle(color: AppDesign.danger),
              ),
            ),
          ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(
            _busy
                ? 'لحظة…'
                : _sentTo == null
                ? 'إرسال الرمز'
                : 'تأكيد الرمز',
          ),
        ),
        if (_sentTo != null)
          Wrap(
            children: [
              TextButton(
                onPressed: _busy || _resendSeconds > 0
                    ? null
                    : () => _submit(resend: true),
                child: Text(
                  _resendSeconds == 0
                      ? 'إعادة الإرسال'
                      : 'إعادة الإرسال بعد $_resendSeconds ث',
                ),
              ),
              TextButton(
                onPressed: _busy ? null : _changePhone,
                child: const Text('تغيير الرقم'),
              ),
            ],
          ),
      ],
    ),
  );
}
