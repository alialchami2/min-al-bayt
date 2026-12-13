import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import 'account_feature_widgets.dart';
import 'session_pages.dart';

class AboutAppPage extends StatelessWidget {
  const AboutAppPage({super.key});

  @override
  Widget build(BuildContext context) => AccountScreen(
    title: 'من البيت',
    child: ListView(
      padding: const EdgeInsets.all(AppDesign.pageGutter),
      children: [
        const AccountPanel(
          color: AppDesign.softGreen,
          child: Column(
            spacing: 12,
            children: [
              BrandMark(width: 132),
              Text(
                'أكل بيتي من مطابخ قريبة',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  color: AppDesign.brand,
                ),
              ),
              Text(
                'من البيت بيجمع الناس اللي بتحب الأكل البيتي مع الطباخين اللي بيحضّروا أكلهم بمطابخهم. الزبون بيلاقي طبق بيشبه سفرة البيت، والطباخ عنده مكان يعرض أطباقه وينظّم طلباته.',
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.65),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const AccountPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              Text(
                'كيف بيشتغل من البيت؟',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              _AboutStep(
                glyph: BuyerGlyph.explore,
                title: 'اختار طبقك',
                description: 'افتح قائمة المطبخ وشوف أصنافه وأسعاره.',
              ),
              _AboutStep(
                glyph: BuyerGlyph.dailyCooking,
                title: 'المطبخ بيراجع الطلب',
                description: 'بعد ما تبعت طلبك، المطبخ بيأكد إذا بيقدر يحضّره.',
              ),
              _AboutStep(
                glyph: BuyerGlyph.orders,
                title: 'تابع حالة الطلب',
                description: 'شوف آخر تحديث من قسم طلباتي.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: () => context.goNamed('discover'),
          icon: const BuyerGlyphIcon(BuyerGlyph.explore, size: 19),
          label: const Text('استكشف المطابخ'),
        ),
        TextButton(
          onPressed: () =>
              showLicensePage(context: context, applicationName: 'من البيت'),
          child: const Text('تراخيص التطبيق'),
        ),
        TextButton(
          onPressed: () => launchUrl(
            Uri.https('www.google.com', '/help/terms_maps/'),
            mode: LaunchMode.externalApplication,
          ),
          child: const Text('إشعارات خرائط Google'),
        ),
      ],
    ),
  );
}

class _AboutStep extends StatelessWidget {
  const _AboutStep({
    required this.glyph,
    required this.title,
    required this.description,
  });

  final BuyerGlyph glyph;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      CircleAvatar(
        backgroundColor: AppDesign.softGreen,
        child: BuyerGlyphIcon(glyph, color: AppDesign.brand, size: 20),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            Text(
              description,
              style: const TextStyle(color: AppDesign.mutedInk),
            ),
          ],
        ),
      ),
    ],
  );
}
