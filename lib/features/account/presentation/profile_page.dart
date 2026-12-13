import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../checkout/presentation/checkout_widgets.dart';
import '../application/session_provider.dart';
import 'session_pages.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) => const AccountScreen(
    title: 'الملف الشخصي',
    child: SignedInGate(builder: _Profile.new, allowPreview: true),
  );
}

class _Profile extends ConsumerStatefulWidget {
  const _Profile(this.user);
  final AccountUser user;
  @override
  ConsumerState<_Profile> createState() => _ProfileState();
}

class _ProfileState extends ConsumerState<_Profile> {
  bool _busy = false;

  Future<void> _act(
    Future<void> Function(SessionController session) action,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    await runAccountAction(
      context,
      () => action(ref.read(sessionProvider.notifier)),
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<String?> _code(String label) => editCheckoutText(
    context,
    title: 'رمز واتساب',
    label: label,
    singleLine: true,
    maxLength: 6,
    validate: (text) =>
        RegExp(r'^\d{6}$').hasMatch(text) ? null : 'اكتب 6 أرقام.',
  );

  Future<void> _changePhone(SessionController session) async {
    await session.requestPhoneChange();
    if (!mounted) return;
    final oldCode = await _code('رمز الرقم الحالي');
    if (!mounted || oldCode == null) return;
    await session.confirmCurrentPhone(oldCode);
    if (!mounted) return;
    final phone = await editCheckoutText(
      context,
      title: 'الرقم الجديد',
      label: 'رقم واتساب الجديد',
      singleLine: true,
      maxLength: 25,
      validate: (text) => text.isEmpty ? 'أدخل الرقم الجديد.' : null,
    );
    if (!mounted || phone == null) return;
    await session.requestPhoneChange(phone: phone);
    if (!mounted) return;
    final newCode = await _code('رمز الرقم الجديد');
    if (mounted && newCode != null)
      await session.confirmNewPhone(phone, newCode);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        DesignSurface(
          color: AppDesign.softGreen,
          border: null,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 5,
              children: [
                const BuyerGlyphIcon(
                  BuyerGlyph.profile,
                  color: AppDesign.brand,
                  size: 31,
                ),
                Text(
                  user.name.isEmpty ? 'حساب من البيت' : user.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(user.phone, textDirection: TextDirection.ltr),
                const Text('معرّف الحساب'),
                SelectableText(user.id, textDirection: TextDirection.ltr),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          title: const Text('تعديل الاسم'),
          onTap: _busy
              ? null
              : () => _act((session) async {
                  final name = await editCheckoutText(
                    context,
                    title: 'تعديل الاسم',
                    label: 'الاسم',
                    initial: user.name,
                    singleLine: true,
                    maxLength: 255,
                    allowRemove: user.name.isNotEmpty,
                  );
                  if (mounted && name != null) await session.updateName(name);
                }),
        ),
        if (!appPreview) ...[
          ListTile(
            title: const Text('تغيير رقم الهاتف'),
            onTap: _busy ? null : () => _act(_changePhone),
          ),
          ListTile(
            title: const Text('تسجيل الخروج من كل الأجهزة'),
            onTap: _busy
                ? null
                : () => _act((session) async {
                    final approved = await confirmCheckoutAction(
                      context,
                      title: 'تسجيل الخروج',
                      message: 'بدك تسجّل خروج من كل أجهزتك؟',
                      confirmLabel: 'تسجيل الخروج',
                      backLabel: 'رجوع',
                    );
                    if (mounted && approved) await session.signOut(all: true);
                  }),
          ),
          ListTile(
            title: const Text(
              'إغلاق الحساب',
              style: TextStyle(color: AppDesign.danger),
            ),
            onTap: _busy
                ? null
                : () => _act((session) async {
                    final approved = await confirmCheckoutAction(
                      context,
                      title: 'إغلاق الحساب',
                      message:
                          'هالإجراء بيسكّر حسابك. طلباتك السابقة بتظل مرتبطة بهالحساب.',
                      confirmLabel: 'إغلاق الحساب',
                      backLabel: 'رجوع',
                      actionColor: AppDesign.danger,
                    );
                    if (mounted && approved) await session.deleteAccount();
                  }),
          ),
        ],
        ListTile(
          title: const Text(
            'تسجيل الخروج',
            style: TextStyle(color: AppDesign.danger),
          ),
          onTap: _busy
              ? null
              : () => _act((_) async {
                  await signOutAccount(ref);
                  if (mounted) context.goNamed('account');
                }),
        ),
      ],
    );
  }
}
