import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client.dart';
import '../../checkout/application/orders_provider.dart';
import '../domain/kitchen_details.dart';

typedef SavedKitchen = ({String title, String address, String photo});

final favoriteKitchensProvider =
    AsyncNotifierProvider.family<
      FavoriteKitchens,
      Map<String, SavedKitchen>,
      String
    >(FavoriteKitchens.new, retry: (_, _) => null);

class FavoriteKitchens extends AsyncNotifier<Map<String, SavedKitchen>> {
  FavoriteKitchens(this._scope);

  static const _storage = FlutterSecureStorage();
  final String _scope;
  Future<void> _pendingWrite = Future<void>.value();

  String get _key => 'min-al-bayt.favorite-kitchens:$_scope';

  @override
  Future<Map<String, SavedKitchen>> build() async {
    final retired = appPreview
        ? await ref.watch(previewRetiredKitchenIdsProvider.future)
        : const <String>{};
    final stored = await _storage.read(key: _key);
    if (stored == null) return const {};
    final json = jsonDecode(stored) as Map<String, dynamic>;
    json.removeWhere((id, _) => retired.contains(id));
    return Map.unmodifiable(
      json.map((id, row) {
        final [title, address, photo] = (row as List).cast<String>();
        return MapEntry(id, (title: title, address: address, photo: photo));
      }),
    );
  }

  Future<void> toggle(KitchenDetails kitchen) => _update((favorites) {
    if (favorites.remove(kitchen.id) != null) return;
    final photo = kitchen.portrait.isEmpty ? kitchen.cover : kitchen.portrait;
    favorites[kitchen.id] = (
      title: kitchen.title,
      address: kitchen.address,
      photo: photo.startsWith('data:') ? '' : photo,
    );
  });

  Future<void> remove(String id) =>
      _update((favorites) => favorites.remove(id));

  Future<void> _update(void Function(Map<String, SavedKitchen>) change) {
    final write = _pendingWrite.then((_) async {
      final next = {...await future};
      change(next);
      await _storage.write(
        key: _key,
        value: jsonEncode(
          next.map(
            (id, kitchen) =>
                MapEntry(id, [kitchen.title, kitchen.address, kitchen.photo]),
          ),
        ),
      );
      if (ref.mounted) state = AsyncData(Map.unmodifiable(next));
    });
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }
}
