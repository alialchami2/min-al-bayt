import 'package:flutter/material.dart';

import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../../../design/design_widgets.dart';
import '../domain/kitchen_details.dart';
import 'kitchen_about_details.dart';
import 'kitchen_widgets.dart';

class KitchenAboutPanel extends StatelessWidget {
  const KitchenAboutPanel({
    super.key,
    required this.about,
    this.description = '',
  });

  final KitchenAbout? about;
  final String description;

  @override
  Widget build(BuildContext context) {
    final details = about;
    if (details != null && details.hasContent) {
      return KitchenAboutDetails(about: details);
    }
    if (description.trim().isNotEmpty) {
      return DesignSurface(
        color: AppDesign.inset,
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Text('نبذة عن المطبخ', style: AppDesign.arabic(18, weight: 800)),
              Text(
                description,
                style: AppDesign.arabic(
                  15,
                  height: 1.6,
                  color: AppDesign.mutedInk,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return const _KitchenTabEmpty(
      glyph: BuyerGlyph.information,
      title: 'ما في تفاصيل عن المطبخ بعد',
      description: 'النبذة عن المطبخ وتجهيزاته رح تظهر هون لما تتوفّر.',
    );
  }
}

class KitchenReviewsPanel extends StatelessWidget {
  const KitchenReviewsPanel({
    super.key,
    required this.reviews,
    required this.details,
    required this.onAddReview,
    required this.onEditReview,
  });

  final List<KitchenReview> reviews;
  final KitchenDetails details;
  final VoidCallback onAddReview;
  final ValueChanged<KitchenReview> onEditReview;

  @override
  Widget build(BuildContext context) {
    if (reviews.isEmpty && details.reviews.isEmpty) {
      return _KitchenTabEmpty(
        glyph: BuyerGlyph.feedback,
        title: details.reviewCount == 0
            ? 'ما في تقييمات بعد'
            : 'التقييمات غير متوفّرة حالياً',
        description: 'جرّبت أكل هالمطبخ؟ شاركنا رأيك.',
        action: FilledButton.icon(
          onPressed: onAddReview,
          style: FilledButton.styleFrom(
            backgroundColor: AppDesign.brand,
            foregroundColor: Colors.white,
          ),
          icon: const BuyerGlyphIcon(BuyerGlyph.star, size: 18),
          label: Text(
            'أضف تقييم',
            style: AppDesign.arabic(15, weight: 700, color: Colors.white),
          ),
        ),
      );
    }
    final chefName = details.about?.chefName ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                chefName.isEmpty ? 'آراء الزبائن' : 'آراء زبائن $chefName',
                style: AppDesign.arabic(20, weight: 700),
              ),
            ),
            TextButton.icon(
              onPressed: onAddReview,
              style: TextButton.styleFrom(foregroundColor: AppDesign.brand),
              icon: const BuyerGlyphIcon(BuyerGlyph.star, size: 17),
              label: Text(
                'أضف تقييم',
                style: AppDesign.arabic(
                  14,
                  weight: 700,
                  color: AppDesign.brand,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final review in reviews) ...[
          _KitchenReviewCard(review, onEdit: () => onEditReview(review)),
          const SizedBox(height: 14),
        ],
        for (final review in details.reviews) ...[
          _KitchenReviewCard(review),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}

class _KitchenTabEmpty extends StatelessWidget {
  const _KitchenTabEmpty({
    required this.glyph,
    required this.title,
    required this.description,
    this.action,
  });

  final BuyerGlyph glyph;
  final String title;
  final String description;
  final Widget? action;

  @override
  Widget build(BuildContext context) => DesignSurface(
    radius: AppDesign.largeRadius,
    shadow: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Column(
        children: [
          ExcludeSemantics(
            child: CircleAvatar(
              radius: 27,
              backgroundColor: AppDesign.brand.withValues(alpha: .09),
              child: BuyerGlyphIcon(glyph, size: 26),
            ),
          ),
          const SizedBox(height: 11),
          Text(
            title,
            style: AppDesign.arabic(19, weight: 700),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 5),
          Text(
            description,
            style: AppDesign.arabic(14, color: AppDesign.mutedInk),
            textAlign: TextAlign.center,
          ),
          if (action != null) ...[const SizedBox(height: 13), action!],
        ],
      ),
    ),
  );
}

class _KitchenReviewCard extends StatelessWidget {
  const _KitchenReviewCard(this.review, {this.onEdit});

  final KitchenReview review;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final accountName = review.context?.authorName?.trim() ?? '';
    final author = accountName.isEmpty ? review.guestName : accountName;
    final name = author.isNotEmpty
        ? author
        : (onEdit == null ? 'زبون' : 'تقييمك');
    final order = review.context?.order;
    return DesignSurface(
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: CircleAvatar(
                    radius: 20,
                    backgroundColor: AppDesign.reviewAvatar,
                    child: Text(
                      name.characters.first,
                      style: AppDesign.arabic(
                        18,
                        weight: 700,
                        color: AppDesign.brand,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: AppDesign.arabic(16, weight: 700)),
                      if (order != null) ...[
                        const SizedBox(height: 4),
                        _ReviewOrderLine(order),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  label: '${review.stars} من 5 نجوم',
                  child: KitchenStars(filled: review.stars, size: 18),
                ),
              ],
            ),
            if (review.comment.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                review.comment,
                style: AppDesign.arabic(
                  15,
                  color: AppDesign.mutedInk,
                  height: 1.55,
                ),
              ),
            ],
            if (onEdit != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IconButton(
                  onPressed: onEdit,
                  tooltip: 'تعديل تقييمك',
                  icon: const BuyerGlyphIcon(BuyerGlyph.feedback, size: 19),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReviewOrderLine extends StatelessWidget {
  const _ReviewOrderLine(this.order);

  final KitchenReviewOrder order;

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final localDate = date.toLocal();
    final days = DateTime.utc(now.year, now.month, now.day)
        .difference(
          DateTime.utc(localDate.year, localDate.month, localDate.day),
        )
        .inDays;
    return switch (days) {
      0 => 'اليوم',
      1 => 'أمس',
      2 => 'منذ يومين',
      >= 3 && <= 6 => 'منذ $days أيام',
      >= 7 && <= 13 => 'الأسبوع الماضي',
      _ => '${localDate.day}/${localDate.month}/${localDate.year}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final date = order.orderedAt;
    final dishes = order.dishes.join(' و');
    return Text(
      date == null ? 'طلب $dishes' : 'طلب $dishes • ${_formatDate(date)}',
      style: AppDesign.arabic(13, color: AppDesign.mutedInk, height: 1.3),
    );
  }
}

class KitchenReviewForm extends StatefulWidget {
  const KitchenReviewForm({super.key, this.original, this.reviewContext});

  final KitchenReview? original;
  final KitchenReviewContext? reviewContext;

  @override
  State<KitchenReviewForm> createState() => _KitchenReviewFormState();
}

class _KitchenReviewFormState extends State<KitchenReviewForm> {
  final _form = GlobalKey<FormState>();
  final _rating = GlobalKey<FormFieldState<int>>();
  late final TextEditingController _name;
  late final TextEditingController _comment;

  String get _accountName => widget.reviewContext?.authorName?.trim() ?? '';

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.original?.guestName);
    _comment = TextEditingController(text: widget.original?.comment);
  }

  @override
  void dispose() {
    _name.dispose();
    _comment.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    Navigator.of(context).pop(
      KitchenReview(
        stars: _rating.currentState!.value!,
        comment: _comment.text,
        guestName: _name.text,
        context: widget.reviewContext,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppDesign.pageGutter,
          0,
          AppDesign.pageGutter,
          20,
        ),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.original == null ? 'أضف تقييم' : 'تعديل التقييم',
                      style: AppDesign.arabic(21, weight: 700),
                    ),
                  ),
                  IconButton(
                    tooltip: 'إلغاء',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const BuyerGlyphIcon(
                      BuyerGlyph.close,
                      color: AppDesign.mutedInk,
                    ),
                  ),
                ],
              ),
              if (_accountName.isNotEmpty)
                Text(_accountName, style: AppDesign.arabic(16, weight: 700))
              else
                TextFormField(
                  controller: _name,
                  maxLength: KitchenReview.maxGuestNameLength,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  style: AppDesign.arabic(16),
                  decoration: InputDecoration(
                    labelText: 'اسمك (اختياري)',
                    labelStyle: AppDesign.arabic(15, color: AppDesign.mutedInk),
                    counterText: '',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppDesign.cardRadius),
                    ),
                  ),
                ),
              if (widget.reviewContext?.order case final order?)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: _ReviewOrderLine(order),
                ),
              const SizedBox(height: 8),
              FormField<int>(
                key: _rating,
                initialValue: widget.original?.stars ?? 0,
                validator: (value) =>
                    (value ?? 0) == 0 ? 'اختار عدد النجوم' : null,
                builder: (field) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        for (var stars = 1; stars <= 5; stars++)
                          IconButton(
                            tooltip: 'تقييم $stars من 5',
                            isSelected: stars <= (field.value ?? 0),
                            onPressed: () => field.didChange(stars),
                            icon: const BuyerGlyphIcon(
                              BuyerGlyph.star,
                              size: 25,
                              color: AppDesign.unfilledStar,
                            ),
                            selectedIcon: const BuyerGlyphIcon(
                              BuyerGlyph.star,
                              size: 25,
                              color: AppDesign.featured,
                            ),
                          ),
                      ],
                    ),
                    if (field.hasError)
                      Text(
                        field.errorText!,
                        style: AppDesign.arabic(
                          13,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _comment,
                minLines: 3,
                maxLines: 5,
                maxLength: KitchenReview.maxCommentLength,
                keyboardType: TextInputType.multiline,
                style: AppDesign.arabic(16),
                decoration: InputDecoration(
                  labelText: 'تعليق (اختياري)',
                  labelStyle: AppDesign.arabic(15, color: AppDesign.mutedInk),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppDesign.cardRadius),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              FilledButton(
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppDesign.brand,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  widget.original == null ? 'إضافة التقييم' : 'حفظ التعديل',
                  style: AppDesign.arabic(16, weight: 700, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
