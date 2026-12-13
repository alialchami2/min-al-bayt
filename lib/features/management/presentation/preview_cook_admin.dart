import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/backend_api.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../account/application/session_provider.dart';
import '../../checkout/presentation/checkout_widgets.dart';
import '../../kitchen/application/kitchen_providers.dart';
import '../data/management_api.dart';
import 'cook_sign_in_page.dart';
import 'dashboard_widgets.dart';

class PreviewCookAdmin extends ConsumerWidget {
  const PreviewCookAdmin({super.key});

  Future<void> _issue(
    BuildContext context,
    WidgetRef ref,
    ApiObject kitchen,
  ) async {
    final api = ref.read(previewManagementProvider);
    final signedInPhone = ref.read(sessionProvider).value?.phone;
    final saved = await showCheckoutSheet<bool>(
      context,
      title: 'بيانات دخول الطبّاخ',
      child: CookCredentialsForm(
        initialEmail: apiText(kitchen['cook_email']),
        submitLabel: 'اعتماد المطبخ وحفظ الدخول',
        onSave: (email, password) {
          if (!context.mounted ||
              signedInPhone == null ||
              signedInPhone != ref.read(sessionProvider).value?.phone) {
            throw const ApiFailure('سجّل الدخول للمتابعة.');
          }
          return api.issueCookLogin(email, password, kitchenId: apiId(kitchen));
        },
        onSaved: () => Navigator.of(context, rootNavigator: true).pop(true),
      ),
    );
    if (context.mounted && saved == true) {
      ref.invalidate(ownKitchenProvider);
      ref.invalidate(kitchenCatalogProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            kitchen['status'] == 'approved'
                ? 'تم تحديث بيانات دخول الطبّاخ.'
                : 'تم اعتماد المطبخ. الإشعار بيظهر لصاحب الطلب.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListView(
    padding: const EdgeInsets.all(AppDesign.pageGutter),
    children: [
      const DashboardIntro(
        title: 'طلبات فتح المطابخ',
        detail:
            'هون بتعتمد الطلبات اللي انبعتت من هالمتصفح. عيّن إيميل وكلمة سر تجريبيين لدخول الطباخ.',
        glyph: BuyerGlyph.care,
      ),
      const SizedBox(height: 12),
      ref
          .watch(ownKitchenProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => TextButton(
              onPressed: () => ref.invalidate(ownKitchenProvider),
              child: Text(apiMessage(error)),
            ),
            data: (kitchen) => kitchen == null
                ? const DashboardCard(title: 'ما في طلبات فتح مطبخ بعد.')
                : DashboardCard(
                    title: apiText(kitchen['name_ar']),
                    status: kitchenStatus(kitchen['status']),
                    subtitle: apiText(kitchen['area_name_ar']),
                    children: [
                      if (kitchen['contact_phone'] case final String phone)
                        Text('رقم التواصل · $phone'),
                      if (kitchen['cook_email'] case final String email)
                        Text('إيميل الدخول · $email'),
                      FilledButton(
                        onPressed: () => _issue(context, ref, kitchen),
                        child: Text(
                          kitchen['cook_email'] == null
                              ? 'اعتماد وتعيين بيانات الدخول'
                              : 'تحديث بيانات الدخول',
                        ),
                      ),
                    ],
                  ),
          ),
    ],
  );
}
