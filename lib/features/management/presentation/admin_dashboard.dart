import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../account/application/session_provider.dart';
import '../../account/presentation/session_pages.dart';
import '../../checkout/presentation/checkout_widgets.dart';
import '../../kitchen/data/public_menu_repository.dart';
import '../data/management_api.dart';
import 'dashboard_widgets.dart';
import 'preview_cook_admin.dart';

class AdminDashboard extends ConsumerWidget {
  const AdminDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => DashboardScaffold(
    title: 'لوحة الإدارة',
    showBack: !adminOnly,
    headerAction: adminOnly && ref.watch(sessionProvider).value != null
        ? IconButton(
            tooltip: 'تسجيل الخروج',
            icon: const BuyerGlyphIcon(BuyerGlyph.logout),
            onPressed: () =>
                runAccountAction(context, () => signOutAccount(ref)),
          )
        : null,
    child: appPreview
        ? SignedInGate(
            allowPreview: true,
            builder: (_) => const PreviewCookAdmin(),
          )
        : SignedInGate(
            admin: true,
            builder: (user) => const DashboardTabs(
              tabs: [
                ('المطابخ', BuyerGlyph.dailyCooking, _Applications()),
                ('المستخدمون', BuyerGlyph.profile, _Roles()),
                (
                  'تصنيفات الأطباق',
                  BuyerGlyph.filters,
                  _Taxonomy(ManagementList.categories),
                ),
                (
                  'أنواع المطبخ',
                  BuyerGlyph.bakedPastries,
                  _Taxonomy(ManagementList.cuisines),
                ),
              ],
            ),
          ),
  );
}

class _Applications extends ConsumerStatefulWidget {
  const _Applications();
  @override
  ConsumerState<_Applications> createState() => _ApplicationsState();
}

class _ApplicationsState extends ConsumerState<_Applications> {
  static final _provider = managementRowsProvider((
    ManagementList.applications,
    null,
  ));

  String? _status;
  String _query = '';
  final _busy = <String>{};

  Future<void> _decision(ApiObject kitchen, bool approve) async {
    final id = apiId(kitchen);
    if (_busy.contains(id)) return;
    String? notes;
    if (approve) {
      final confirmed = await confirmCheckoutAction(
        context,
        title: 'اعتماد المطبخ',
        message:
            'اعتماد ${apiText(kitchen['name_ar'])} يمنح صاحب الطلب صلاحية الطباخ.',
        confirmLabel: 'اعتماد',
        backLabel: 'رجوع',
      );
      if (!confirmed) return;
    } else {
      notes = await editCheckoutText(
        context,
        title: 'رفض طلب المطبخ',
        label: 'ملاحظة لصاحب المطبخ (اختياري)',
        action: 'رفض الطلب',
        maxLength: 2000,
      );
      if (notes == null) return;
    }
    if (!mounted || _busy.contains(id)) return;
    setState(() => _busy.add(id));
    await runAccountAction(
      context,
      () async {
        await ref
            .read(managementApiProvider)
            .reviewKitchen(id, approve: approve, notes: notes);
        if (!mounted) return;
        ref.invalidate(_provider);
        ref.invalidate(ownKitchenProvider);
      },
      success: approve
          ? 'تم اعتماد المطبخ. الإشعار بيظهر لصاحب الطلب.'
          : 'تم رفض الطلب.',
    );
    if (mounted) setState(() => _busy.remove(id));
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(_provider);
    final kitchens = result.asData?.value;
    final counts = <Object?, int>{};
    for (final row in kitchens ?? const <ApiObject>[]) {
      counts.update(row['status'], (count) => count + 1, ifAbsent: () => 1);
    }
    return DashboardList(
      result: result.whenData(
        (kitchens) => kitchens.where(_matches).toList(growable: false),
      ),
      reload: () => ref.invalidate(_provider),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          DashboardIntro(
            title: 'إدارة المطابخ',
            detail: 'شوف المطابخ وأصحابها، وراجع طلبات الاعتماد الجديدة.',
            glyph: BuyerGlyph.dailyCooking,
            action: TextButton.icon(
              onPressed: result.isLoading
                  ? null
                  : () => ref.invalidate(_provider),
              icon: const BuyerGlyphIcon(BuyerGlyph.refresh, size: 16),
              label: const Text('تحديث الطلبات'),
            ),
          ),
          TextField(
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
            decoration: const InputDecoration(
              labelText: 'ابحث عن مطبخ، صاحب مطبخ أو مدينة',
              prefixIcon: Padding(
                padding: EdgeInsets.all(14),
                child: BuyerGlyphIcon(BuyerGlyph.search, size: 20),
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final status in [null, ...adminKitchenStatuses])
                ChoiceChip(
                  label: Text(
                    _filterLabel(
                      status,
                      kitchens == null
                          ? null
                          : status == null
                          ? kitchens.length
                          : counts[status] ?? 0,
                    ),
                  ),
                  selected: status == _status,
                  onSelected: (_) => setState(() => _status = status),
                ),
            ],
          ),
        ],
      ),
      empty: _query.isNotEmpty
          ? 'ما لقينا مطابخ مطابقة للبحث.'
          : _status == null
          ? 'ما في مطابخ مسجّلة بعد.'
          : 'ما في مطابخ بهالحالة.',
      item: (row) {
        final owner = row['owner'] is Map
            ? apiObject(row['owner'])
            : const <String, dynamic>{};
        final city = row['city'] is Map
            ? apiObject(row['city'])
            : const <String, dynamic>{};
        final review = row['review'] is Map
            ? apiObject(row['review'])
            : const <String, dynamic>{};
        return DashboardCard(
          title: apiText(row['name_ar']),
          status: kitchenStatus(row['status']),
          subtitle: apiText(row['bio_ar']),
          children: [
            Text(
              [
                apiText(owner['name']),
                apiText(owner['phone']),
                apiText(city['name_ar']),
              ].where((text) => text.isNotEmpty).join(' · '),
            ),
            if (apiId(owner).isNotEmpty)
              SelectableText(
                apiId(owner),
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 12),
              ),
            if (row['latitude'] != null && row['longitude'] != null)
              SelectableText(
                "${row['latitude']}, ${row['longitude']}",
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 12),
              ),
            if (apiText(review['notes']).isNotEmpty)
              Text(apiText(review['notes'])),
            if (!adminOnly && row['status'] == 'approved')
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => context.pushNamed(
                    'kitchenDetails',
                    pathParameters: {'kitchenId': apiId(row)},
                  ),
                  child: const Text('عرض قائمة الأكل'),
                ),
              ),
            if (row['status'] == 'pending')
              Wrap(
                spacing: 8,
                children: [
                  FilledButton(
                    onPressed: _busy.contains(apiId(row))
                        ? null
                        : () => _decision(row, true),
                    child: const Text('اعتماد'),
                  ),
                  TextButton(
                    onPressed: _busy.contains(apiId(row))
                        ? null
                        : () => _decision(row, false),
                    child: const Text(
                      'رفض',
                      style: TextStyle(color: AppDesign.danger),
                    ),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }

  String _filterLabel(String? status, int? count) {
    final label = status == null ? 'الكل' : kitchenStatus(status);
    return count == null ? label : '$label ($count)';
  }

  bool _matches(ApiObject row) {
    if (_status != null && row['status'] != _status) return false;
    if (_query.isEmpty) return true;
    final owner = row['owner'];
    final city = row['city'];
    return [
      apiId(row),
      apiText(row['name_ar']),
      if (owner is Map) ...[apiText(owner['name']), apiText(owner['phone'])],
      if (city is Map) ...[apiText(city['name_ar']), apiText(city['name_en'])],
    ].any((value) => value.toLowerCase().contains(_query));
  }
}

class _Taxonomy extends ConsumerWidget {
  const _Taxonomy(this.list);
  final ManagementList list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = managementRowsProvider((list, null));
    final category = list == ManagementList.categories;
    final noun = category ? 'تصنيف' : 'نوع مطبخ';
    Future<void> edit([ApiObject? row]) async {
      final api = ref.read(managementApiProvider);
      final saved = await dashboardForm(
        context,
        title: row == null ? 'إضافة $noun' : 'تعديل $noun',
        fields: [
          DashboardField(
            'name_ar',
            'الاسم بالعربي',
            initial: apiText(row?['name_ar']),
            required: true,
          ),
          if (category)
            DashboardField(
              'sort_order',
              'الترتيب',
              initial: '${row?['sort_order'] ?? 0}',
              required: true,
              integer: true,
              limit: 8,
            )
          else
            DashboardField(
              'name_en',
              'الاسم بالإنكليزي (اختياري)',
              initial: apiText(row?['name_en']),
            ),
        ],
        onSave: (fields) =>
            api.saveTaxonomy(list, row == null ? '' : apiId(row), fields),
      );
      if (context.mounted && saved == true) ref.invalidate(provider);
    }

    return DashboardList(
      result: ref.watch(provider),
      reload: () => ref.invalidate(provider),
      header: DashboardIntro(
        title: category ? 'تصنيفات الأطباق' : 'أنواع المطبخ',
        detail: 'القائمة المشتركة المستخدمة عند إدارة قوائم المطابخ.',
        glyph: BuyerGlyph.filters,
        action: TextButton.icon(
          onPressed: edit,
          icon: const BuyerGlyphIcon(BuyerGlyph.plus, size: 18),
          label: Text('إضافة $noun'),
        ),
      ),
      empty: 'القائمة فاضية حالياً.',
      item: (row) => DashboardCard(
        title: apiText(row['name_ar']),
        subtitle: category
            ? 'الترتيب ${row['sort_order']}'
            : apiText(row['name_en']),
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => edit(row),
              child: const Text('تعديل'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Roles extends ConsumerStatefulWidget {
  const _Roles();
  @override
  ConsumerState<_Roles> createState() => _RolesState();
}

class _RolesState extends ConsumerState<_Roles> {
  final _userId = TextEditingController();
  String _role = 'cook';
  ApiObject? _result;
  bool _busy = false;

  @override
  void dispose() {
    _userId.dispose();
    super.dispose();
  }

  Future<void> _change(bool grant) async {
    final id = _userId.text.trim();
    final role = _role;
    if (_busy) return;
    if (!isPublicId(id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل المعرّف العام للمستخدم.')),
      );
      return;
    }
    final confirmed = await confirmCheckoutAction(
      context,
      title: grant ? 'منح صلاحية' : 'سحب صلاحية',
      message: '${grant ? 'منح' : 'سحب'} دور $role للحساب $id؟',
      confirmLabel: 'تأكيد',
      backLabel: 'رجوع',
    );
    if (!mounted || !confirmed || _busy) return;
    setState(() => _busy = true);
    await runAccountAction(context, () async {
      final result = await ref
          .read(managementApiProvider)
          .changeRole(id, role, grant: grant);
      if (!mounted) return;
      setState(() => _result = result);
      if (id == ref.read(sessionProvider).value?.id)
        await ref.read(sessionProvider.notifier).refresh();
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const DashboardIntro(
        title: 'إدارة المستخدمين',
        detail: 'تقدر تعدّل صلاحيات حساب محدّد باستخدام معرّف المستخدم.',
        glyph: BuyerGlyph.care,
      ),
      const SizedBox(height: 14),
      const DashboardCard(
        title: 'دليل الزبائن وطلبات المنصة',
        subtitle: 'عرض كل الزبائن وطلبات جميع المطابخ بانتظار دعم الخادم.',
      ),
      const SizedBox(height: 14),
      DashboardCard(
        title: 'تعديل دور',
        children: [
          TextField(
            controller: _userId,
            textDirection: TextDirection.ltr,
            enabled: !_busy,
            decoration: const InputDecoration(labelText: 'معرّف المستخدم UUID'),
          ),
          DropdownButtonFormField<String>(
            initialValue: _role,
            decoration: const InputDecoration(labelText: 'الدور'),
            items: [
              for (final role in ['cook', 'driver', 'support', 'admin'])
                DropdownMenuItem(value: role, child: Text(role)),
            ],
            onChanged: _busy ? null : (value) => setState(() => _role = value!),
          ),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: _busy ? null : () => _change(true),
                child: const Text('منح الدور'),
              ),
              OutlinedButton(
                onPressed: _busy ? null : () => _change(false),
                child: const Text('سحب الدور'),
              ),
            ],
          ),
        ],
      ),
      if (_result case final row?) ...[
        const SizedBox(height: 12),
        DashboardCard(
          title: 'الأدوار الحالية',
          subtitle: apiText(row['name']),
          children: [Text((row['roles'] as List? ?? const []).join(' · '))],
        ),
      ],
    ],
  );
}
