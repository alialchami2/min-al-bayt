import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://min-albait.onrender.com',
);
const appPreview = bool.fromEnvironment('APP_PREVIEW');
const adminOnly = bool.fromEnvironment('APP_ADMIN_ONLY') && !appPreview;
const includeSampleKitchens =
    bool.fromEnvironment('INCLUDE_SAMPLE_KITCHENS') &&
    !appPreview &&
    !adminOnly;

final dioProvider = Provider<Dio>((ref) {
  final client = Dio(
    BaseOptions(
      baseUrl: apiBaseUrl,
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 60),
    ),
  );
  ref.onDispose(() => client.close(force: true));
  return client;
});
