import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../data/management_api.dart';
import '../domain/preview_kitchen_owner.dart';

final previewCookSessionProvider =
    AsyncNotifierProvider<PreviewCookSession, String?>(
      PreviewCookSession.new,
      retry: (_, _) => null,
    );

bool canManagePreviewKitchen(
  ApiObject? kitchen,
  String? session, {
  String? buyerPhone,
}) {
  if (kitchen?['status'] != 'approved') return false;
  final version = kitchen?['cook_login_version'];
  return version == null
      ? ownsPreviewKitchen(kitchen, buyerPhone) ||
            canLinkPreviewKitchen(kitchen, buyerPhone, session)
      : version == session;
}

class PreviewCookSession extends AsyncNotifier<String?> {
  static const _storage = FlutterSecureStorage(
    webOptions: WebOptions(useSessionStorage: true),
  );
  static const _key = 'min-al-bayt.preview-cook-session';

  @override
  Future<String?> build() async {
    if (!appPreview) return null;
    try {
      return await _storage.read(key: _key);
    } on Exception {
      return null;
    }
  }

  Future<void> signIn(String email, String password) async {
    if (!appPreview) throw const ApiFailure('هالخيار للمعاينة فقط.');
    final version = await ref
        .read(previewManagementProvider)
        .authenticateCook(email, password);
    await _storage.write(key: _key, value: version);
    if (ref.mounted) state = AsyncData(version);
  }

  Future<void> signOut() async {
    await _storage.delete(key: _key);
    if (ref.mounted) state = const AsyncData(null);
  }
}
