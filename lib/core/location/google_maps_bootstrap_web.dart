import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

@JS('window.minAlBaytGoogleMapsReady')
external set _onReady(JSFunction? callback);

@JS('window.gm_authFailure')
external set _onAuthFailure(JSFunction callback);

final googleMapsAuthFailed = ValueNotifier(false);
Future<void>? _loading;

Future<void> prepareGoogleMaps(String key) async {
  final loading = _loading ??= _load(key);
  try {
    await loading;
  } on Exception {
    if (identical(_loading, loading)) _loading = null;
    rethrow;
  }
}

Future<void> _load(String key) async {
  googleMapsAuthFailed.value = false;
  final ready = Completer<void>();
  _onReady = (() {
    if (!ready.isCompleted) ready.complete();
  }).toJS;
  _onAuthFailure = (() {
    googleMapsAuthFailed.value = true;
    if (!ready.isCompleted) {
      ready.completeError(
        const FormatException('Google Maps authorization failed.'),
      );
    }
  }).toJS;
  final script = web.HTMLScriptElement()
    ..async = true
    ..src = Uri.https('maps.googleapis.com', '/maps/api/js', {
      'key': key,
      'callback': 'minAlBaytGoogleMapsReady',
      'loading': 'async',
      'v': 'quarterly',
      'language': 'ar',
      'region': 'SY',
    }).toString();
  script.addEventListener(
    'error',
    ((web.Event _) {
      if (!ready.isCompleted) {
        ready.completeError(
          const FormatException('Google Maps could not load.'),
        );
      }
    }).toJS,
  );
  web.document.head!.appendChild(script);
  try {
    await ready.future.timeout(const Duration(seconds: 15));
  } on Exception {
    script.remove();
    rethrow;
  } finally {
    _onReady = null;
  }
}
