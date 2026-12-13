import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../../design/app_design.dart';
import '../../../design/design_widgets.dart';
import '../../account/presentation/session_pages.dart';
import '../application/preview_cook_session.dart';

class CookSignInPage extends ConsumerWidget {
  const CookSignInPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AccountScreen(
    title: 'دخول الطبّاخ',
    child: ListView(
      padding: const EdgeInsets.all(AppDesign.pageGutter),
      children: [
        const Center(child: BrandMark(width: 132)),
        const SizedBox(height: 18),
        const Text('ادخل بالإيميل وكلمة السر اللي عطتك ياها الإدارة.'),
        const SizedBox(height: 12),
        if (appPreview)
          CookCredentialsForm(
            submitLabel: 'دخول لوحة المطبخ',
            onSave: ref.read(previewCookSessionProvider.notifier).signIn,
            onSaved: () => context.goNamed('cookDashboard'),
          )
        else
          const Text('الدخول بالإيميل بحاجة لتفعيل على الخادم.'),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => context.pushNamed('kitchenApplication'),
          child: const Text('طلب فتح مطبخ'),
        ),
      ],
    ),
  );
}

class CookCredentialsForm extends StatefulWidget {
  const CookCredentialsForm({
    super.key,
    required this.submitLabel,
    required this.onSave,
    required this.onSaved,
    this.initialEmail = '',
  });

  final String submitLabel;
  final Future<void> Function(String email, String password) onSave;
  final VoidCallback onSaved;
  final String initialEmail;

  @override
  State<CookCredentialsForm> createState() => _CookCredentialsFormState();
}

class _CookCredentialsFormState extends State<CookCredentialsForm> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'أدخل الإيميل وكلمة السر.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave(email, password);
      if (mounted) widget.onSaved();
    } on Exception catch (error) {
      if (mounted) setState(() => _error = apiMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      TextField(
        enabled: !_busy,
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        textDirection: TextDirection.ltr,
        decoration: const InputDecoration(labelText: 'الإيميل'),
      ),
      TextField(
        enabled: !_busy,
        controller: _password,
        obscureText: true,
        enableSuggestions: false,
        autocorrect: false,
        textDirection: TextDirection.ltr,
        decoration: const InputDecoration(labelText: 'كلمة السر'),
        onSubmitted: (_) => _submit(),
      ),
      if (_error case final error?)
        Text(error, style: const TextStyle(color: AppDesign.danger)),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: Text(_busy ? 'لحظة…' : widget.submitLabel),
      ),
    ],
  );
}
