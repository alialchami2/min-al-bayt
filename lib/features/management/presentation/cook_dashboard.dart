import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../account/application/addresses_provider.dart';
import '../../account/application/session_provider.dart';
import '../../account/presentation/session_pages.dart';
import '../../checkout/application/orders_provider.dart';
import '../../checkout/presentation/checkout_widgets.dart';
import '../../kitchen/application/kitchen_providers.dart';
import '../../kitchen/domain/kitchen_details.dart';
import '../../kitchen/presentation/kitchen_facts.dart';
import '../application/kitchen_application_updates.dart';
import '../application/preview_cook_session.dart';
import '../data/management_api.dart';
import '../domain/kitchen_application.dart';
import '../domain/preview_kitchen_owner.dart';
import 'dashboard_widgets.dart';
import 'preview_photo_field.dart';
import 'preview_kitchen_owner_actions.dart';
import 'cook_preorder_schedule.dart';
import 'kitchen_location_field.dart';

class CookDashboard extends StatelessWidget {
  const CookDashboard({super.key});

  @override
  Widget build(BuildContext context) => DashboardScaffold(
    title: 'لوحة المطبخ',
    child: appPreview
        ? const _PreviewCookGate()
        : SignedInGate(
            builder: (user) =>
                user.isCook ? const _CookWorkspace() : const _CookAccessCard(),
          ),
  );
}

class _PreviewCookGate extends ConsumerWidget {
  const _PreviewCookGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kitchen = ref.watch(ownKitchenProvider);
    final session = ref.watch(previewCookSessionProvider);
    final buyer = ref.watch(sessionProvider);
    if (kitchen.isLoading || session.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (kitchen.hasError) {
      return Center(
        child: TextButton(
          onPressed: () => ref.invalidate(ownKitchenProvider),
          child: const Text('تعذّر تحميل المطبخ. جرّب مرة تانية.'),
        ),
      );
    }
    return canManagePreviewKitchen(
          kitchen.value,
          session.value,
          buyerPhone: buyer.value?.phone,
        )
        ? const _CookWorkspace()
        : const _CookAccessCard();
  }
}

class _CookAccessCard extends StatelessWidget {
  const _CookAccessCard();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(AppDesign.pageGutter),
    children: [
      DashboardCard(
        title: 'لوحة المطبخ للطبّاخين',
        subtitle: appPreview
            ? 'بعد اعتماد طلبك، الإدارة بتعطيك بيانات الدخول.'
            : 'بعد اعتماد طلبك بتقدر تفتح لوحة المطبخ من نفس حسابك.',
        children: [
          if (appPreview)
            FilledButton(
              onPressed: () => context.pushNamed('cookSignIn'),
              child: const Text('دخول الطبّاخ'),
            ),
          TextButton(
            onPressed: () => context.pushNamed('kitchenApplication'),
            child: Text(appPreview ? 'طلب فتح مطبخ' : 'متابعة طلب فتح مطبخ'),
          ),
        ],
      ),
    ],
  );
}

class KitchenApplicationPage extends StatelessWidget {
  const KitchenApplicationPage({super.key});

  @override
  Widget build(BuildContext context) => DashboardScaffold(
    title: 'طلب فتح مطبخ',
    child: appPreview
        ? const _KitchenApplication()
        : SignedInGate(builder: (_) => const _KitchenApplication()),
  );
}

class _KitchenApplication extends ConsumerStatefulWidget {
  const _KitchenApplication();

  @override
  ConsumerState<_KitchenApplication> createState() =>
      _KitchenApplicationState();
}

class _KitchenApplicationState extends ConsumerState<_KitchenApplication> {
  String _cover = '';
  String _portrait = '';
  KitchenLocation? _location;

  Future<void> _openDashboard(ApiObject kitchen) async {
    if (appPreview && kitchen['cook_email'] != null) {
      context.goNamed('cookSignIn');
      return;
    }
    if (!appPreview && ref.read(sessionProvider).value?.isCook != true) {
      try {
        await ref.read(sessionProvider.notifier).refresh();
      } on Exception catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(apiMessage(error))));
        }
        return;
      }
    }
    if (mounted) {
      ref.invalidate(kitchenCatalogProvider);
      context.goNamed('cookDashboard');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(applicantKitchenProvider);
    return ref
        .watch(ownKitchenProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(ownKitchenProvider),
              child: Text(apiMessage(error)),
            ),
          ),
          data: (existing) {
            if (existing != null) {
              final status = existing['status'];
              final isPending = status == 'pending' || status == 'under_review';
              if (appPreview) {
                final phone = ref.watch(sessionProvider).value?.phone;
                final cookSession = ref.watch(previewCookSessionProvider).value;
                final canView =
                    ownsPreviewKitchen(existing, phone) ||
                    canLinkPreviewKitchen(existing, phone, cookSession) ||
                    canManagePreviewKitchen(existing, cookSession);
                if (!canView) {
                  return ListView(
                    padding: const EdgeInsets.all(AppDesign.pageGutter),
                    children: [
                      DashboardCard(
                        title: 'متابعة طلب فتح مطبخ',
                        subtitle:
                            'سجّل الدخول برقم التواصل المسجّل للمطبخ حتى تتابع طلبك.',
                        children: [
                          FilledButton(
                            onPressed: () => context.pushNamed('signIn'),
                            child: const Text('تسجيل الدخول'),
                          ),
                          TextButton(
                            onPressed: () => context.pushNamed('cookSignIn'),
                            child: const Text('دخول الطبّاخ'),
                          ),
                        ],
                      ),
                    ],
                  );
                }
              }
              return ListView(
                padding: const EdgeInsets.all(AppDesign.pageGutter),
                children: [
                  DashboardCard(
                    title: apiText(existing['name_ar']),
                    status: kitchenStatus(status),
                    subtitle: switch (status) {
                      'approved' => 'تم اعتماد مطبخك.',
                      'rejected' =>
                        'راجع بيانات طلبك وعدّلها قبل ما ترسله من جديد.',
                      'pending' || 'under_review' =>
                        appPreview
                            ? 'طلبك محفوظ بهالمتصفح. للاعتماد، افتح إدارة المعاينة وعيّن إيميل وكلمة سر للطباخ.'
                            : 'طلبك عند مشرف المنصة. بعد الاعتماد بيظهر إشعار بحسابك وبتقدر تدخل لوحة المطبخ.',
                      _ => null,
                    },
                    children: [
                      if (status == 'rejected' && existing['review'] is Map)
                        if (apiText(
                          apiObject(existing['review'])['notes'],
                        ).isNotEmpty)
                          Text(
                            'ملاحظة المراجعة · ${apiObject(existing['review'])['notes']}',
                          ),
                      if (status == 'approved')
                        FilledButton(
                          onPressed: () => _openDashboard(existing),
                          child: const Text('دخول لوحة المطبخ'),
                        ),
                      if (appPreview && isPending)
                        FilledButton(
                          onPressed: () => context.pushNamed('adminDashboard'),
                          child: const Text('إدارة المعاينة'),
                        ),
                      if (status == 'pending' || status == 'rejected')
                        TextButton(
                          onPressed: () =>
                              _KitchenProfile._edit(context, ref, existing),
                          child: const Text('تعديل الطلب'),
                        ),
                      if (appPreview) PreviewKitchenOwnerActions(existing),
                    ],
                  ),
                ],
              );
            }

            final cities = appPreview
                ? const AsyncData(<ApiObject>[previewCity])
                : ref.watch(citiesProvider);
            final options = cities.asData?.value ?? const <ApiObject>[];
            return DashboardForm(
              title: 'بيانات مطبخك',
              fields: [
                ..._kitchenFields(null),
                if (appPreview)
                  DashboardField(
                    'contact_phone',
                    'رقم التواصل',
                    initial: ref.read(sessionProvider).value?.phone ?? '',
                    limit: 25,
                    required: true,
                  ),
              ],
              options: options,
              optionLabel: 'المدينة',
              optionKey: 'city_id',
              optionRequired: true,
              optionValue: appPreview ? apiId(previewCity) : null,
              attachment: appPreview
                  ? kIsWeb
                        ? _KitchenPhotoFields(
                            portrait: _portrait,
                            onPortraitChanged: (value) => _portrait = value,
                            cover: _cover,
                            onCoverChanged: (value) => _cover = value,
                          )
                        : null
                  : options.isEmpty
                  ? null
                  : KitchenLocationField(
                      initial: _location,
                      onChanged: (location) => _location = location,
                    ),
              submitLabel: 'إرسال طلب فتح المطبخ',
              notice: cities.isLoading
                  ? const LinearProgressIndicator()
                  : options.isEmpty
                  ? TextButton.icon(
                      onPressed: () => ref.invalidate(citiesProvider),
                      icon: const BuyerGlyphIcon(BuyerGlyph.refresh, size: 18),
                      label: Text(
                        cities.hasError
                            ? 'تعذّر تحميل المدن. إعادة المحاولة'
                            : 'ما في مدن مفعّلة بالخادم حالياً. تحديث المدن',
                      ),
                    )
                  : const Text(
                      appPreview
                          ? 'طلب تجريبي. بعد الإرسال فيك تعتمد المطبخ من إدارة المعاينة بهالمتصفح.'
                          : 'بعد مراجعة طلبك، إشعار الاعتماد بيظهر بجرس الإشعارات. اسم المنطقة ووصفها بينحفظوا بنبذة المطبخ.',
                    ),
              onSave: (fields) => ref
                  .read(managementApiProvider)
                  .saveKitchen(
                    appPreview
                        ? {...fields, 'cover': _cover, 'portrait': _portrait}
                        : withKitchenLocation(fields, _location),
                    existing: false,
                  ),
              onSaved: () {
                ref.invalidate(ownKitchenProvider);
                if (appPreview) ref.invalidate(kitchenCatalogProvider);
              },
            );
          },
        );
  }
}

class _KitchenPhotoFields extends StatelessWidget {
  const _KitchenPhotoFields({
    required this.portrait,
    required this.onPortraitChanged,
    required this.cover,
    required this.onCoverChanged,
  });

  final String portrait;
  final ValueChanged<String> onPortraitChanged;
  final String cover;
  final ValueChanged<String> onCoverChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      PreviewPhotoField(
        label: 'الصورة الشخصية (اختياري)',
        photo: portrait,
        onChanged: onPortraitChanged,
        kind: PreviewPhotoKind.portrait,
      ),
      PreviewPhotoField(
        label: 'غلاف المطبخ (اختياري)',
        photo: cover,
        onChanged: onCoverChanged,
        kind: PreviewPhotoKind.cover,
      ),
    ],
  );
}

List<DashboardField> _kitchenFields(ApiObject? source) {
  final row = source == null || appPreview
      ? source
      : kitchenApplicationFields(source);
  return [
    DashboardField(
      'name_ar',
      'اسم المطبخ',
      initial: apiText(row?['name_ar']),
      required: true,
    ),
    DashboardField(
      'bio_ar',
      'نبذة عن المطبخ (اختياري)',
      initial: apiText(row?['bio_ar']),
      limit: 2000,
      maxLines: 4,
      hint: appPreview
          ? 'احكي عن أكلاتك وشو بيميّز مطبخك.'
          : 'عرّفي الزبائن عنك وعن أكلات مطبخك.',
    ),
    if (appPreview)
      DashboardField(
        'chef_bio_ar',
        'نبذة عنك (اختياري)',
        initial: apiText(row?['chef_bio_ar']),
        limit: 1000,
        maxLines: 4,
        hint: 'احكي قصتك وشلون بلّشتي بالطبخ.',
      ),
    DashboardField(
      'area_name_ar',
      'اسم المنطقة',
      initial: apiText(row?['area_name_ar']),
      required: true,
    ),
    DashboardField(
      'area_description_ar',
      'وصف المنطقة (اختياري)',
      initial: apiText(row?['area_description_ar']),
      limit: 500,
      maxLines: 3,
    ),
  ];
}

class _CookWorkspace extends ConsumerWidget {
  const _CookWorkspace();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kitchen = ref.watch(ownKitchenProvider);
    return kitchen.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: TextButton(
          onPressed: () => ref.invalidate(ownKitchenProvider),
          child: Text(apiMessage(error)),
        ),
      ),
      data: (row) {
        final profile = _KitchenProfile(row);
        if (row?['status'] != 'approved') return profile;
        final kitchenId = apiId(row!);
        var pending = 0;
        if (!appPreview) {
          ref.watch(cookOrderFeedProvider);
          final feed = managementRowsProvider(cookOrdersKey);
          pending = ref.watch(
            feed.select(
              (result) =>
                  result.value?.where((r) => r['status'] == 'placed').length ??
                  0,
            ),
          );
          ref.listen(feed, (before, after) {
            final previous = before?.value;
            if (previous == null ||
                !after.hasValue ||
                after.isLoading ||
                after.hasError ||
                ModalRoute.of(context)?.isCurrent != true)
              return;
            final ids = previous.map(apiId).toSet();
            final incoming = after.value!
                .where(
                  (r) => r['status'] == 'placed' && !ids.contains(apiId(r)),
                )
                .toList();
            if (incoming.isEmpty) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  incoming.length == 1
                      ? 'وصلك طلب جديد · ${apiText(incoming.first['order_number'])}'
                      : 'وصلتك ${incoming.length} طلبات جديدة',
                ),
              ),
            );
          });
        }
        return DashboardTabs(
          pendingOrders: pending,
          tabs: [
            ('المطبخ', BuyerGlyph.dailyCooking, profile),
            ('قائمة الأكل', BuyerGlyph.bakedPastries, _CookDishes(kitchenId)),
            if (appPreview)
              (
                'المواعيد',
                BuyerGlyph.calendar,
                CookPreorderSchedule(kitchenId),
              ),
            ('الطلبات', BuyerGlyph.orders, const _CookOrders()),
          ],
        );
      },
    );
  }
}

class _OpenSwitch extends StatefulWidget {
  const _OpenSwitch(this.open, this.onChanged);
  final bool open;
  final Future<void> Function(bool) onChanged;

  @override
  State<_OpenSwitch> createState() => _OpenSwitchState();
}

class _OpenSwitchState extends State<_OpenSwitch> {
  bool _saving = false;

  Future<void> _update(bool open) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onChanged(open);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(appPreview ? 'استقبال الطلبات' : 'فتح المطبخ'),
      subtitle: Text(
        _saving
            ? 'عم نحفظ التعديل…'
            : widget.open
            ? 'المطبخ مفتوح حالياً'
            : appPreview
            ? 'المطبخ مغلق حالياً'
            : 'المطبخ مغلق. افتحه لتقدر تقبل الطلبات.',
      ),
      value: widget.open,
      onChanged: _saving ? null : _update,
    ),
  );
}

class _WalletCard extends ConsumerWidget {
  const _WalletCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) => DashboardCard(
    title: 'محفظة المطبخ',
    children: [
      ref
          .watch(kitchenWalletProvider)
          .when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => const Text('تعذّر تحميل الرصيد.'),
            data: (balance) => Text(
              orderMoney(balance),
              style: AppDesign.arabic(22, weight: 800, color: AppDesign.brand),
            ),
          ),
      const Text(
        'عند قبول الطلب بيتأكد النظام إنّ الرصيد بيكفي للعمولة. الخصم بيصير عند التسليم.',
      ),
      TextButton.icon(
        onPressed: () => ref.invalidate(kitchenWalletProvider),
        icon: const BuyerGlyphIcon(BuyerGlyph.refresh, size: 18),
        label: const Text('تحديث الرصيد'),
      ),
    ],
  );
}

class _KitchenProfile extends ConsumerWidget {
  const _KitchenProfile(this.row);
  final ApiObject? row;

  static Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    ApiObject row,
  ) async {
    final api = ref.read(managementApiProvider);
    try {
      final cities = appPreview
          ? [previewCity]
          : await ref.read(citiesProvider.future);
      if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (cities.isEmpty) throw const ApiFailure('ما في مدن مفعّلة بالخادم.');
      var cover = apiText(row['cover']);
      var portrait = apiText(row['portrait']);
      var location = appPreview
          ? publicKitchenLocationFromRow(row)
          : kitchenLocationFromRow(row);
      var hours = parseKitchenHours(
        row['opens_at_minute'],
        row['closes_at_minute'],
      );
      final saved = await dashboardForm(
        context,
        title: appPreview ? 'تعديل بيانات المطبخ' : 'تعديل طلب المطبخ',
        options: cities,
        optionLabel: 'المدينة',
        optionKey: 'city_id',
        optionRequired: true,
        optionValue: row['city'] is Map ? apiId(apiObject(row['city'])) : null,
        fields: [
          ..._kitchenFields(row),
          if (appPreview)
            DashboardField(
              'average_prep_minutes',
              'متوسط التحضير بالدقائق (اختياري)',
              initial: row['average_prep_minutes']?.toString() ?? '',
              integer: true,
              minimum: 1,
              maximum: 1440,
              limit: 4,
            ),
        ],
        attachment: appPreview
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 9,
                children: [
                  if (kIsWeb) ...[
                    _KitchenPhotoFields(
                      portrait: portrait,
                      onPortraitChanged: (value) => portrait = value,
                      cover: cover,
                      onCoverChanged: (value) => cover = value,
                    ),
                    const Divider(),
                  ],
                  _KitchenHoursField(
                    initial: hours,
                    onChanged: (value) => hours = value,
                  ),
                  const Divider(),
                  KitchenLocationField(
                    initial: location,
                    onChanged: (value) => location = value,
                    publicLocation: true,
                  ),
                ],
              )
            : KitchenLocationField(
                initial: location,
                onChanged: (value) => location = value,
              ),
        onSave: (fields) => api.saveKitchen(
          appPreview
              ? {
                  ...fields,
                  'cover': cover,
                  'portrait': portrait,
                  'opens_at_minute': hours?.opensAt,
                  'closes_at_minute': hours?.closesAt,
                  'public_latitude': location?.latitude,
                  'public_longitude': location?.longitude,
                }
              : withKitchenLocation(fields, location),
          existing: true,
        ),
      );
      if (context.mounted && saved == true) {
        ref.invalidate(ownKitchenProvider);
        _refreshMenu(ref, apiId(row));
      }
    } on Exception catch (error) {
      if (context.mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(apiMessage(error))));
    }
  }

  Future<void> _setOpen(BuildContext context, WidgetRef ref, bool open) =>
      runAccountAction(context, () async {
        await ref.read(managementApiProvider).setKitchenOpen(open);
        if (!context.mounted) return;
        ref.invalidate(ownKitchenProvider);
        _refreshMenu(ref, apiId(row!));
      });

  static void _refreshMenu(WidgetRef ref, String kitchenId) {
    ref.invalidate(kitchenDetailsProvider(kitchenId));
    ref.invalidate(kitchenCatalogProvider);
  }

  Future<void> _chooseCuisines(BuildContext context, WidgetRef ref) async {
    final api = ref.read(managementApiProvider);
    try {
      final options = await ref.read(
        managementRowsProvider((ManagementList.cuisines, null)).future,
      );
      if (!context.mounted) return;
      final ids = (row?['cuisines'] as List? ?? const [])
          .map(apiObject)
          .map(apiId)
          .toSet();
      final selected = await showCheckoutSheet<Set<String>>(
        context,
        title: 'أنواع المطبخ',
        child: StatefulBuilder(
          builder: (context, update) => Column(
            children: [
              if (options.isEmpty)
                const Text('قائمة أنواع المطابخ فاضية حالياً.'),
              for (final option in options)
                CheckboxListTile(
                  value: ids.contains(apiId(option)),
                  title: Text(apiText(option['name_ar'])),
                  onChanged: (checked) => update(() {
                    if (checked == true) {
                      ids.add(apiId(option));
                    } else {
                      ids.remove(apiId(option));
                    }
                  }),
                ),
              FilledButton(
                onPressed: () => Navigator.pop(context, ids),
                child: const Text('حفظ الاختيار'),
              ),
            ],
          ),
        ),
      );
      if (!context.mounted || selected == null) return;
      await api.saveCuisines(selected);
      if (context.mounted) {
        _refreshMenu(ref, apiId(row!));
        ref.invalidate(ownKitchenProvider);
      }
    } on Exception catch (error) {
      if (context.mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(apiMessage(error))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = row?['status'];
    final profile = row == null ? null : kitchenApplicationFields(row!);
    final bio = apiText(profile?['bio_ar']);
    final chefBio = apiText(profile?['chef_bio_ar']);
    final hours = parseKitchenHours(
      profile?['opens_at_minute'],
      profile?['closes_at_minute'],
    );
    final prep = profile?['average_prep_minutes'];
    final canEdit =
        appPreview ||
        row == null ||
        status == 'pending' ||
        status == 'rejected';
    final user = ref.watch(sessionProvider).value;
    final approved =
        status == 'approved' && (appPreview || user?.isCook == true);
    final review = row?['review'] is Map
        ? apiObject(row!['review'])
        : const <String, dynamic>{};
    final city = row?['city'] is Map
        ? apiObject(row!['city'])
        : const <String, dynamic>{};
    final cover = apiText(row?['cover']);
    final location = [
      apiText(city['name_ar']),
      apiText(profile?['area_name_ar']),
    ].where((part) => part.isNotEmpty).join(' · ');
    final areaDescription = apiText(profile?['area_description_ar']);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DashboardIntro(
          title: row == null ? 'ابدأ مطبخك' : apiText(row!['name_ar']),
          detail: row == null
              ? 'قدّم طلب المطبخ للإدارة. بعد الاعتماد بتقدر تدير الأطباق والطلبات.'
              : appPreview
              ? 'مطبخ تجريبي · التعديلات محفوظة بهالجهاز'
              : kitchenStatus(status),
          glyph: BuyerGlyph.dailyCooking,
        ),
        const SizedBox(height: 14),
        DashboardCard(
          title: 'بيانات المطبخ',
          children: [
            if (cover.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(AppDesign.cardRadius),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 208),
                  child: AspectRatio(
                    aspectRatio: 2.5,
                    child: DesignPhoto(source: cover),
                  ),
                ),
              ),
            if (location.isNotEmpty)
              Row(
                spacing: 7,
                children: [
                  const BuyerGlyphIcon(BuyerGlyph.location, size: 18),
                  Expanded(child: Text(location)),
                ],
              ),
            if (areaDescription.isNotEmpty) Text(areaDescription),
            if (hours != null)
              Text(
                'ساعات العمل · ${formatKitchenTime(context, hours.opensAt)} – ${formatKitchenTime(context, hours.closesAt)}',
              ),
            if (prep is int && prep > 0) Text('متوسط التحضير · $prep دقيقة'),
            if (apiText(review['notes']).isNotEmpty)
              Text('ملاحظة المراجعة · ${apiText(review['notes'])}'),
            if (approved)
              _OpenSwitch(
                row?['is_open_now'] == true,
                (open) => _setOpen(context, ref, open),
              )
            else if (row?['is_open_now'] case final bool open)
              Text(open ? 'المطبخ مفتوح الآن' : 'المطبخ مغلق الآن'),
            Wrap(
              spacing: 8,
              children: [
                if (canEdit)
                  FilledButton(
                    onPressed: row == null
                        ? () => context.pushNamed('kitchenApplication')
                        : () => _edit(context, ref, row!),
                    child: Text(
                      row == null
                          ? 'تقديم طلب'
                          : appPreview
                          ? 'تعديل بيانات المطبخ'
                          : 'تعديل الطلب',
                    ),
                  ),
                if (appPreview && row?['cook_email'] != null)
                  TextButton(
                    onPressed: () => runAccountAction(context, () async {
                      await ref
                          .read(previewCookSessionProvider.notifier)
                          .signOut();
                    }),
                    child: const Text('خروج الطبّاخ'),
                  ),
                if (!appPreview)
                  TextButton(
                    onPressed: () => runAccountAction(context, () async {
                      await ref.read(sessionProvider.notifier).refresh();
                      if (context.mounted) ref.invalidate(ownKitchenProvider);
                    }),
                    child: const Text('تحديث الحالة'),
                  ),
              ],
            ),
            if (appPreview && row != null) PreviewKitchenOwnerActions(row!),
          ],
        ),
        if (row != null &&
            (bio.isNotEmpty || chefBio.isNotEmpty || appPreview)) ...[
          const SizedBox(height: 12),
          DashboardCard(
            title: 'نبذتك للزبائن',
            children: [
              if (chefBio.isNotEmpty) ...[
                Text('عنك', style: AppDesign.arabic(16, weight: 700)),
                Text(chefBio),
              ],
              if (bio.isNotEmpty) ...[
                Text('عن المطبخ', style: AppDesign.arabic(16, weight: 700)),
                Text(bio),
              ],
              if (bio.isEmpty && chefBio.isEmpty)
                const Text('ضيفي نبذة عنك وعن مطبخك من تعديل بيانات المطبخ.'),
            ],
          ),
        ],
        if (approved) ...[
          if (!appPreview) ...[const SizedBox(height: 12), const _WalletCard()],
          const SizedBox(height: 12),
          DashboardCard(
            title: 'قائمة المطبخ للزبائن',
            children: [
              Wrap(
                spacing: 8,
                children: [
                  FilledButton(
                    onPressed: () => context.pushNamed(
                      'kitchenDetails',
                      pathParameters: {'kitchenId': apiId(row!)},
                    ),
                    child: const Text('معاينة القائمة'),
                  ),
                  TextButton(
                    onPressed: () => context.pushNamed(
                      'kitchenInfo',
                      pathParameters: {'kitchenId': apiId(row!)},
                    ),
                    child: const Text('معاينة معلومات المطبخ'),
                  ),
                  if (!appPreview)
                    TextButton(
                      onPressed: () => runAccountAction(
                        context,
                        () => Clipboard.setData(
                          ClipboardData(text: _menuLink(apiId(row!))),
                        ),
                        success: 'تم النسخ.',
                      ),
                      child: Text(
                        kIsWeb || _appUrl.isNotEmpty
                            ? 'نسخ رابط القائمة'
                            : 'نسخ رمز المطبخ',
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          DashboardCard(
            title: 'أنواع المطبخ',
            subtitle: (row!['cuisines'] as List? ?? const [])
                .map(apiObject)
                .map((value) => apiText(value['name_ar']))
                .join(' · '),
            children: [
              TextButton(
                onPressed: () => _chooseCuisines(context, ref),
                child: const Text('تعديل الأنواع'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _KitchenHoursField extends StatefulWidget {
  const _KitchenHoursField({this.initial, required this.onChanged});

  final KitchenHours? initial;
  final ValueChanged<KitchenHours?> onChanged;

  @override
  State<_KitchenHoursField> createState() => _KitchenHoursFieldState();
}

class _KitchenHoursFieldState extends State<_KitchenHoursField> {
  late KitchenHours? _hours = widget.initial;

  Future<void> _pick() async {
    TimeOfDay time(int minutes) =>
        TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    final start = await showTimePicker(
      context: context,
      initialTime: time(_hours?.opensAt ?? 660),
      helpText: 'اختاري وقت بداية العمل',
    );
    if (!mounted || start == null) return;
    final end = await showTimePicker(
      context: context,
      initialTime: time(_hours?.closesAt ?? 1230),
      helpText: 'اختاري وقت نهاية العمل',
    );
    if (!mounted || end == null) return;
    final selected = parseKitchenHours(
      start.hour * 60 + start.minute,
      end.hour * 60 + end.minute,
    );
    if (selected == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('اختاري وقتين مختلفين لبداية ونهاية العمل.'),
        ),
      );
      return;
    }
    _change(selected);
  }

  void _change(KitchenHours? hours) {
    setState(() => _hours = hours);
    widget.onChanged(hours);
  }

  @override
  Widget build(BuildContext context) {
    final hours = _hours;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hours != null)
          Text(
            '${formatKitchenTime(context, hours.opensAt)} – ${formatKitchenTime(context, hours.closesAt)}',
            style: AppDesign.arabic(16, weight: 700),
          ),
        OutlinedButton.icon(
          onPressed: _pick,
          icon: const BuyerGlyphIcon(BuyerGlyph.clock, size: 18),
          label: Text(
            hours == null ? 'تحديد ساعات العمل (اختياري)' : 'تعديل ساعات العمل',
          ),
        ),
        if (hours != null)
          TextButton(
            onPressed: () => _change(null),
            child: const Text('إزالة ساعات العمل'),
          ),
      ],
    );
  }
}

const _appUrl = String.fromEnvironment('PUBLIC_APP_URL');

String _menuLink(String id) {
  final base = _appUrl.isNotEmpty
      ? Uri.tryParse(_appUrl)
      : kIsWeb
      ? Uri.base
      : null;
  return base?.replace(fragment: '/kitchens/$id').toString() ?? id;
}

class _CookDishes extends ConsumerWidget {
  const _CookDishes(this.kitchenId);
  final String kitchenId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = managementRowsProvider((ManagementList.dishes, null));
    final api = ref.watch(managementApiProvider);
    void reload() {
      ref.invalidate(provider);
      ref.invalidate(kitchenDetailsProvider(kitchenId));
      ref.invalidate(kitchenCatalogProvider);
    }

    Future<void> edit([ApiObject? dish]) async {
      try {
        List<ApiObject> categories;
        try {
          categories = await ref.read(
            managementRowsProvider((ManagementList.categories, null)).future,
          );
        } on Exception {
          // Categories are optional. Preserve an existing selection on edits.
          categories = [
            if (dish?['category'] case final ApiObject category) category,
          ];
        }
        if (!context.mounted || ModalRoute.of(context)?.isCurrent != true)
          return;
        var photo = apiText(dish?['photo']);
        final saved = await dashboardForm(
          context,
          title: dish == null ? 'إضافة طبق' : 'تعديل الطبق',
          fields: [
            DashboardField(
              'name_ar',
              'اسم الطبق',
              initial: apiText(dish?['name_ar']),
              required: true,
            ),
            DashboardField(
              'description_ar',
              'تفاصيل الطبق (اختياري)',
              initial: apiText(dish?['description_ar']),
              limit: 2000,
              maxLines: 4,
              hint: 'مثلاً المكوّنات، حجم الحصّة، أو شو بيجي مع الطبق.',
            ),
            DashboardField(
              'price',
              'السعر بالليرة السورية',
              initial: dish == null ? '' : '${apiMoney(dish['price'])}',
              integer: true,
              required: true,
              limit: 12,
            ),
            DashboardField(
              'prep_minutes',
              'وقت التحضير بالدقائق (اختياري)',
              initial: dish?['prep_minutes']?.toString() ?? '',
              integer: true,
              minimum: appPreview ? 1 : 0,
              maximum: 1440,
              limit: 4,
            ),
          ],
          options: categories,
          optionLabel: 'تصنيف الطبق',
          optionKey: 'category_id',
          optionValue: dish?['category'] is Map
              ? apiId(apiObject(dish!['category']))
              : null,
          active: dish == null || dish['is_active'] == true,
          attachment: appPreview && kIsWeb
              ? PreviewPhotoField(
                  label: 'صورة الطبق (اختياري)',
                  photo: photo,
                  onChanged: (value) => photo = value,
                )
              : null,
          onSave: (fields) async {
            if (appPreview) fields['photo'] = photo;
            if (!appPreview && dish != null) {
              final original = {
                ...dish,
                'price': apiMoney(dish['price']),
                'category_id': dish['category'] is Map
                    ? apiId(apiObject(dish['category']))
                    : null,
              };
              fields.removeWhere((key, value) => original[key] == value);
              if (fields.isEmpty) return;
            }
            await api.saveDish(dish == null ? '' : apiId(dish), fields);
          },
        );
        if (context.mounted && saved == true) reload();
      } on Exception catch (error) {
        if (context.mounted)
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(apiMessage(error))));
      }
    }

    Future<void> remove(ApiObject row) async {
      final confirmed = await confirmCheckoutAction(
        context,
        title: 'حذف الطبق',
        message: 'بدك تحذف ${apiText(row['name_ar'])} من القائمة؟',
        confirmLabel: 'حذف',
        backLabel: 'رجوع',
        actionColor: AppDesign.danger,
      );
      if (!context.mounted || !confirmed) return;
      await runAccountAction(context, () async {
        await api.deleteDish(apiId(row));
        if (context.mounted) reload();
      }, success: 'تم حذف الطبق.');
    }

    return DashboardList(
      result: ref.watch(provider),
      reload: reload,
      empty: 'ما ضفت أطباق لهلق.',
      header: DashboardIntro(
        title: 'قائمة الأكل',
        detail: 'عدّل أطباقك وأضف التفاصيل اللي بدك الزبائن يشوفوها.',
        glyph: BuyerGlyph.bakedPastries,
        action: TextButton.icon(
          onPressed: edit,
          icon: const BuyerGlyphIcon(BuyerGlyph.plus, size: 18),
          label: const Text('إضافة طبق'),
        ),
      ),
      item: (row) => DashboardCard(
        title: apiText(row['name_ar']),
        status: row['is_active'] == true ? 'ظاهر' : 'مخفي',
        subtitle: apiText(row['description_ar']),
        children: [
          if (apiText(row['photo']).isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SizedBox.square(
                dimension: 70,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: DesignPhoto(source: apiText(row['photo'])),
                ),
              ),
            ),
          if (row['prep_minutes'] case final int minutes)
            Text('وقت التحضير · $minutes دقيقة'),
          Text(orderMoney(apiMoney(row['price']))),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => edit(row),
                child: const Text('تعديل'),
              ),
              TextButton(
                onPressed: () => remove(row),
                child: const Text(
                  'حذف',
                  style: TextStyle(color: AppDesign.danger),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CookOrders extends ConsumerStatefulWidget {
  const _CookOrders();
  @override
  ConsumerState<_CookOrders> createState() => _CookOrdersState();
}

class _CookOrdersState extends ConsumerState<_CookOrders> {
  final _busy = <String>{};
  static const _list = cookOrdersKey;

  void _reload() {
    ref.invalidate(managementRowsProvider(_list));
    if (appPreview) {
      ref.invalidate(ordersProvider);
    } else {
      ref.invalidate(kitchenWalletProvider);
    }
  }

  Future<void> _move(ApiObject row, String action, {ApiObject? fields}) async {
    final id = apiId(row);
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    await runAccountAction(context, () async {
      try {
        await ref
            .read(managementApiProvider)
            .moveOrder(id, action, fields: fields);
      } finally {
        if (mounted) _reload();
      }
    });
    if (mounted) setState(() => _busy.remove(id));
  }

  Future<void> _accept(ApiObject row) async {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final api = ref.read(managementApiProvider);
    final saved = await dashboardForm(
      context,
      title: 'قبول الطلب',
      submitLabel: appPreview ? 'قبول الطلب وتثبيت الوقت' : 'تأكيد القبول',
      fields: [
        DashboardField(
          'prep_minutes',
          appPreview
              ? 'قديش بدو الطلب لحتى يجهز؟ (دقيقة)'
              : 'وقت التحضير بالدقائق (اختياري)',
          initial: row['prep_minutes']?.toString() ?? '',
          integer: true,
          required: appPreview,
          minimum: appPreview ? 1 : 0,
          maximum: 1440,
          limit: 4,
        ),
      ],
      onSave: (fields) async {
        try {
          await api.moveOrder(apiId(row), 'accept', fields: fields);
        } on Exception {
          if (mounted) _reload();
          rethrow;
        }
      },
    );
    if (mounted && saved == true) _reload();
  }

  Future<void> _reject(ApiObject row) async {
    final reason = await editCheckoutText(
      context,
      title: 'رفض الطلب',
      label: 'السبب (اختياري)',
      action: 'رفض الطلب',
      maxLength: 500,
    );
    if (mounted && reason != null)
      await _move(row, 'reject', fields: {'reason': reason});
  }

  @override
  Widget build(BuildContext context) {
    final provider = managementRowsProvider(_list);
    final open =
        appPreview ||
        ref.watch(ownKitchenProvider).value?['is_open_now'] == true;
    return DashboardList(
      result: ref.watch(provider),
      reload: _reload,
      empty: 'ما في طلبات وصلت للمطبخ بعد.',
      header: DashboardIntro(
        title: appPreview ? 'طلبات المعاينة' : 'طلبات المطبخ',
        detail: appPreview
            ? 'حدّد وقت التحضير وغيّر الحالة لما يجهز الطلب فعلياً بالمعاينة.'
            : open
            ? 'الطلبات بتتحدّث تلقائياً كل 5 ثوانٍ واللوحة مفتوحة.'
            : 'المطبخ مغلق. افتحه من تبويب المطبخ لتقدر تقبل طلبات.',
        glyph: BuyerGlyph.orders,
        action: TextButton.icon(
          onPressed: _reload,
          icon: const BuyerGlyphIcon(BuyerGlyph.refresh, size: 18),
          label: const Text('تحديث الطلبات'),
        ),
      ),
      item: (row) {
        final busy = _busy.contains(apiId(row));
        final status = row['status'];
        final scheduledStart = DateTime.tryParse(
          apiText(row['scheduled_start']),
        );
        final scheduledEnd = DateTime.tryParse(apiText(row['scheduled_end']));
        final customer = row['customer'] is Map
            ? apiObject(row['customer'])
            : const <String, dynamic>{};
        return DashboardCard(
          title: apiText(row['order_number']),
          status: cookOrderStatus(status),
          children: [
            if (appPreview && apiText(row['kitchen_name']).isNotEmpty)
              Text(apiText(row['kitchen_name'])),
            if (row['placed_at'] case final String date)
              if (DateTime.tryParse(date) case final time?)
                Text(orderDate(context, time.toLocal())),
            if (scheduledStart != null)
              Text(
                'موعد التوصيل · ${orderWindow(context, scheduledStart.toLocal(), scheduledEnd?.toLocal())}',
                style: const TextStyle(
                  color: AppDesign.brand,
                  fontWeight: FontWeight.w700,
                ),
              ),
            if (row['address'] case final ApiObject address)
              Text(
                [
                  apiText(address['city_name_ar']),
                  apiText(address['street_text']),
                  apiText(address['building_notes']),
                ].where((part) => part.isNotEmpty).join(' · '),
              ),
            if (customer.isNotEmpty)
              Text(
                [
                  apiText(customer['name']),
                  apiText(customer['phone']),
                ].where((value) => value.isNotEmpty).join(' · '),
              ),
            for (final item in apiRows(row['items'] ?? []))
              Text(
                "${item['quantity']} × ${apiText(item['name_ar'])}${apiText(item['notes']).isEmpty ? '' : ' · ${apiText(item['notes'])}'}",
              ),
            if (apiText(row['customer_notes']).isNotEmpty)
              Text(apiText(row['customer_notes'])),
            if (row['kitchen_payable'] != null)
              Text(
                'قيمة أطباق المطبخ · ${orderMoney(apiMoney(row['kitchen_payable']))}',
              ),
            if (row['delivery_fee'] != null)
              Text(
                'أجرة التوصيل · ${orderMoney(apiMoney(row['delivery_fee']))}',
              ),
            Text('الإجمالي · ${orderMoney(apiMoney(row['total']))}'),
            if (status == 'accepted' || status == 'preparing')
              if (DateTime.tryParse(apiText(row['estimated_ready_at']))
                  case final ready?)
                Text(
                  'موعد الجاهزية المتوقع · ${orderDate(context, ready.toLocal())}',
                ),
            if (status == 'placed')
              Wrap(
                spacing: 8,
                children: [
                  FilledButton(
                    onPressed: busy || !open ? null : () => _accept(row),
                    child: const Text('قبول الطلب'),
                  ),
                  OutlinedButton(
                    onPressed: busy ? null : () => _reject(row),
                    child: const Text('رفض الطلب'),
                  ),
                ],
              ),
            if (status == 'accepted' || status == 'preparing')
              FilledButton(
                onPressed: busy
                    ? null
                    : () => _move(
                        row,
                        'status',
                        fields: {
                          'status': status == 'accepted'
                              ? 'preparing'
                              : 'ready_for_pickup',
                        },
                      ),
                child: Text(
                  status == 'accepted' ? 'بدء التحضير' : 'جاهز للاستلام',
                ),
              ),
            if (appPreview &&
                (status == 'ready_for_pickup' || status == 'picked_up'))
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => _move(
                        row,
                        'status',
                        fields: {
                          'status': status == 'ready_for_pickup'
                              ? 'picked_up'
                              : 'delivered',
                        },
                      ),
                child: Text(
                  status == 'ready_for_pickup'
                      ? 'تسليم للمندوب (معاينة)'
                      : 'تأكيد التوصيل (معاينة)',
                ),
              ),
          ],
        );
      },
    );
  }
}
