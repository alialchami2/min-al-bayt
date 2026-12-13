import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../application/account_feedback_provider.dart';
import '../application/session_provider.dart';
import '../domain/account_feedback.dart';
import 'account_feature_widgets.dart';
import 'session_pages.dart';

class AppReviewsPage extends ConsumerWidget {
  const AppReviewsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(accountStorageScopeProvider);
    final provider = accountFeedbackProvider(scope);
    return AccountScreen(
      title: 'تقييم التطبيق',
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(AppDesign.pageGutter),
        children: [
          const AccountFeatureIntro(
            glyph: BuyerGlyph.star,
            title: 'كيف كانت تجربتك مع من البيت؟',
            description: 'قيّم سهولة استخدام التطبيق وتجربة الطلب بشكل عام.',
            background: AppDesign.softAmber,
          ),
          const SizedBox(height: 14),
          ref
              .watch(provider)
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => TextButton(
                  onPressed: () => ref.invalidate(provider),
                  child: const Text('تعذّر تحميل تقييمك. جرّب مرة تانية.'),
                ),
                data: (feedback) => _ReviewPanel(
                  key: ValueKey(scope),
                  review: feedback.review,
                  onSave: ref.read(provider.notifier).saveReview,
                ),
              ),
          const SizedBox(height: 12),
          const Text(
            'تقييمك محفوظ على هالجهاز فقط.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppDesign.mutedInk),
          ),
        ],
      ),
    );
  }
}

class _ReviewPanel extends StatefulWidget {
  const _ReviewPanel({super.key, required this.review, required this.onSave});

  final AppExperienceReview? review;
  final Future<void> Function(int stars, String comment) onSave;

  @override
  State<_ReviewPanel> createState() => _ReviewPanelState();
}

class _ReviewPanelState extends State<_ReviewPanel> {
  late final _comment = TextEditingController(text: widget.review?.comment);
  late int _stars = widget.review?.stars ?? 0;
  late bool _editing = widget.review == null;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_stars == 0) {
      setState(() => _error = 'اختار عدد النجوم.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(_stars, _comment.text.trim());
      if (mounted) {
        setState(() => _editing = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('انحفظ تقييمك.')));
      }
    } on Exception {
      if (mounted) setState(() => _error = 'تعذّر حفظ تقييمك. جرّب مرة تانية.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AccountPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (widget.review case final review? when !_editing) ...[
          const Text(
            'تقييمك',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          Semantics(
            label: '${review.stars} من 5 نجوم',
            child: ExcludeSemantics(
              child: Wrap(
                spacing: 5,
                children: [
                  for (var star = 1; star <= 5; star++)
                    _ReviewStar(selected: star <= review.stars),
                ],
              ),
            ),
          ),
          if (review.comment.isNotEmpty) Text(review.comment),
          Text(
            MaterialLocalizations.of(
              context,
            ).formatCompactDate(review.updatedAt.toLocal()),
            style: const TextStyle(color: AppDesign.mutedInk),
          ),
          OutlinedButton(
            onPressed: () => setState(() => _editing = true),
            child: const Text('عدّل تقييمك'),
          ),
        ] else ...[
          const Text(
            'اختار عدد النجوم',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          Wrap(
            children: [
              for (var star = 1; star <= 5; star++)
                IconButton(
                  tooltip: 'تقييم $star من 5',
                  isSelected: _stars == star,
                  icon: _ReviewStar(selected: star <= _stars),
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                          _stars = star;
                          _error = null;
                        }),
                ),
            ],
          ),
          TextField(
            controller: _comment,
            enabled: !_saving,
            minLines: 3,
            maxLines: 5,
            maxLength: 500,
            keyboardType: TextInputType.multiline,
            decoration: accountField('تعليق (اختياري)'),
          ),
          if (_error case final message?)
            Text(message, style: const TextStyle(color: AppDesign.danger)),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'جاري الحفظ…' : 'احفظ التقييم'),
          ),
        ],
      ],
    ),
  );
}

class _ReviewStar extends StatelessWidget {
  const _ReviewStar({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) => Icon(
    selected ? Icons.star_rounded : Icons.star_outline_rounded,
    color: selected ? AppDesign.featured : AppDesign.unfilledStar,
    size: 28,
  );
}
