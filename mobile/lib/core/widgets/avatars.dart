/// The bundled avatars (STANDALONE_SPEC 21, A201): `person_01`..`person_20`.
final List<String> avatarKeys = List.unmodifiable([for (var i = 1; i <= 20; i++) 'person_${i.toString().padLeft(2, '0')}']);

/// The asset of [key], or null when there is no key or the app does not know it (the initial is shown instead).
String? avatarAsset(String? key) => key != null && avatarKeys.contains(key) ? 'assets/avatars/$key.png' : null;
