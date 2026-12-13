import 'package:flutter/material.dart';

import '../../../core/location/map_links.dart';
import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../checkout/presentation/checkout_widgets.dart';
import '../domain/kitchen_details.dart';

String formatKitchenTime(BuildContext context, int minute) =>
    MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay(hour: minute ~/ 60, minute: minute % 60));

class KitchenFacts extends StatelessWidget {
  const KitchenFacts(this.kitchen, {super.key});

  final KitchenDetails kitchen;

  Future<void> _openMap(BuildContext context, String query) async {
    try {
      final opened = await openGoogleMaps(query);
      if (opened) return;
    } on Exception {
      // The address stays available when the device cannot open a map.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذّر فتح الخريطة.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final address = kitchen.address.trim();
    final point = kitchen.publicLocation;
    final hours = kitchen.workingHours;
    final legacyHours = kitchen.about?.workingHours.trim() ?? '';
    final prep = kitchen.averagePreparationMinutes;
    final delivery = kitchen.deliveryTimeLabel;
    final facts = <(BuyerGlyph, String, String)>[
      if (hours != null) ...[
        (
          BuyerGlyph.clock,
          'بداية العمل',
          formatKitchenTime(context, hours.opensAt),
        ),
        (
          BuyerGlyph.clock,
          'نهاية العمل',
          formatKitchenTime(context, hours.closesAt),
        ),
      ] else if (legacyHours.isNotEmpty)
        (BuyerGlyph.clock, 'ساعات العمل', legacyHours),
      if (prep != null)
        (BuyerGlyph.dailyCooking, 'متوسط التحضير', 'حوالي $prep دقيقة'),
      if (delivery != null)
        (BuyerGlyph.bicycle, 'وقت التوصيل المتوقع', delivery),
      if (kitchen.deliveryFee > 0)
        (BuyerGlyph.cash, 'أجرة التوصيل', orderMoney(kitchen.deliveryFee)),
      if (kitchen.distanceKm > 0)
        (BuyerGlyph.distance, 'المسافة', '${kitchen.distanceKm} كم'),
    ];
    if (address.isEmpty && point == null && facts.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (address.isNotEmpty || point != null)
          DesignSurface(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 11,
                children: [
                  const _FactIcon(BuyerGlyph.location),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          'الموقع',
                          style: AppDesign.arabic(19, weight: 800),
                        ),
                        if (address.isNotEmpty)
                          Text(
                            address,
                            style: AppDesign.arabic(
                              16,
                              color: AppDesign.mutedInk,
                            ),
                          ),
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            alignment: AlignmentDirectional.centerStart,
                          ),
                          onPressed: () => _openMap(
                            context,
                            point == null
                                ? address
                                : '${point.latitude},${point.longitude}',
                          ),
                          child: Text(
                            point == null
                                ? 'ابحث عن العنوان على الخريطة'
                                : 'عرض الموقع على الخريطة',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (facts.isNotEmpty)
          DesignSurface(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'أوقات المطبخ والتوصيل',
                    style: AppDesign.arabic(20, weight: 800),
                  ),
                  for (final (index, (icon, label, value))
                      in facts.indexed) ...[
                    if (index > 0)
                      const Divider(height: 1, color: AppDesign.outline),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        spacing: 10,
                        children: [
                          _FactIcon(icon),
                          Expanded(
                            child: Text(label, style: AppDesign.arabic(16)),
                          ),
                          Flexible(
                            child: SizedBox(
                              width: double.infinity,
                              child: Text(
                                value,
                                textAlign: TextAlign.end,
                                style: AppDesign.arabic(
                                  16,
                                  weight: 700,
                                  color: AppDesign.brand,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _FactIcon extends StatelessWidget {
  const _FactIcon(this.glyph);

  final BuyerGlyph glyph;

  @override
  Widget build(BuildContext context) => DesignSurface(
    color: AppDesign.softGreen,
    radius: 11,
    border: null,
    child: SizedBox.square(
      dimension: 34,
      child: BuyerGlyphIcon(glyph, color: AppDesign.brand, size: 19),
    ),
  );
}
