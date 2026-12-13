import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Each mounted screen shares its provider's timer. Never queue a second
// request while the first is still running, even on a slow mobile network.
void pollInForeground(
  Ref ref,
  Duration interval,
  Future<void> Function() load,
) {
  Timer? timer;
  bool running = false;
  bool listening = true;
  bool visible =
      (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) ==
      AppLifecycleState.resumed;

  Future<void> tick() async {
    if (!ref.mounted || running || !visible || !listening) return;
    running = true;
    try {
      await load();
    } finally {
      running = false;
    }
  }

  void update({bool immediately = false}) {
    timer?.cancel();
    if (!ref.mounted || !visible || !listening) return;
    timer = Timer.periodic(interval, (_) => unawaited(tick()));
    if (immediately) scheduleMicrotask(tick);
  }

  final lifecycle = AppLifecycleListener(
    onStateChange: (state) {
      visible = state == AppLifecycleState.resumed;
      update(immediately: visible);
    },
  );
  ref.onCancel(() {
    listening = false;
    update();
  });
  ref.onResume(() {
    listening = true;
    update(immediately: true);
  });
  ref.onDispose(() {
    timer?.cancel();
    lifecycle.dispose();
  });
  update();
}
