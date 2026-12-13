import 'package:flutter/material.dart';

import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../domain/kitchen_details.dart';

class KitchenAboutDetails extends StatelessWidget {
  const KitchenAboutDetails({super.key, required this.about});

  final KitchenAbout about;

  @override
  Widget build(BuildContext context) {
    final hasStory =
        about.headline.isNotEmpty ||
        about.description.isNotEmpty ||
        about.ingredientsNote.isNotEmpty ||
        about.preparationNote.isNotEmpty;
    final hasLargeOrders = about.largeOrderNotice.isNotEmpty;
    final hasStandards = about.standards.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasStory)
          DesignSurface(
            color: AppDesign.inset,
            child: Padding(
              padding: const EdgeInsets.all(17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (about.headline.isNotEmpty)
                    _AboutHeading(
                      icon: const BuyerGlyphIcon(
                        BuyerGlyph.dailyCooking,
                        size: 21,
                      ),
                      title: about.headline,
                    ),
                  if (about.description.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(
                        top: about.headline.isEmpty ? 0 : 10,
                      ),
                      child: Text(
                        about.description,
                        style: AppDesign.arabic(
                          15,
                          color: AppDesign.mutedInk,
                          height: 1.6,
                        ),
                      ),
                    ),
                  if (about.ingredientsNote.isNotEmpty ||
                      about.preparationNote.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (about.ingredientsNote.isNotEmpty)
                            _AboutChip(
                              label: about.ingredientsNote,
                              icon: const BuyerGlyphIcon(
                                BuyerGlyph.leaf,
                                size: 15,
                                color: AppDesign.brand,
                              ),
                            ),
                          if (about.preparationNote.isNotEmpty)
                            _AboutChip(
                              label: about.preparationNote,
                              icon: const BuyerGlyphIcon(
                                BuyerGlyph.favorites,
                                size: 15,
                              ),
                              color: AppDesign.featured,
                              background: AppDesign.softAmber,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (hasStory && (hasStandards || hasLargeOrders))
          const SizedBox(height: 14),
        if (hasStandards || hasLargeOrders)
          DesignSurface(
            child: Padding(
              padding: const EdgeInsets.all(17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (hasStandards) ...[
                    Row(
                      children: [
                        const Expanded(
                          child: _AboutHeading(
                            icon: BuyerGlyphIcon(BuyerGlyph.care, size: 21),
                            title: 'معايير النظافة والطهي المنزلي',
                          ),
                        ),
                        if (about.standardsLabel.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 100),
                            child: _AboutChip(label: about.standardsLabel),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      about.standards,
                      style: AppDesign.arabic(
                        15,
                        color: AppDesign.mutedInk,
                        height: 1.6,
                      ),
                    ),
                  ],
                  if (hasLargeOrders) ...[
                    if (hasStandards) const SizedBox(height: 17),
                    _AboutDetail(
                      title: 'الطلبيات الكبيرة',
                      value: about.largeOrderNotice,
                      icon: const BuyerGlyphIcon(
                        BuyerGlyph.orders,
                        size: 18,
                        color: AppDesign.brand,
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

class _AboutHeading extends StatelessWidget {
  const _AboutHeading({required this.title, required this.icon});

  final String title;
  final Widget icon;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      icon,
      const SizedBox(width: 8),
      Flexible(child: Text(title, style: AppDesign.arabic(18, weight: 700))),
    ],
  );
}

class _AboutChip extends StatelessWidget {
  const _AboutChip({
    required this.label,
    this.icon,
    this.color = AppDesign.brand,
    this.background = AppDesign.softGreen,
  });

  final String label;
  final Widget? icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => DesignSurface(
    color: background,
    border: null,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon case final leading?) ...[leading, const SizedBox(width: 5)],
          Flexible(
            child: Text(
              label,
              style: AppDesign.arabic(12, weight: 650, color: color),
            ),
          ),
        ],
      ),
    ),
  );
}

class _AboutDetail extends StatelessWidget {
  const _AboutDetail({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final Widget icon;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      icon,
      const SizedBox(width: 7),
      Flexible(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppDesign.arabic(14, weight: 700)),
            const SizedBox(height: 3),
            Text(value, style: AppDesign.arabic(13, color: AppDesign.mutedInk)),
          ],
        ),
      ),
    ],
  );
}
