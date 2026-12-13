import 'package:flutter/material.dart';

import '../../../design/app_design.dart';
import '../domain/catalog.dart';

class CatalogCategoryRail extends StatelessWidget {
  const CatalogCategoryRail({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  final FoodCategory? selected;
  final ValueChanged<FoodCategory?> onSelect;

  @override
  Widget build(BuildContext context) {
    final extraText = (MediaQuery.textScalerOf(context).scale(14) - 14)
        .clamp(0, double.infinity)
        .toDouble();
    return SizedBox(
      height: 108 + extraText * 2.5,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: FoodCategory.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, index) {
          final category = FoodCategory.values[index];
          final active = selected == category;
          return SizedBox(
            width: 77 + extraText * 1.8,
            child: Semantics(
              selected: active,
              button: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppDesign.cardRadius),
                onTap: () => onSelect(active ? null : category),
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 75,
                      height: 75,
                      padding: const EdgeInsets.all(1),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: active
                            ? AppDesign.softGreen
                            : AppDesign.selectedSurface,
                        border: Border.all(
                          color: active
                              ? AppDesign.brandLight
                              : Colors.transparent,
                        ),
                      ),
                      child: Image.asset(
                        'assets/categories/${category.id}.png',
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      category.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.12,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w700,
                        color: active ? AppDesign.brand : AppDesign.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
