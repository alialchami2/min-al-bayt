import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../account/presentation/session_pages.dart';
import '../application/checkout_provider.dart';
import 'basket_dish_card.dart';
import 'checkout_widgets.dart';

class BasketsPage extends ConsumerWidget {
  const BasketsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checkout = ref.watch(checkoutProvider);
    final baskets = checkout.baskets.entries
        .where((entry) => entry.value.lines.isNotEmpty)
        .toList(growable: false);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppDesign.maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CheckoutHeader(
                  title: 'السلة',
                  onBack: () => context.canPop()
                      ? context.pop()
                      : context.goNamed('home'),
                ),
                Expanded(
                  child: SignedInGate(
                    allowPreview: true,
                    builder: (_) => baskets.isEmpty
                        ? const Center(child: Text('سلّتك فاضية'))
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: baskets.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 24),
                            itemBuilder: (context, index) {
                              final entry = baskets[index];
                              final basket = entry.value;
                              final submitting = checkout.submitting.contains(
                                entry.key,
                              );
                              return Column(
                                key: ValueKey(entry.key),
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                spacing: 10,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                    ),
                                    child: Wrap(
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 12,
                                      children: [
                                        Semantics(
                                          header: true,
                                          child: Text(
                                            basket.kitchenName ?? 'سلة المطبخ',
                                            style: AppDesign.arabic(
                                              19,
                                              weight: 800,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          orderMoney(basket.subtotal),
                                          style: AppDesign.arabic(
                                            17,
                                            weight: 700,
                                            color: AppDesign.brand,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  for (final line in basket.lines.values)
                                    BasketDishCard(
                                      key: ValueKey(line.dish.id),
                                      line: line,
                                      onChange: submitting
                                          ? null
                                          : (delta) => ref
                                                .read(checkoutProvider.notifier)
                                                .changeQuantity(
                                                  entry.key,
                                                  line.dish,
                                                  delta,
                                                ),
                                    ),
                                  FilledButton.icon(
                                    onPressed: submitting
                                        ? null
                                        : () => context.pushNamed(
                                            'basket',
                                            pathParameters: {
                                              'kitchenId': entry.key,
                                            },
                                          ),
                                    icon: const BuyerGlyphIcon(
                                      BuyerGlyph.forward,
                                      size: 17,
                                    ),
                                    iconAlignment: IconAlignment.end,
                                    label: const Text('متابعة الطلب'),
                                  ),
                                ],
                              );
                            },
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
