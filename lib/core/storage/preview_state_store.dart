import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../network/backend_api.dart';

class PreviewStateStore<T> {
  PreviewStateStore({
    required this.key,
    required this.empty,
    required this.decode,
    required this.encode,
  });

  static const _storage = FlutterSecureStorage();
  final String key;
  final T empty;
  final T Function(Map<String, dynamic>) decode;
  final Map<String, Object?> Function(T) encode;
  Future<void> _pending = Future<void>.value();

  Future<T> read() async {
    await _pending;
    return _load();
  }

  Future<T> _load() async {
    try {
      final raw = await _storage.read(key: key);
      return raw == null
          ? empty
          : decode(jsonDecode(raw) as Map<String, dynamic>);
    } on Exception {
      throw const ApiFailure('تعذّرت قراءة بيانات المعاينة المحفوظة.');
    }
  }

  Future<R> update<R>(FutureOr<(T, R)> Function(T current) change) {
    final write = _pending.then((_) async {
      final current = await _load();
      final (next, result) = await change(current);
      if (!identical(next, current)) {
        try {
          await _storage.write(key: key, value: jsonEncode(encode(next)));
        } on Exception {
          throw const ApiFailure(
            'تعذّر الحفظ على هالجهاز. تأكد إنو تخزين المتصفح متاح.',
          );
        }
      }
      return result;
    });
    _pending = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return write;
  }
}
