import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';

typedef ApiObject = Map<String, dynamic>;

class ApiFailure implements Exception {
  const ApiFailure(
    this.message, {
    this.status,
    this.code,
    this.uncertain = false,
    this.invalidFields = const {},
  });

  final String message;
  final int? status;
  final String? code;
  final bool uncertain;
  final Set<String> invalidFields;

  @override
  String toString() => message;
}

String apiMessage(Object error) => error is ApiFailure
    ? error.message
    : 'تعذّر تحميل البيانات. جرّب مرة تانية.';

ApiObject apiObject(Object? value) {
  if (value is Map<String, dynamic>) return value;
  throw const FormatException('Expected an API object');
}

List<ApiObject> apiRows(Object? value) {
  final rows = value is List ? value : apiObject(value)['data'];
  if (rows is! List) throw const FormatException('Expected an API list');
  return List.unmodifiable(rows.map(apiObject));
}

String apiText(Object? value) => value is String ? value : '';
int apiMoney(Object? value) => (num.tryParse('$value') ?? 0).round();
String apiId(ApiObject json) => apiText(json['public_id']);
String apiPath(String value) => Uri.encodeComponent(value);

class ApiCredentials {
  String? token;
  void Function(String token)? onExpired;
}

final apiCredentialsProvider = Provider<ApiCredentials>(
  (ref) => ApiCredentials(),
);

final backendApiProvider = Provider<BackendApi>(
  (ref) =>
      BackendApi(ref.watch(dioProvider), ref.watch(apiCredentialsProvider)),
);

class BackendApi {
  const BackendApi(this._client, this._credentials);

  final Dio _client;
  final ApiCredentials _credentials;

  Future<Object?> request(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool authenticated = false,
  }) async {
    final token = authenticated ? _credentials.token : null;
    if (authenticated && token == null) {
      throw const ApiFailure('سجّل دخولك أولاً.', status: 401);
    }
    try {
      final response = await _client.request<Object?>(
        '/api/v1$path',
        data: body,
        queryParameters: query,
        options: Options(
          method: method,
          headers: {if (token != null) 'Authorization': 'Bearer $token'},
        ),
      );
      return response.data;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      final raw = error.response?.data;
      final json = raw is Map<String, dynamic>
          ? raw
          : const <String, dynamic>{};
      if (status == 401 && token != null && _credentials.token == token) {
        _credentials.onExpired?.call(token);
      }
      final errors = json['errors'];
      final first = errors is Map ? errors.values.firstOrNull : null;
      final detail = first is List
          ? first.whereType<String>().firstOrNull
          : null;
      final serverMessage = apiText(json['message']);
      throw ApiFailure(
        detail ??
            (serverMessage.isNotEmpty && (status ?? 500) < 500
                ? serverMessage
                : 'تعذّر الاتصال بالخدمة. جرّب مرة تانية.'),
        status: status,
        code: json['code'] as String?,
        uncertain: status == null || status >= 500,
        invalidFields: errors is Map
            ? Set.unmodifiable(errors.keys.whereType<String>())
            : const {},
      );
    }
  }

  Future<ApiObject> object(
    String method,
    String path, {
    Object? body,
    bool authenticated = false,
  }) async {
    final response = apiObject(
      await request(method, path, body: body, authenticated: authenticated),
    );
    // Laravel resources wrap standalone records in data. Raw objects such as
    // the OTP token response use the top-level fields directly.
    if (response['data'] case final ApiObject record
        when !response.containsKey('public_id')) {
      return record;
    }
    return response;
  }

  Future<List<ApiObject>> list(
    String path, {
    Map<String, dynamic>? query,
    bool authenticated = false,
  }) async => apiRows(
    await request('GET', path, query: query, authenticated: authenticated),
  );
}
