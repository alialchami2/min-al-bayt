import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/location/geo_point.dart';
import '../../../core/network/backend_api.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../checkout/application/checkout_provider.dart';
import '../../checkout/domain/order.dart';
import '../../checkout/presentation/checkout_widgets.dart';
import '../../checkout/presentation/delivery_location_field.dart';
import '../application/addresses_provider.dart';
import 'session_pages.dart';

class AddressesPage extends StatelessWidget {
  const AddressesPage({super.key, this.choose = false});

  final bool choose;

  @override
  Widget build(BuildContext context) => AccountScreen(
    title: choose ? 'اختار عنوان التوصيل' : 'عناويني المحفوظة',
    child: SignedInGate(builder: (_) => _AddressList(choose: choose)),
  );
}

class _AddressList extends ConsumerStatefulWidget {
  const _AddressList({required this.choose});
  final bool choose;
  @override
  ConsumerState<_AddressList> createState() => _AddressListState();
}

class _AddressListState extends ConsumerState<_AddressList> {
  bool _busy = false;

  Future<void> _openForm([ApiObject? address]) async {
    if (_busy) return;
    final saved = await showModalBottomSheet<ApiObject>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: AppDesign.maxContentWidth),
      builder: (context) => _AddressForm(address: address),
    );
    if (!mounted || saved == null) return;
    ref.invalidate(addressesProvider);
    final checkout = ref.read(checkoutProvider.notifier);
    if (widget.choose) {
      checkout.setDeliveryAddress(deliveryAddress(saved));
      context.pop();
    } else {
      checkout.updateSavedAddress(deliveryAddress(saved));
    }
  }

  Future<void> _remove(ApiObject row) async {
    if (_busy) return;
    final approved = await confirmCheckoutAction(
      context,
      title: 'حذف العنوان',
      message: 'بدك تحذف هالعنوان من عناوينك المحفوظة؟',
      confirmLabel: 'حذف',
      backLabel: 'رجوع',
      actionColor: AppDesign.danger,
    );
    if (!mounted || !approved || _busy) return;
    setState(() => _busy = true);
    try {
      final id = apiId(row);
      await ref
          .read(backendApiProvider)
          .request(
            'DELETE',
            '/me/addresses/${apiPath(id)}',
            authenticated: true,
          );
      if (mounted) {
        ref.invalidate(addressesProvider);
        ref.read(checkoutProvider.notifier).removeSavedAddress(id);
      }
    } on Exception catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(apiMessage(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(addressesProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(addressesProvider),
            child: Text(apiMessage(error)),
          ),
        ),
        data: (rows) => ListView(
          padding: const EdgeInsets.all(18),
          children: [
            FilledButton.icon(
              onPressed: _busy ? null : _openForm,
              icon: const BuyerGlyphIcon(BuyerGlyph.plus),
              label: const Text('إضافة عنوان'),
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty) const Text('ما عندك عناوين محفوظة بعد.'),
            for (final row in rows) ...[
              DesignSurface(
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(AppDesign.cardRadius),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    onTap: widget.choose
                        ? () {
                            ref
                                .read(checkoutProvider.notifier)
                                .setDeliveryAddress(deliveryAddress(row));
                            context.pop();
                          }
                        : () => _openForm(row),
                    leading: const BuyerGlyphIcon(BuyerGlyph.location),
                    title: Text(
                      deliveryAddress(row).label,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      [
                        if (deliveryAddress(row).cityName.isNotEmpty)
                          deliveryAddress(row).cityName,
                        apiText(row['street_text']),
                        if (row['is_default'] == true) 'العنوان الافتراضي',
                      ].join(' · '),
                    ),
                    trailing: widget.choose
                        ? const BuyerGlyphIcon(BuyerGlyph.forward)
                        : IconButton(
                            tooltip: 'حذف العنوان',
                            onPressed: _busy ? null : () => _remove(row),
                            icon: const BuyerGlyphIcon(
                              BuyerGlyph.trash,
                              color: AppDesign.danger,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      );
}

class _AddressForm extends ConsumerStatefulWidget {
  const _AddressForm({this.address});
  final ApiObject? address;
  @override
  ConsumerState<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends ConsumerState<_AddressForm> {
  final _form = GlobalKey<FormState>();
  late final _label = TextEditingController(
    text: apiText(widget.address?['label']),
  );
  late final _street = TextEditingController(
    text: widget.address?['street_text'] == DeliveryAddress.pinOnlyArea
        ? ''
        : apiText(widget.address?['street_text']),
  );
  late final _building = TextEditingController(
    text: apiText(widget.address?['building_notes']),
  );
  GeoPoint? _location;
  late String? _city = widget.address?['city'] is Map
      ? apiId(apiObject(widget.address!['city']))
      : null;
  late bool _default = widget.address?['is_default'] == true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in [_label, _street, _building]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save(String cityId) async {
    if (_busy || !_form.currentState!.validate()) return;
    _form.currentState!.save();
    final location = _location!;
    setState(() {
      _busy = true;
      _error = null;
    });
    final id = apiText(widget.address?['public_id']);
    final street = _street.text.trim();
    final building = _building.text.trim();
    final label = _label.text.trim();
    final fields = <String, dynamic>{
      'city_id': cityId,
      'street_text': street.isEmpty ? DeliveryAddress.pinOnlyArea : street,
      'latitude': location.latitude,
      'longitude': location.longitude,
      'building_notes': building.isEmpty ? null : building,
      'label': label.isEmpty ? null : label,
      if (_default) 'is_default': true,
    };
    if (widget.address case final current?) {
      final original = {
        ...current,
        'city_id': current['city'] is Map
            ? apiId(apiObject(current['city']))
            : null,
        'latitude': double.tryParse('${current['latitude']}'),
        'longitude': double.tryParse('${current['longitude']}'),
      };
      fields.removeWhere((key, value) => original[key] == value);
      if (fields.isEmpty) {
        Navigator.pop(context, current);
        return;
      }
    }
    try {
      final row = await ref
          .read(backendApiProvider)
          .object(
            id.isEmpty ? 'POST' : 'PATCH',
            id.isEmpty ? '/me/addresses' : '/me/addresses/${apiPath(id)}',
            authenticated: true,
            body: fields,
          );
      if (mounted) Navigator.pop(context, row);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = apiMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cities = ref.watch(citiesProvider);
    final available = cities.asData?.value ?? const <ApiObject>[];
    final selected = available.where((row) => apiId(row) == _city).firstOrNull;
    final automaticCity =
        available.length == 1 && (_city == null || selected != null)
        ? available.single
        : null;
    final resolvedCity = selected ?? automaticCity;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          22,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              const Text(
                'عنوان التوصيل',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              DeliveryLocationField(
                initial: parseGeoPoint(
                  widget.address?['latitude'],
                  widget.address?['longitude'],
                ),
                enabled: !_busy,
                onSaved: (value) => _location = value,
              ),
              cities.when(
                loading: () => const LinearProgressIndicator(),
                error: (error, _) => TextButton(
                  onPressed: () => ref.invalidate(citiesProvider),
                  child: Text(apiMessage(error)),
                ),
                data: (cities) {
                  if (cities.isEmpty) {
                    return TextButton.icon(
                      onPressed: () => ref.invalidate(citiesProvider),
                      icon: const BuyerGlyphIcon(BuyerGlyph.refresh, size: 18),
                      label: const Text(
                        'ما في مدن مفعّلة بالخادم حالياً. تحديث المدن',
                      ),
                    );
                  }
                  if (automaticCity != null) {
                    return Text(
                      'المدينة · ${apiText(automaticCity['name_ar'])}',
                    );
                  }
                  return DropdownButtonFormField<String>(
                    initialValue: selected == null ? null : apiId(selected),
                    decoration: InputDecoration(labelText: 'المدينة'),
                    isExpanded: true,
                    items: [
                      for (final row in cities)
                        DropdownMenuItem(
                          value: apiId(row),
                          child: Text(apiText(row['name_ar'])),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _city = value),
                  );
                },
              ),
              DeliveryAddressDetails(
                children: [
                  TextFormField(
                    controller: _label,
                    enabled: !_busy,
                    maxLength: 40,
                    decoration: const InputDecoration(labelText: 'اسم العنوان'),
                  ),
                  TextFormField(
                    controller: _street,
                    enabled: !_busy,
                    maxLength: 300,
                    decoration: const InputDecoration(
                      labelText: 'المنطقة والشارع',
                    ),
                  ),
                  TextFormField(
                    controller: _building,
                    enabled: !_busy,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      labelText: 'البناء والطابق',
                    ),
                  ),
                  CheckboxListTile(
                    value: _default,
                    onChanged: widget.address?['is_default'] == true || _busy
                        ? null
                        : (value) => setState(() => _default = value ?? false),
                    title: const Text('عنوان افتراضي'),
                  ),
                ],
              ),
              if (_error case final message?)
                Text(message, style: const TextStyle(color: AppDesign.danger)),
              FilledButton(
                onPressed: _busy || resolvedCity == null
                    ? null
                    : () => _save(apiId(resolvedCity)),
                child: const Text('حفظ العنوان'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
