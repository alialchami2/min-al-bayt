import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../../account/presentation/session_pages.dart';
import '../domain/kitchen_details.dart';

final _amountFormat = NumberFormat.decimalPattern('en');

class KitchenHeader extends StatelessWidget {
  const KitchenHeader({
    super.key,
    required this.title,
    required this.favorite,
    required this.signedIn,
    required this.onBack,
    required this.onFavorite,
    required this.onShare,
    this.onDetails,
    required this.onAccount,
    required this.basketCount,
    required this.onBasket,
  });

  static const height = 97 / 1.5;
  final String title;
  final bool favorite;
  final bool signedIn;
  final VoidCallback? onBack;
  final VoidCallback? onFavorite;
  final VoidCallback? onShare;
  final VoidCallback? onDetails;
  final VoidCallback onAccount;
  final int basketCount;
  final VoidCallback onBasket;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppDesign.pageGutter),
      child: Row(
        children: [
          if (onBack != null) ...[
            _HeaderButton(
              'رجوع',
              onBack,
              const BuyerGlyphIcon(BuyerGlyph.back),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: InkWell(
              onTap: onDetails,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: FittedBox(
                  alignment: AlignmentDirectional.centerStart,
                  fit: BoxFit.scaleDown,
                  child: Text(title, style: AppDesign.arabic(20, weight: 700)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _HeaderButton(
            'مشاركة المطبخ',
            onShare,
            const BuyerGlyphIcon(BuyerGlyph.share, size: 21),
          ),
          const SizedBox(width: 16),
          _HeaderButton(
            favorite ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
            onFavorite,
            BuyerGlyphIcon(
              BuyerGlyph.favorites,
              size: 22,
              color: favorite ? null : AppDesign.mutedInk,
            ),
            selected: favorite,
          ),
          const SizedBox(width: 10),
          if (signedIn) ...[
            _HeaderButton(
              basketCount == 0 ? 'السلة' : 'السلة ($basketCount)',
              onBasket,
              Badge.count(
                count: basketCount,
                isLabelVisible: basketCount > 0,
                backgroundColor: AppDesign.brand,
                child: const BuyerGlyphIcon(BuyerGlyph.basket, size: 21),
              ),
            ),
            const SizedBox(width: 5),
            _HeaderButton(
              'حسابي',
              onAccount,
              const CircleAvatar(
                radius: 16,
                backgroundColor: AppDesign.brand,
                child: BuyerGlyphIcon(
                  BuyerGlyph.profile,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ] else
            const BuyerSignInButton(),
        ],
      ),
    ),
  );
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton(this.label, this.onPressed, this.icon, {this.selected});

  final String label;
  final VoidCallback? onPressed;
  final Widget icon;
  final bool? selected;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 32,
    child: IconButton(
      constraints: const BoxConstraints.tightFor(width: 32, height: 48),
      padding: EdgeInsets.zero,
      tooltip: label,
      onPressed: onPressed,
      isSelected: selected,
      style: selected == true
          ? IconButton.styleFrom(backgroundColor: AppDesign.softAmber)
          : null,
      icon: icon,
    ),
  );
}

class KitchenLoadError extends StatelessWidget {
  const KitchenLoadError({
    super.key,
    required this.notFound,
    required this.onRetry,
  });

  final bool notFound;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppDesign.pageGutter),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            notFound ? 'المطبخ غير موجود' : 'تعذّر تحميل تفاصيل المطبخ',
            style: AppDesign.arabic(17),
            textAlign: TextAlign.center,
          ),
          if (!notFound)
            TextButton(onPressed: onRetry, child: const Text('جرّب مرة تانية')),
        ],
      ),
    ),
  );
}

class KitchenOverview extends StatelessWidget {
  const KitchenOverview({
    super.key,
    required this.details,
    required this.coverHeight,
    required this.rating,
    required this.reviewCount,
    required this.onOpenInfo,
  });

  static const overlap = 61 / 1.5;
  static const profileExtent = 200.0;
  static const bottomGap = 25 / 1.5;

  final KitchenDetails details;
  final double coverHeight;
  final double rating;
  final int reviewCount;
  final VoidCallback onOpenInfo;

  @override
  Widget build(BuildContext context) {
    final profile = KitchenProfileCard(
      details: details,
      rating: rating,
      reviewCount: reviewCount,
      onTap: onOpenInfo,
    );
    if (details.cover.trim().isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppDesign.pageGutter,
          6,
          AppDesign.pageGutter,
          bottomGap,
        ),
        child: profile,
      );
    }
    final badgeScale = (coverHeight / (340 / 1.5)).clamp(.70, 1.0);
    return Stack(
      children: [
        Positioned.fill(
          bottom: null,
          child: SizedBox(
            height: coverHeight,
            child: DesignPhoto(source: details.cover),
          ),
        ),
        PositionedDirectional(
          top: 16 * badgeScale,
          start: 16 * badgeScale,
          child: SizedBox(
            width: 293 * badgeScale,
            child: FittedBox(
              alignment: AlignmentDirectional.topStart,
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (details.isSample)
                    const _AvailabilityBadge(
                      title: 'مطبخ تجريبي',
                      background: AppDesign.preorder,
                      foreground: AppDesign.preorderInk,
                      minimumWidth: 154,
                      icon: BuyerGlyphIcon(
                        BuyerGlyph.information,
                        size: 14,
                        color: AppDesign.preorderInk,
                      ),
                    ),
                  if (details.availableNow && !details.isSample)
                    const _AvailabilityBadge(
                      title: 'جاهز الآن للطلب الفوري',
                      background: AppDesign.available,
                      foreground: Colors.white,
                      minimumWidth: 154,
                      icon: CircleAvatar(
                        radius: 6.5,
                        backgroundColor: AppDesign.availableDot,
                      ),
                    ),
                  if (details.availableNow &&
                      details.preorderAvailable &&
                      !details.isSample)
                    const SizedBox(width: 8),
                  if (details.preorderAvailable && !details.isSample)
                    const _AvailabilityBadge(
                      title: 'متاح الحجز المسبق',
                      background: AppDesign.preorder,
                      foreground: AppDesign.preorderInk,
                      minimumWidth: 131,
                      icon: BuyerGlyphIcon(
                        BuyerGlyph.calendar,
                        size: 14,
                        color: AppDesign.preorderInk,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDesign.pageGutter),
          child: Column(
            children: [
              SizedBox(height: coverHeight - overlap),
              profile,
              const SizedBox(height: bottomGap),
            ],
          ),
        ),
      ],
    );
  }
}

class _AvailabilityBadge extends StatelessWidget {
  const _AvailabilityBadge({
    required this.title,
    required this.background,
    required this.foreground,
    required this.minimumWidth,
    required this.icon,
  });

  final String title;
  final Color background;
  final Color foreground;
  final double minimumWidth;
  final Widget icon;

  @override
  Widget build(BuildContext context) => DesignSurface(
    color: background,
    border: null,
    radius: 30,
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: 31, minWidth: minimumWidth),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(width: 5),
            Text(
              title,
              style: AppDesign.arabic(13, weight: 500, color: foreground),
            ),
          ],
        ),
      ),
    ),
  );
}

class KitchenProfileCard extends StatelessWidget {
  const KitchenProfileCard({
    super.key,
    required this.details,
    required this.rating,
    required this.reviewCount,
    this.onTap,
    this.showHighlights = true,
  });

  final KitchenDetails details;
  final double rating;
  final int reviewCount;
  final VoidCallback? onTap;
  final bool showHighlights;

  @override
  Widget build(BuildContext context) {
    final prep = showHighlights ? details.averagePreparationMinutes : null;
    final delivery = showHighlights ? details.deliveryTimeLabel : null;
    final showFee = showHighlights && details.deliveryFee > 0;
    return DesignSurface(
      radius: AppDesign.largeRadius,
      border: const Color(0xFFF5F2EC),
      shadow: true,
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(AppDesign.largeRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppDesign.pageGutter),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Portrait(
                      source: details.portrait,
                      verified: details.verified,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              details.title,
                              maxLines: showHighlights ? 2 : null,
                              overflow: showHighlights
                                  ? TextOverflow.ellipsis
                                  : null,
                              style: AppDesign.arabic(
                                showHighlights ? 23 : 25,
                                weight: 800,
                                height: 1.08,
                              ),
                            ),
                            if (showHighlights &&
                                details.address.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const BuyerGlyphIcon(
                                    BuyerGlyph.location,
                                    size: 15,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      details.address,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppDesign.arabic(
                                        12,
                                        color: AppDesign.mutedInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 9),
                            if (details.isLiveMenu)
                              Text(
                                details.availableNow
                                    ? 'جاهز للطلب'
                                    : details.preorderAvailable
                                    ? 'الطلب المسبق متاح'
                                    : 'المطبخ مغلق حالياً',
                                style: AppDesign.arabic(
                                  13,
                                  color: AppDesign.mutedInk,
                                ),
                              ),
                            if (!details.isLiveMenu || reviewCount > 0)
                              _Rating(value: rating, reviewCount: reviewCount),
                          ],
                        ),
                      ),
                    ),
                    if (onTap != null)
                      const Tooltip(
                        message: 'معلومات المطبخ',
                        child: DesignSurface(
                          color: AppDesign.softGreen,
                          border: null,
                          radius: 11,
                          child: SizedBox.square(
                            dimension: 35,
                            child: BuyerGlyphIcon(
                              BuyerGlyph.information,
                              color: AppDesign.brand,
                              size: 19,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (prep != null || delivery != null || showFee) ...[
                  const SizedBox(height: 17),
                  _KitchenQuickFacts(
                    preparation: prep,
                    delivery: delivery,
                    deliveryFee: showFee ? details.deliveryFee : null,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Portrait extends StatelessWidget {
  const _Portrait({required this.source, required this.verified});

  final String source;
  final bool verified;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 82,
    child: Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        CookPortrait(source: source, size: 82),
        if (verified)
          const PositionedDirectional(
            start: -5,
            bottom: -5,
            child: CircleAvatar(
              radius: 12,
              backgroundColor: AppDesign.brand,
              child: BuyerGlyphIcon(
                BuyerGlyph.verified,
                color: Colors.white,
                size: 15,
              ),
            ),
          ),
      ],
    ),
  );
}

class _Rating extends StatelessWidget {
  const _Rating({required this.value, required this.reviewCount});

  final double value;
  final int reviewCount;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Row(
      children: [
        KitchenStars(filled: value.floor()),
        const SizedBox(width: 7),
        if (reviewCount > 0) ...[
          Text(
            value.toStringAsFixed(1),
            style: AppDesign.numbers(15, weight: FontWeight.w800),
          ),
          const SizedBox(width: 5),
        ],
        Text(
          reviewCount == 0 ? 'بدون تقييمات' : '($reviewCount تقييم)',
          style: AppDesign.arabic(12, color: AppDesign.mutedInk),
        ),
      ],
    ),
  );
}

class KitchenStars extends StatelessWidget {
  const KitchenStars({super.key, required this.filled, this.size = 16});

  final int filled;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 3,
      children: [
        for (var index = 0; index < 5; index++)
          BuyerGlyphIcon(
            BuyerGlyph.star,
            size: size,
            color: index < filled ? AppDesign.featured : AppDesign.unfilledStar,
          ),
      ],
    ),
  );
}

class _KitchenQuickFacts extends StatelessWidget {
  const _KitchenQuickFacts({this.preparation, this.delivery, this.deliveryFee});

  final int? preparation;
  final String? delivery;
  final int? deliveryFee;

  @override
  Widget build(BuildContext context) => DesignSurface(
    color: AppDesign.inset,
    border: null,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 61),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        child: Row(
          children: [
            if (preparation case final minutes?)
              Expanded(
                child: _Metric(
                  glyph: BuyerGlyph.dailyCooking,
                  label: 'التحضير',
                  value: 'حوالي $minutes دقيقة',
                ),
              ),
            if (delivery case final time?)
              Expanded(
                child: _Metric(
                  glyph: BuyerGlyph.bicycle,
                  label: 'التوصيل',
                  value: time,
                ),
              ),
            if (deliveryFee case final fee?)
              Expanded(
                child: _Metric(
                  glyph: BuyerGlyph.cash,
                  label: 'أجرة التوصيل',
                  value: '\u2066${_amountFormat.format(fee)}\u2069 ل.س',
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.glyph,
    required this.label,
    required this.value,
  });

  final BuyerGlyph glyph;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          BuyerGlyphIcon(glyph, size: 16, color: AppDesign.brand),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: AppDesign.arabic(12, color: AppDesign.mutedInk),
            ),
          ),
        ],
      ),
      const SizedBox(height: 3),
      Text(
        value,
        textAlign: TextAlign.center,
        style: AppDesign.arabic(15, weight: 800, color: AppDesign.brand),
      ),
    ],
  );
}

class KitchenMenuHeader extends SliverPersistentHeaderDelegate {
  const KitchenMenuHeader({
    required this.categories,
    required this.selected,
    required this.onSelected,
    required this.height,
  });

  final Map<String, String> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final double height;

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppDesign.canvas,
      border: overlapsContent
          ? const Border(bottom: BorderSide(color: AppDesign.outline))
          : null,
    ),
    child: SizedBox(
      height: height,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppDesign.pageGutter),
        child: Row(
          spacing: 8,
          children: [
            _chip(null, 'كل الأصناف'),
            for (final entry in categories.entries)
              _chip(entry.key, entry.value),
          ],
        ),
      ),
    ),
  );

  Widget _chip(String? id, String label) {
    final active = selected == id;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      showCheckmark: false,
      onSelected: (_) => onSelected(id),
      backgroundColor: AppDesign.card,
      selectedColor: AppDesign.softGreen,
      side: BorderSide(
        color: active ? AppDesign.brandLight : AppDesign.outline,
      ),
      labelStyle: TextStyle(
        color: active ? AppDesign.brand : AppDesign.ink,
        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
      ),
      shape: const StadiumBorder(),
    );
  }

  @override
  bool shouldRebuild(KitchenMenuHeader oldDelegate) =>
      oldDelegate.categories != categories ||
      oldDelegate.selected != selected ||
      oldDelegate.onSelected != onSelected ||
      oldDelegate.height != height;
}

class KitchenDishCard extends StatelessWidget {
  const KitchenDishCard({
    super.key,
    required this.dish,
    required this.quantity,
    required this.highlighted,
    required this.onOpenDetails,
    required this.onIncrement,
    required this.onDecrement,
  });

  final KitchenDish dish;
  final int quantity;
  final bool highlighted;
  final VoidCallback onOpenDetails;
  final VoidCallback? onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final photoSide = (constraints.maxWidth * .29).clamp(82.0, 120.0);
      final price = dish.price;
      final description = dish.description.trim();
      return DesignSurface(
        color: highlighted ? AppDesign.selectedSurface : AppDesign.card,
        border: highlighted ? const Color(0xFFE5E0D8) : AppDesign.outline,
        shadow: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onOpenDetails,
            borderRadius: BorderRadius.circular(AppDesign.cardRadius),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      spacing: 5,
                      children: [
                        if (dish.featured) const _FeaturedLabel(),
                        Text(
                          dish.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppDesign.arabic(
                            19,
                            weight: 800,
                            height: 1.08,
                          ),
                        ),
                        if (description.isNotEmpty)
                          Text(
                            description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppDesign.arabic(
                              15,
                              height: 1.12,
                              color: AppDesign.mutedInk,
                            ),
                          ),
                        if (price != null) DishPrice(price),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox.square(
                    dimension: photoSide,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          DesignPhoto(source: dish.photo),
                          if (price != null &&
                              (onIncrement != null || quantity > 0))
                            PositionedDirectional(
                              bottom: 5,
                              end: 5,
                              child: _QuantityControl(
                                quantity: quantity,
                                compact: photoSide < 100,
                                title: dish.title,
                                onIncrement: onIncrement,
                                onDecrement: onDecrement,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class DishPrice extends StatelessWidget {
  const DishPrice(this.price, {super.key, this.size = 23});

  final int price;
  final double size;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: '\u2066${_amountFormat.format(price)}\u2069',
      children: [
        TextSpan(
          text: ' ل.س',
          style: AppDesign.arabic(
            size * .72,
            weight: 600,
            color: AppDesign.brandLight,
          ),
        ),
      ],
    ),
    style: AppDesign.arabic(size, weight: 800, color: AppDesign.brand),
  );
}

class _FeaturedLabel extends StatelessWidget {
  const _FeaturedLabel();

  @override
  Widget build(BuildContext context) => DesignSurface(
    color: AppDesign.featured,
    border: null,
    radius: 6,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BuyerGlyphIcon(
            BuyerGlyph.featured,
            size: 14,
            color: Colors.white,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              'الأكثر طلباً',
              style: AppDesign.arabic(12, weight: 700, color: Colors.white),
            ),
          ),
        ],
      ),
    ),
  );
}

class _QuantityControl extends StatelessWidget {
  const _QuantityControl({
    required this.quantity,
    required this.compact,
    required this.title,
    required this.onIncrement,
    required this.onDecrement,
  });

  final int quantity;
  final bool compact;
  final String title;
  final VoidCallback? onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    final add = 'إضافة $title';
    if (quantity == 0) {
      return _QuantityButton(
        add,
        32,
        AppDesign.brand,
        Colors.white,
        BuyerGlyph.plus,
        onIncrement,
      );
    }
    final buttonSize = compact ? 19.0 : 24.0;
    return DesignSurface(
      color: AppDesign.brand,
      border: null,
      radius: 24,
      child: SizedBox(
        width: compact ? 69 : 87,
        height: 29,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 5),
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              _QuantityButton(
                add,
                buttonSize,
                Colors.white,
                AppDesign.brand,
                BuyerGlyph.plus,
                onIncrement,
              ),
              Expanded(
                child: Center(
                  child: Text(
                    '$quantity',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppDesign.numbers(
                      14,
                      weight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              _QuantityButton(
                'إنقاص $title',
                buttonSize,
                AppDesign.brandLight,
                Colors.white,
                BuyerGlyph.minus,
                onDecrement,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuantityButton extends StatelessWidget {
  const _QuantityButton(
    this.label,
    this.size,
    this.background,
    this.color,
    this.icon,
    this.action,
  );

  final String label;
  final double size;
  final Color background;
  final Color color;
  final BuyerGlyph icon;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Material(
      color: action == null ? AppDesign.outline : background,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: switch (action) {
          final callback? => () {
            HapticFeedback.selectionClick();
            callback();
          },
          null => null,
        },
        child: SizedBox.square(
          dimension: size,
          child: BuyerGlyphIcon(icon, size: size >= 30 ? 18 : 12, color: color),
        ),
      ),
    ),
  );
}
