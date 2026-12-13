import 'package:flutter/material.dart';

import 'app_design.dart';
import 'design_widgets.dart';

class DishCardFrame extends StatelessWidget {
  const DishCardFrame({
    super.key,
    required this.photo,
    required this.details,
    required this.footer,
    this.onOpen,
  });

  final String photo;
  final Widget details;
  final Widget footer;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => Material(
    color: AppDesign.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppDesign.cardRadius),
      side: const BorderSide(color: AppDesign.outline),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onOpen,
          child: LayoutBuilder(
            builder: (context, constraints) => Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                spacing: 12,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox.square(
                    dimension: (constraints.maxWidth * .33).clamp(78.0, 112.0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: DesignPhoto(source: photo),
                    ),
                  ),
                  Expanded(child: details),
                ],
              ),
            ),
          ),
        ),
        const Divider(
          height: 1,
          indent: 12,
          endIndent: 12,
          color: AppDesign.outline,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 7, 12, 9),
          child: footer,
        ),
      ],
    ),
  );
}
