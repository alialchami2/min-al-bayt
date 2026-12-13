import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../../core/network/foreground_poll.dart';
import '../../../core/storage/preview_state_store.dart';
import '../../account/application/session_provider.dart';
import '../../checkout/application/orders_provider.dart';
import '../../checkout/data/preview_orders_repository.dart';
import '../../checkout/domain/order.dart';
import '../../kitchen/domain/catalog.dart';
import '../../kitchen/domain/kitchen_details.dart';
import '../../kitchen/domain/preview_kitchen_ids.dart';
import '../domain/kitchen_application.dart';
import '../domain/preview_kitchen_owner.dart';

export '../../kitchen/domain/preview_kitchen_ids.dart' show previewKitchenId;

part 'preview_management_api.dart';

final previewManagementProvider = Provider<PreviewManagementApi>(
  (ref) => PreviewManagementApi(ref.watch(previewOrdersRepositoryProvider)),
);

final managementApiProvider = Provider<ManagementApi>(
  (ref) => appPreview
      ? ref.watch(previewManagementProvider)
      : BackendManagementApi(ref.watch(backendApiProvider)),
);

const adminKitchenStatuses = [
  'pending',
  'under_review',
  'approved',
  'suspended',
  'rejected',
];

final ownKitchenProvider = FutureProvider.autoDispose<ApiObject?>((ref) {
  if (appPreview) return ref.watch(managementApiProvider).ownKitchen();
  final user = ref.watch(
    sessionProvider.select((session) => session.value?.id),
  );
  return user == null ? null : ref.watch(managementApiProvider).ownKitchen();
}, retry: (_, _) => null);

final kitchenWalletProvider = FutureProvider.autoDispose<int>((ref) async {
  final user = ref.watch(sessionProvider).value;
  if (appPreview || user?.isCook != true) {
    throw const ApiFailure('المحفظة متاحة للمطابخ المعتمدة فقط.');
  }
  final row = await ref
      .watch(backendApiProvider)
      .object('GET', '/me/kitchen/wallet', authenticated: true);
  final balance = num.tryParse('${row['balance']}');
  if (row['currency'] != 'SYP' ||
      balance == null ||
      !balance.isFinite ||
      balance % 1 != 0) {
    throw const ApiFailure('تعذّر قراءة رصيد المحفظة.');
  }
  return balance.toInt();
}, retry: (_, _) => null);

enum ManagementList {
  applications('/admin/kitchens', 'admin'),
  categories('/dish-categories', ''),
  cuisines('/cuisines', ''),
  dishes('/me/dishes', 'cook'),
  orders('/me/kitchen/orders', 'cook');

  const ManagementList(this.path, this.role);
  final String path;
  final String role;
}

final managementRowsProvider = FutureProvider.autoDispose
    .family<List<ApiObject>, (ManagementList, String?)>((ref, key) {
      final (list, filter) = key;
      if (!appPreview && list.role.isNotEmpty) {
        final user = ref.watch(sessionProvider).value;
        if (user == null || !user.roles.contains(list.role)) return [];
      }
      return ref.watch(managementApiProvider).rows(list, filter);
    }, retry: (_, _) => null);

abstract interface class ManagementApi {
  Future<List<ApiObject>> rows(ManagementList list, String? status);
  Future<ApiObject?> ownKitchen();
  Future<void> saveKitchen(ApiObject fields, {required bool existing});
  Future<void> reviewKitchen(String id, {required bool approve, String? notes});
  Future<ApiObject> changeRole(
    String userId,
    String role, {
    required bool grant,
  });
  Future<void> saveTaxonomy(ManagementList list, String id, ApiObject fields);
  Future<void> setKitchenOpen(bool open);
  Future<void> saveCuisines(Set<String> ids);
  Future<void> saveDish(String id, ApiObject fields);
  Future<void> deleteDish(String id);
  Future<void> moveOrder(String id, String action, {ApiObject? fields});
}

class BackendManagementApi implements ManagementApi {
  const BackendManagementApi(this._api);
  final BackendApi _api;

  @override
  Future<List<ApiObject>> rows(ManagementList list, String? status) async {
    if (list == ManagementList.applications && status == null) {
      final groups = await Future.wait(
        adminKitchenStatuses.map((status) => rows(list, status)),
      );
      return List.unmodifiable(
        {
          for (final group in groups)
            for (final row in group) apiId(row): row,
        }.values,
      );
    }
    return _api.list(
      list.path,
      query: status == null ? null : {'status': status},
      authenticated: list.role.isNotEmpty,
    );
  }

  @override
  Future<ApiObject?> ownKitchen() async {
    try {
      return await _api.object('GET', '/me/kitchen', authenticated: true);
    } on ApiFailure catch (error) {
      if (error.status == 404 && error.code == 'kitchen_not_found') return null;
      rethrow;
    }
  }

  @override
  Future<void> saveKitchen(ApiObject fields, {required bool existing}) async {
    await _api.object(
      existing ? 'PATCH' : 'POST',
      existing ? '/me/kitchen' : '/kitchens',
      authenticated: true,
      body: kitchenApplicationPayload(fields),
    );
  }

  @override
  Future<void> reviewKitchen(
    String id, {
    required bool approve,
    String? notes,
  }) async {
    await _api.object(
      'POST',
      '/admin/kitchens/${apiPath(id)}/${approve ? 'approve' : 'reject'}',
      authenticated: true,
      body: approve ? null : {'notes': notes},
    );
  }

  @override
  Future<ApiObject> changeRole(
    String userId,
    String role, {
    required bool grant,
  }) => _api.object(
    grant ? 'POST' : 'DELETE',
    '/admin/users/${apiPath(userId)}/roles${grant ? '' : '/${apiPath(role)}'}',
    authenticated: true,
    body: grant ? {'role': role} : null,
  );

  @override
  Future<void> saveTaxonomy(
    ManagementList list,
    String id,
    ApiObject fields,
  ) async {
    await _api.object(
      id.isEmpty ? 'POST' : 'PATCH',
      '/admin${list.path}${id.isEmpty ? '' : '/${apiPath(id)}'}',
      authenticated: true,
      body: fields,
    );
  }

  @override
  Future<void> setKitchenOpen(bool open) async {
    final row = await _api.object(
      'PATCH',
      '/me/kitchen/open',
      authenticated: true,
      body: {'is_open_now': open},
    );
    if (row['is_open_now'] != open) {
      throw const ApiFailure('تعذّر تأكيد حالة المطبخ. حدّث الحالة.');
    }
  }

  @override
  Future<void> saveCuisines(Set<String> ids) async {
    await _api.object(
      'PUT',
      '/me/kitchen/cuisines',
      authenticated: true,
      body: {'cuisine_ids': ids.toList()},
    );
  }

  @override
  Future<void> saveDish(String id, ApiObject fields) async {
    await _api.object(
      id.isEmpty ? 'POST' : 'PATCH',
      '/me/dishes${id.isEmpty ? '' : '/${apiPath(id)}'}',
      authenticated: true,
      body: fields,
    );
  }

  @override
  Future<void> deleteDish(String id) async {
    await _api.request(
      'DELETE',
      '/me/dishes/${apiPath(id)}',
      authenticated: true,
    );
  }

  @override
  Future<void> moveOrder(String id, String action, {ApiObject? fields}) async {
    final result = await _api.object(
      'POST',
      '/me/kitchen/orders/${apiPath(id)}/$action',
      authenticated: true,
      body: fields,
    );
    final expected = switch (action) {
      'accept' => 'accepted',
      'reject' => 'rejected',
      _ => fields?['status'],
    };
    if (apiId(result) != id || result['status'] != expected) {
      throw const ApiFailure(
        'تعذّر تأكيد حالة الطلب. راجع الطلبات قبل إعادة المحاولة.',
        uncertain: true,
      );
    }
  }
}

const cookOrdersKey = (ManagementList.orders, null);

// Only the approved cook workspace subscribes. The order tab can be offscreen.
final cookOrderFeedProvider = Provider.autoDispose<void>((ref) {
  final user = ref.watch(sessionProvider.select((s) => s.value));
  if (appPreview || user?.isCook != true) return;
  final provider = managementRowsProvider(cookOrdersKey);
  pollInForeground(ref, const Duration(seconds: 5), () async {
    if (ref.read(provider).isLoading) return;
    try {
      ref.invalidate(provider);
      await ref.read(provider.future);
    } on Exception {
      // The order list exposes the error and keeps the last successful rows.
    }
  });
});
