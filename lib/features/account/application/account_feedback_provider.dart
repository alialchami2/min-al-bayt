import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/account_feedback.dart';

final accountFeedbackProvider =
    AsyncNotifierProvider.family<
      AccountFeedbackController,
      AccountFeedback,
      String
    >(AccountFeedbackController.new, retry: (_, _) => null);

class AccountFeedbackController extends AsyncNotifier<AccountFeedback> {
  AccountFeedbackController(this._scope);

  static const _storage = FlutterSecureStorage();
  final String _scope;
  Future<void> _pendingWrite = Future<void>.value();

  String get _key => 'min-al-bayt.feedback:$_scope';

  @override
  Future<AccountFeedback> build() async {
    final stored = await _storage.read(key: _key);
    return stored == null
        ? const AccountFeedback()
        : AccountFeedback.fromJson(jsonDecode(stored) as Map<String, dynamic>);
  }

  Future<void> saveReview(int stars, String comment) => _save(
    (current) => AccountFeedback(
      tickets: current.tickets,
      review: AppExperienceReview(
        stars: stars,
        comment: comment,
        updatedAt: DateTime.now().toUtc(),
      ),
    ),
  );

  Future<void> _save(AccountFeedback Function(AccountFeedback) update) {
    final write = _pendingWrite.then((_) async {
      final next = update(await future);
      await _storage.write(key: _key, value: jsonEncode(next));
      if (ref.mounted) state = AsyncData(next);
    });
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }
}
