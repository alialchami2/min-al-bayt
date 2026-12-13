import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../checkout/presentation/order_updates_button.dart';
import '../../management/application/kitchen_application_updates.dart';
import '../../management/application/preview_cook_session.dart';
import '../../management/data/management_api.dart';
import '../../management/domain/preview_kitchen_owner.dart';
import '../application/session_provider.dart';
import 'session_pages.dart';

const _sections = [
  (
    title: 'الحساب والطلبات',
    items: [
      _AccountItem(
        'عناويني المحفوظة',
        BuyerGlyph.location,
        routeName: 'addresses',
      ),
      _AccountItem(
        'أطباقي ومطابخي المفضّلة',
        BuyerGlyph.favorites,
        background: AppDesign.softAmber,
        routeName: 'favorites',
      ),
      _AccountItem(
        'سجل الفواتير والدفع',
        BuyerGlyph.orders,
        routeName: 'orders',
      ),
    ],
  ),
  (
    title: 'التفضيلات والإشعارات',
    items: [
      _AccountItem(
        'لغة التطبيق',
        BuyerGlyph.language,
        background: AppDesign.selectedSurface,
        detail: 'اللغة الحالية هي العربية.',
      ),
    ],
  ),
  (
    title: 'الدعم ومن البيت',
    items: [
      _AccountItem(
        'الدعم الفني',
        BuyerGlyph.support,
        routeName: 'whatsappSupport',
      ),
      _AccountItem(
        'من البيت',
        BuyerGlyph.information,
        background: AppDesign.selectedSurface,
        routeName: 'aboutApp',
      ),
      _AccountItem(
        'تقييم التطبيق',
        BuyerGlyph.feedback,
        background: AppDesign.softAmber,
        routeName: 'appReviews',
      ),
    ],
  ),
];

class AccountPage extends ConsumerWidget {
  const AccountPage({super.key});

  static void _openSection(
    BuildContext context,
    String title, [
    String detail = 'هالقسم لسه قيد التجهيز.',
  ]) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: AppDesign.card,
      constraints: const BoxConstraints(maxWidth: AppDesign.maxContentWidth),
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDesign.pageGutter,
            0,
            AppDesign.pageGutter,
            20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                detail,
                style: const TextStyle(fontSize: 15, color: AppDesign.mutedInk),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('إغلاق'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final user = session.value;
    final displayName = user?.name.trim() ?? '';
    final previewKitchen = appPreview
        ? ref.watch(ownKitchenProvider).value
        : null;
    final cookSession = appPreview
        ? ref.watch(previewCookSessionProvider).value
        : null;
    final canManage = appPreview
        ? canManagePreviewKitchen(
            previewKitchen,
            cookSession,
            buyerPhone: user?.phone,
          )
        : user?.isCook == true;
    final hasOwnKitchen = appPreview
        ? ownsPreviewKitchen(previewKitchen, user?.phone) ||
              canLinkPreviewKitchen(previewKitchen, user?.phone, cookSession)
        : ref.watch(applicantKitchenProvider) != null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppDesign.maxContentWidth,
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDesign.pageGutter,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 64),
                    child: Row(
                      children: [
                        IconButton(
                          constraints: const BoxConstraints.tightFor(
                            width: 32,
                            height: 48,
                          ),
                          padding: EdgeInsets.zero,
                          tooltip: 'رجوع',
                          onPressed: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/');
                            }
                          },
                          icon: const BuyerGlyphIcon(BuyerGlyph.back),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Semantics(
                            header: true,
                            label: displayName.isEmpty
                                ? 'حسابي'
                                : 'حسابي، $displayName',
                            excludeSemantics: true,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'حسابي',
                                  style: TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w700,
                                    color: AppDesign.ink,
                                  ),
                                ),
                                if (displayName.isNotEmpty)
                                  Text(
                                    displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppDesign.brand,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const OrderUpdatesButton(),
                        const SizedBox(width: 8),
                        IconButton(
                          padding: EdgeInsets.zero,
                          tooltip: user == null ? null : 'فتح الملف الشخصي',
                          onPressed: user == null
                              ? null
                              : () => context.pushNamed('profile'),
                          icon: const CircleAvatar(
                            radius: 17,
                            backgroundColor: AppDesign.brand,
                            child: BuyerGlyphIcon(
                              BuyerGlyph.profile,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppDesign.pageGutter,
                      4,
                      AppDesign.pageGutter,
                      26,
                    ),
                    children: [
                      if (user != null)
                        _AccountMenuTile(
                          item: const _AccountItem(
                            'الملف الشخصي',
                            BuyerGlyph.profile,
                          ),
                          onTap: () => context.pushNamed('profile'),
                        ),
                      if (appPreview ? user != null : user?.isAdmin == true)
                        _AccountMenuTile(
                          item: _AccountItem(
                            appPreview ? 'إدارة المعاينة' : 'لوحة الإدارة',
                            BuyerGlyph.care,
                          ),
                          onTap: () => context.pushNamed('adminDashboard'),
                        ),
                      const SizedBox(height: 12),
                      if (canManage)
                        _AccountMenuTile(
                          item: const _AccountItem(
                            'لوحة المطبخ',
                            BuyerGlyph.dailyCooking,
                          ),
                          onTap: () => context.pushNamed('cookDashboard'),
                        ),
                      if (appPreview && !canManage)
                        _AccountMenuTile(
                          item: const _AccountItem(
                            'دخول الطبّاخ',
                            BuyerGlyph.dailyCooking,
                          ),
                          onTap: () => context.pushNamed('cookSignIn'),
                        ),
                      _AccountMenuTile(
                        item: _AccountItem(
                          hasOwnKitchen ? 'مطبخي' : 'طلب فتح مطبخ',
                          BuyerGlyph.calendar,
                        ),
                        onTap: () => context.pushNamed('kitchenApplication'),
                      ),
                      for (final section in _sections) ...[
                        Semantics(
                          header: true,
                          child: Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              5,
                              0,
                              5,
                              6,
                            ),
                            child: Text(
                              section.title,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppDesign.mutedInk,
                              ),
                            ),
                          ),
                        ),
                        for (final item in section.items)
                          _AccountMenuTile(
                            item: item,
                            onTap: () {
                              if (item.routeName case final route?) {
                                context.pushNamed(route);
                              } else {
                                _openSection(context, item.title, item.detail);
                              }
                            },
                          ),
                        const SizedBox(height: 16),
                      ],
                      if (session.hasError)
                        TextButton(
                          onPressed: () => ref.invalidate(sessionProvider),
                          child: const Text(
                            'تعذّر تحميل الحساب. إعادة المحاولة',
                          ),
                        )
                      else if (session.isLoading)
                        const LinearProgressIndicator()
                      else if (user == null)
                        FilledButton(
                          onPressed: () => context.pushNamed('signIn'),
                          child: const Text('تسجيل الدخول'),
                        )
                      else
                        OutlinedButton.icon(
                          onPressed: () => runAccountAction(
                            context,
                            () => signOutAccount(ref),
                          ),

                          style: OutlinedButton.styleFrom(
                            backgroundColor: AppDesign.softRed,
                            foregroundColor: AppDesign.danger,
                            minimumSize: const Size.fromHeight(48),
                            side: BorderSide.none,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppDesign.cardRadius,
                              ),
                            ),
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          icon: const BuyerGlyphIcon(
                            BuyerGlyph.logout,
                            size: 19,
                          ),
                          label: const Text('تسجيل الخروج'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountItem {
  const _AccountItem(
    this.title,
    this.glyph, {
    this.background = AppDesign.softGreen,
    this.detail = 'هالقسم لسه قيد التجهيز.',
    this.routeName,
  });

  final String title;
  final BuyerGlyph glyph;
  final Color background;
  final String detail;
  final String? routeName;
}

class _AccountMenuTile extends StatelessWidget {
  const _AccountMenuTile({required this.item, required this.onTap});

  final _AccountItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(AppDesign.cardRadius),
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 7, 12, 7),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 40,
            child: DesignSurface(
              color: item.background,
              radius: 12,
              border: null,
              child: Center(child: BuyerGlyphIcon(item.glyph, size: 26)),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              item.title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppDesign.ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          const BuyerGlyphIcon(BuyerGlyph.forward, size: 18),
        ],
      ),
    ),
  );
}
