import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../account/application/session_provider.dart';
import '../../account/presentation/session_pages.dart';
import '../application/checkout_provider.dart';
import 'order_updates_button.dart';

class BuyerShoppingActions extends ConsumerWidget {
  const BuyerShoppingActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session.isLoading && session.value == null) {
      return const SizedBox(width: 96, height: 48);
    }
    if (session.value == null) return const BuyerSignInButton();

    final count = ref.watch(
      checkoutProvider.select((checkout) => checkout.itemCount),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const OrderUpdatesButton(),
        IconButton(
          tooltip: count == 0 ? 'السلة' : 'السلة ($count)',
          onPressed: () => context.pushNamed('baskets'),
          icon: ExcludeSemantics(
            child: Badge.count(
              count: count,
              isLabelVisible: count > 0,
              backgroundColor: AppDesign.featured,
              child: const BuyerGlyphIcon(BuyerGlyph.cart),
            ),
          ),
        ),
      ],
    );
  }
}
