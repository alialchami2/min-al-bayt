import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';

class AppIntroOnLaunch extends StatefulWidget {
  const AppIntroOnLaunch({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<AppIntroOnLaunch> createState() => _AppIntroOnLaunchState();
}

class _AppIntroOnLaunchState extends State<AppIntroOnLaunch> {
  static const _storage = FlutterSecureStorage();
  static const _key = appPreview
      ? 'min-al-bayt.preview-intro-seen.v2'
      : 'min-al-bayt.intro-seen.v2';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showFirstLaunch());
  }

  Future<void> _showFirstLaunch() async {
    try {
      if (await _storage.read(key: _key) == '1') return;
    } on Exception {
      // The introduction is still available when local storage is unavailable.
    }

    final navigatorContext = widget.navigatorKey.currentContext;
    if (!mounted || navigatorContext == null) return;
    final browse = await showDialog<bool>(
      context: navigatorContext,
      routeSettings: const RouteSettings(name: 'appIntro'),
      builder: (context) => Dialog(
        backgroundColor: AppDesign.canvas,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        constraints: const BoxConstraints(maxWidth: 420),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IconButton(
                  tooltip: 'إغلاق التعريف',
                  onPressed: () => Navigator.pop(context),
                  icon: const BuyerGlyphIcon(
                    BuyerGlyph.close,
                    color: AppDesign.brand,
                    size: 20,
                  ),
                ),
              ),
              const BrandMark(width: 124),
              const SizedBox(height: 12),
              Text(
                'أهلاً في من البيت',
                textAlign: TextAlign.center,
                style: AppDesign.arabic(
                  28,
                  weight: 800,
                  color: AppDesign.brand,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'تصفّح المطابخ والأطباق القريبة. بس تقرّر تطلب، سجّل دخولك برقمك. وإذا بتحب تبيع طبخاتك، قدّم طلب فتح مطبخ.',
                textAlign: TextAlign.center,
                style: AppDesign.arabic(18, color: AppDesign.mutedInk),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('تصفّح المطابخ'),
              ),
            ],
          ),
        ),
      ),
    );
    if (browse == true && navigatorContext.mounted) {
      GoRouter.of(navigatorContext).goNamed('home');
    }
    try {
      await _storage.write(key: _key, value: '1');
    } on Exception {
      // Dismissing the dialog still works when local storage is unavailable.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
