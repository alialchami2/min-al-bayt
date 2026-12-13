import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import 'session_pages.dart';

class FirstSignInPage extends StatelessWidget {
  const FirstSignInPage({super.key});

  @override
  Widget build(BuildContext context) =>
      AccountScreen(title: 'أهلاً في من البيت', child: const _WelcomeChoices());
}

class _WelcomeChoices extends StatelessWidget {
  const _WelcomeChoices();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(AppDesign.pageGutter),
    children: [
      const Center(child: BrandMark(width: 184)),
      const SizedBox(height: 10),
      const Text(
        'شو حابب تعمل؟',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
      ),
      const Text(
        'تصفّح براحتك وسجّل برقمك وقت بدك تطلب.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppDesign.mutedInk),
      ),
      const SizedBox(height: 24),
      _WelcomeTile(
        title: 'تصفّح المطابخ',
        detail: 'تصفّح المطابخ والأطباق من الرئيسية',
        glyph: BuyerGlyph.cart,
        color: AppDesign.softGreen,
        onTap: () => context.goNamed('home'),
      ),
      const SizedBox(height: 12),
      _WelcomeTile(
        title: 'طلب فتح مطبخ',
        detail: 'قدّم طلبك والإدارة بتراجع البيانات',
        glyph: BuyerGlyph.dailyCooking,
        color: AppDesign.softAmber,
        onTap: () => context.pushNamed('kitchenApplication'),
      ),
      if (appPreview) ...[
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => context.pushNamed('cookSignIn'),
          child: const Text('دخول الطبّاخ'),
        ),
      ],
    ],
  );
}

class _WelcomeTile extends StatelessWidget {
  const _WelcomeTile({
    required this.title,
    required this.detail,
    required this.glyph,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String detail;
  final BuyerGlyph glyph;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    borderRadius: BorderRadius.circular(AppDesign.largeRadius),
    child: ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDesign.largeRadius),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      leading: CircleAvatar(
        backgroundColor: AppDesign.card,
        child: BuyerGlyphIcon(glyph, color: AppDesign.brand, size: 23),
      ),
      title: Text(
        title,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
      ),
      subtitle: Text(detail, style: const TextStyle(color: AppDesign.mutedInk)),
      trailing: const BuyerGlyphIcon(BuyerGlyph.forward, size: 17),
    ),
  );
}
