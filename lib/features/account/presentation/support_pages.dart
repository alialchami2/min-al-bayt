import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design/app_design.dart';
import '../../../design/buyer_icons.dart';
import '../application/support_contact.dart';
import '../domain/account_feedback.dart';
import 'account_feature_widgets.dart';
import 'session_pages.dart';

class WhatsAppSupportPage extends ConsumerWidget {
  const WhatsAppSupportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AccountScreen(
    title: 'الدعم الفني',
    child: ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(AppDesign.pageGutter),
      children: [
        const AccountFeatureIntro(
          glyph: BuyerGlyph.support,
          title: 'احكي مع الدعم على واتساب',
          description:
              'اختار سبب التواصل. منجهّزلك رسالة تراجعها وترسلها من واتساب.',
        ),
        const SizedBox(height: 14),
        AccountPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              const SelectableText(
                whatsAppSupportNumber,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppDesign.brand,
                ),
              ),
              _IssueEditor(
                onSubmit: (issue) => _openWhatsApp(
                  context,
                  ref.read(whatsAppLauncherProvider),
                  supportMessage(issue),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _IssueEditor extends StatefulWidget {
  const _IssueEditor({required this.onSubmit});

  final Future<void> Function(SupportIssue issue) onSubmit;

  @override
  State<_IssueEditor> createState() => _IssueEditorState();
}

class _IssueEditorState extends State<_IssueEditor> {
  final _details = TextEditingController();
  final _order = TextEditingController();
  SupportTopic _topic = SupportTopic.technical;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    _order.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(
        SupportIssue(
          topic: _topic,
          description: _details.text.trim(),
          orderNumber: _order.text.trim(),
        ),
      );
    } on Exception {
      if (mounted)
        setState(() => _error = 'تعذّر إكمال العملية. جرّب مرة تانية.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      DropdownButtonFormField<SupportTopic>(
        initialValue: _topic,
        isExpanded: true,
        decoration: accountField('سبب التواصل'),
        items: [
          for (final topic in SupportTopic.values)
            DropdownMenuItem(value: topic, child: Text(topic.label)),
        ],
        onChanged: _busy ? null : (value) => setState(() => _topic = value!),
      ),
      TextFormField(
        controller: _order,
        enabled: !_busy,
        maxLength: 40,
        textDirection: TextDirection.ltr,
        textInputAction: TextInputAction.next,
        decoration: accountField(
          'رقم الطلب (اختياري)',
        ).copyWith(counterText: ''),
      ),
      TextFormField(
        controller: _details,
        enabled: !_busy,
        minLines: 3,
        maxLines: 5,
        maxLength: 600,
        keyboardType: TextInputType.multiline,
        decoration: accountField('تفاصيل المشكلة (اختياري)'),
      ),
      if (_error case final message?)
        Text(message, style: const TextStyle(color: AppDesign.danger)),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: Text(_busy ? 'لحظة…' : 'افتح واتساب'),
      ),
    ],
  );
}

Future<void> _openWhatsApp(
  BuildContext context,
  Future<bool> Function(Uri) launch,
  String message,
) async {
  try {
    if (await launch(whatsAppSupportLink(message))) return;
  } on Exception {
    // The copy option below also works when the platform can't launch links.
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('تعذّر فتح واتساب'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            const Text('انسخ الرسالة وافتح محادثة الدعم من واتساب.'),
            const SelectableText(
              whatsAppSupportNumber,
              textDirection: TextDirection.ltr,
            ),
            SelectableText(message),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إغلاق'),
        ),
        FilledButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: message));
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('نسخ الرسالة'),
        ),
      ],
    ),
  );
}
