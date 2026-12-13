import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../../core/network/foreground_poll.dart';
import '../../account/application/session_provider.dart';
import '../data/management_api.dart';
import '../domain/preview_kitchen_owner.dart';

final applicantKitchenProvider = Provider.autoDispose<ApiObject?>((ref) {
  final user = ref.watch(sessionProvider).value;
  if (user == null) return null;
  final response = ref.watch(ownKitchenProvider);
  final kitchen = response.value;
  if (kitchen == null ||
      (appPreview && !ownsPreviewKitchen(kitchen, user.phone))) {
    return null;
  }
  if (kitchen['status'] == 'pending' || kitchen['status'] == 'under_review') {
    pollInForeground(ref, const Duration(seconds: 10), () async {
      if (!ref.read(ownKitchenProvider).isLoading) {
        ref.invalidate(ownKitchenProvider);
      }
    });
  } else if (!appPreview &&
      !user.isCook &&
      kitchen['status'] == 'approved' &&
      !response.hasError) {
    ref.watch(_refreshCookRoleProvider(user.id));
  }
  return kitchen;
});

// Refresh the existing session once per approval, even when the owner is
// reading the account page rather than the application screen.
final _refreshCookRoleProvider = FutureProvider.autoDispose
    .family<void, String>((ref, id) async {
      if (ref.read(sessionProvider).value?.id != id) return;
      await ref.read(sessionProvider.notifier).refresh();
    }, retry: (_, _) => null);

class KitchenApproval {
  const KitchenApproval({required this.id, required this.name});
  final String id;
  final String name;
}

final kitchenApprovalProvider = Provider.autoDispose<KitchenApproval?>((ref) {
  final kitchen = ref.watch(applicantKitchenProvider);
  if (kitchen == null || kitchen['status'] != 'approved') return null;
  final id = apiId(kitchen);
  if (id.isEmpty) return null;
  return KitchenApproval(id: id, name: apiText(kitchen['name_ar']));
});

final kitchenApprovalReadProvider =
    AsyncNotifierProvider.family<KitchenApprovalRead, bool, String>(
      KitchenApprovalRead.new,
      retry: (_, _) => null,
    );

class KitchenApprovalRead extends AsyncNotifier<bool> {
  KitchenApprovalRead(this._kitchenId);
  static const _storage = FlutterSecureStorage();
  final String _kitchenId;
  String get _key =>
      'min-al-bayt.kitchen-approval-read:${appPreview ? 'preview' : apiBaseUrl}:$_kitchenId';

  @override
  Future<bool> build() async {
    try {
      return await _storage.read(key: _key) == '1';
    } on Exception {
      return false;
    }
  }

  Future<void> markRead() async {
    await future;
    if (!ref.mounted) return;
    state = const AsyncData(true);
    try {
      await _storage.write(key: _key, value: '1');
    } on Exception {
      // The indicator still clears for the current session.
    }
  }
}
