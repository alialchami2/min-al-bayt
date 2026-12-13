import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/backend_api.dart';
import '../../../core/storage/preview_state_store.dart';

class AccountUser {
  AccountUser.fromJson(ApiObject json)
    : id = apiId(json),
      phone = apiText(json['phone']),
      name = apiText(json['name']),
      locale = apiText(json['locale']),
      roles = Set.unmodifiable(
        (json['roles'] as List? ?? const []).whereType<String>(),
      );

  final String id;
  final String phone;
  final String name;
  final String locale;
  final Set<String> roles;

  bool get isAdmin => roles.contains('admin');
  bool get isCook => roles.contains('cook');
}

final sessionProvider = AsyncNotifierProvider<SessionController, AccountUser?>(
  SessionController.new,
  retry: (_, _) => null,
);

const previewSignInCode = '012345';

String _asciiDigits(String value) =>
    value.replaceAllMapped(RegExp('[٠-٩۰-۹]'), (match) {
      final digit = match[0]!.codeUnitAt(0);
      final zero = digit < 0x06f0 ? 0x0660 : 0x06f0;
      return (digit - zero).toString();
    });

final accountStorageScopeProvider = Provider<String>((ref) {
  if (appPreview) return 'preview';
  final userId = ref.watch(
    sessionProvider.select((session) => session.value?.id),
  );
  return '$apiBaseUrl:${userId ?? 'guest'}';
});

class SessionController extends AsyncNotifier<AccountUser?> {
  static const _storage = FlutterSecureStorage(
    webOptions: WebOptions(useSessionStorage: true),
  );
  static const _key = 'min-al-bayt.session:$apiBaseUrl';
  static const _previewPhoneKey = 'min-al-bayt.preview-buyer-phone';
  final _previewNames = PreviewStateStore<Map<String, String>>(
    key: 'min-al-bayt.preview-buyer-names.v1',
    empty: const {},
    decode: (json) => Map<String, String>.from(json),
    encode: (names) => names,
  );
  Future<void> _storageQueue = Future<void>.value();
  String? _previewOtpPhone;

  BackendApi get _api => ref.read(backendApiProvider);
  ApiCredentials get _credentials => ref.read(apiCredentialsProvider);

  @override
  Future<AccountUser?> build() async {
    if (appPreview) {
      try {
        final phone = await _storage.read(key: _previewPhoneKey);
        return phone == null ? null : await _loadPreviewBuyer(phone);
      } on Exception {
        return null;
      }
    }
    final credentials = _credentials;
    credentials.onExpired = _expire;
    ref.onDispose(() => credentials.onExpired = null);
    String? token;
    try {
      token = await _storage.read(key: _key);
    } on Exception {
      return null;
    }
    if (!ref.mounted || token == null || token.isEmpty) return null;
    credentials.token = token;
    try {
      return AccountUser.fromJson(
        await _api.object('GET', '/me', authenticated: true),
      );
    } on ApiFailure catch (error) {
      if (error.status == 401) return null;
      rethrow;
    }
  }

  void _expire(String token) {
    if (!ref.mounted || _credentials.token != token) return;
    _credentials.token = null;
    state = const AsyncData(null);
    unawaited(_store(null));
  }

  Future<void> _store(String? token) =>
      _storageQueue = _storageQueue.then((_) => _storeToken(token));

  Future<void> _storeToken(String? token) async {
    try {
      if (token == null) {
        await _storage.delete(key: _key);
      } else {
        await _storage.write(key: _key, value: token);
      }
    } on Exception {
      // The active session still works when browser or platform storage is unavailable.
    }
  }

  Future<void> sendCode(String phone) async {
    if (appPreview) {
      final normalized = _previewPhone(phone);
      if (!RegExp(r'^\+?[0-9]{7,15}$').hasMatch(normalized)) {
        throw const ApiFailure('أدخل رقم هاتف صالح للمعاينة.');
      }
      _previewOtpPhone = normalized;
    } else {
      await _api.request('POST', '/auth/otp', body: {'phone': phone});
    }
  }

  AccountUser _previewBuyer(String phone, String name) => AccountUser.fromJson({
    'public_id': 'preview-buyer',
    'phone': phone,
    'name': name,
  });

  Future<AccountUser> _loadPreviewBuyer(String phone) async =>
      _previewBuyer(phone, (await _previewNames.read())[phone] ?? '');

  String _previewPhone(String phone) =>
      _asciiDigits(phone).replaceAll(RegExp(r'[\s()-]'), '');

  Future<void> verify(String phone, String code) async {
    final digits = _asciiDigits(code);
    if (!RegExp(r'^[0-9]{6}$').hasMatch(digits)) {
      throw const ApiFailure('اكتب رمز التحقق من 6 أرقام.');
    }
    if (appPreview) {
      final normalized = _previewPhone(phone);
      if (_previewOtpPhone != normalized || digits != previewSignInCode) {
        throw const ApiFailure('رمز التحقق غير صحيح.', code: 'otp_invalid');
      }
      final user = await _loadPreviewBuyer(normalized);
      await _storage.write(key: _previewPhoneKey, value: normalized);
      _previewOtpPhone = null;
      if (ref.mounted) state = AsyncData(user);
      return;
    }
    final result = await _api.object(
      'POST',
      '/auth/verify',
      body: {'phone': phone, 'code': digits},
    );
    final token = apiText(result['token']);
    final user = AccountUser.fromJson(apiObject(result['user']));
    if (token.isEmpty || user.id.isEmpty)
      throw const FormatException('Invalid session response');
    if (!ref.mounted) return;
    _credentials.token = token;
    await _store(token);
    if (ref.mounted && _credentials.token == token) state = AsyncData(user);
  }

  Future<void> refresh() =>
      _update(() => _api.object('GET', '/me', authenticated: true));

  Future<void> updateName(String name) async {
    if (appPreview) {
      final user = state.value;
      if (user == null) throw const ApiFailure('سجّل دخولك أولاً.');
      await _previewNames.update((names) {
        final updated = {...names};
        if (name.isEmpty) {
          updated.remove(user.phone);
        } else {
          updated[user.phone] = name;
        }
        return (updated, null);
      });
      if (ref.mounted && state.value?.phone == user.phone) {
        state = AsyncData(_previewBuyer(user.phone, name));
      }
      return;
    }
    await _update(
      () => _api.object(
        'PATCH',
        '/me',
        authenticated: true,
        body: {'name': name.isEmpty ? null : name},
      ),
    );
  }

  Future<void> requestPhoneChange({String? phone}) async => _api.request(
    'POST',
    phone == null ? '/me/phone/current' : '/me/phone',
    authenticated: true,
    body: phone == null ? null : {'phone': phone},
  );

  Future<void> confirmCurrentPhone(String code) async => _api.request(
    'POST',
    '/me/phone/current/verify',
    authenticated: true,
    body: {'code': code},
  );

  Future<void> confirmNewPhone(String phone, String code) => _update(
    () => _api.object(
      'POST',
      '/me/phone/verify',
      authenticated: true,
      body: {'phone': phone, 'code': code},
    ),
  );

  Future<void> _update(Future<ApiObject> Function() load) async {
    final token = _credentials.token;
    final user = AccountUser.fromJson(await load());
    if (ref.mounted && token != null && _credentials.token == token)
      state = AsyncData(user);
  }

  Future<void> signOut({bool all = false}) async {
    if (appPreview) {
      await _storage.delete(key: _previewPhoneKey);
      if (ref.mounted) state = const AsyncData(null);
      return;
    }
    final token = _credentials.token;
    await _api.request(
      'POST',
      all ? '/auth/logout-all' : '/auth/logout',
      authenticated: true,
    );
    if (token != null) _expire(token);
  }

  Future<void> deleteAccount() async {
    final token = _credentials.token;
    await _api.request('DELETE', '/me', authenticated: true);
    if (token != null) _expire(token);
  }
}
