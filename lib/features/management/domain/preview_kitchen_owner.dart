String? previewKitchenPhone(Object? value) {
  if (value is! String) return null;
  final phone = value.replaceAll(RegExp(r'[\s()-]'), '');
  if (!RegExp(r'^\+?[0-9]{7,15}$').hasMatch(phone)) return null;
  if (RegExp(r'^09[0-9]{8}$').hasMatch(phone)) {
    return '+963${phone.substring(1)}';
  }
  if (phone.startsWith('00')) return '+${phone.substring(2)}';
  return phone.startsWith('+') ? phone : '+$phone';
}

String? previewKitchenOwnerPhone(Map<String, dynamic>? kitchen) =>
    previewKitchenPhone(kitchen?['owner_phone']) ??
    previewKitchenPhone(kitchen?['contact_phone']);

bool ownsPreviewKitchen(Map<String, dynamic>? kitchen, String? phone) {
  final owner = previewKitchenOwnerPhone(kitchen);
  return owner != null && owner == previewKitchenPhone(phone);
}

bool canLinkPreviewKitchen(
  Map<String, dynamic>? kitchen,
  String? phone,
  String? cookSession,
) {
  if (kitchen == null ||
      previewKitchenOwnerPhone(kitchen) != null ||
      previewKitchenPhone(phone) == null) {
    return false;
  }
  final cookVersion = kitchen['cook_login_version'];
  return cookVersion == null || cookVersion == cookSession;
}
