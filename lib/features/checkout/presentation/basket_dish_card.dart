import 'package:flutter/material.dart';

import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../../design/dish_card_frame.dart';
import '../../kitchen/presentation/kitchen_widgets.dart';
import '../domain/order.dart';

class BasketDishCard extends StatelessWidget {
  const BasketDishCard({
    super.key,
    required this.line,
    required this.onChange,
    this.onNote,
  });

  final BasketLine line;
  final ValueChanged<int>? onChange;
  final VoidCallback? onNote;

  @override
  Widget build(BuildContext context) {
    final dish = line.dish;
    final description = dish.description.trim();
    final removing = line.quantity == 1;
    final change = onChange;
    return DishCardFrame(
      photo: dish.photo,
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          Text(dish.title, style: AppDesign.arabic(19, weight: 800)),
          if (description.isNotEmpty)
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppDesign.arabic(14, color: AppDesign.mutedInk),
            ),
        ],
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              DishPrice(line.total, size: 21),
              DesignSurface(
                color: AppDesign.inset,
                radius: 12,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: removing
                          ? 'حذف ${dish.title}'
                          : 'إنقاص ${dish.title}',
                      onPressed: change == null ? null : () => change(-1),
                      icon: BuyerGlyphIcon(
                        removing ? BuyerGlyph.trash : BuyerGlyph.minus,
                        size: 18,
                      ),
                    ),
                    Text('${line.quantity}', style: AppDesign.numbers(16)),
                    IconButton(
                      tooltip: 'زيادة ${dish.title}',
                      onPressed: change == null || line.quantity >= 99
                          ? null
                          : () => change(1),
                      icon: const BuyerGlyphIcon(BuyerGlyph.plus, size: 18),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (onNote != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: onNote,
                child: Text(
                  line.note.isEmpty ? 'إضافة ملاحظة' : 'ملاحظة · ${line.note}',
                ),
              ),
            ),
        ],
      ),
    );
  }
}
