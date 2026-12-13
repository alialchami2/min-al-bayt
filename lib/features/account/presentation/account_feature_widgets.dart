import 'package:flutter/material.dart';

import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';

class AccountPanel extends StatelessWidget {
  const AccountPanel({
    super.key,
    required this.child,
    this.color = AppDesign.card,
  });

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => DesignSurface(
    color: color,
    border: color == AppDesign.card ? AppDesign.outline : null,
    radius: AppDesign.largeRadius,
    child: Padding(padding: const EdgeInsets.all(18), child: child),
  );
}

class AccountFeatureIntro extends StatelessWidget {
  const AccountFeatureIntro({
    super.key,
    required this.glyph,
    required this.title,
    required this.description,
    this.background = AppDesign.softGreen,
  });

  final BuyerGlyph glyph;
  final String title;
  final String description;
  final Color background;

  @override
  Widget build(BuildContext context) => AccountPanel(
    color: background,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: AppDesign.card,
          child: BuyerGlyphIcon(glyph, color: AppDesign.brand, size: 23),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 5,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                description,
                style: const TextStyle(color: AppDesign.mutedInk, height: 1.45),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

InputDecoration accountField(String label) => InputDecoration(
  labelText: label,
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppDesign.cardRadius),
  ),
);
