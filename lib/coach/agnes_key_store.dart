import 'package:flutter/foundation.dart';

import 'package:chessdex/game/secret_store.dart';

/// The player's Agnes AI key, kept in the keychain like platform passwords.
/// Without a key every coach feature still works on built-in lines.
///
/// For local runs a key can also come from
/// `--dart-define=AGNES_API_KEY=sk-...` (never stored).
class AgnesKeyStore extends ChangeNotifier {
  AgnesKeyStore._();

  static final AgnesKeyStore instance = AgnesKeyStore._();

  static const _storageKey = 'agnes.apiKey';
  static const _fromEnv = String.fromEnvironment('AGNES_API_KEY');

  String? _key;
  bool _loaded = false;

  /// Tests and previews set this instead of touching the keychain.
  @visibleForTesting
  static String? debugKey;

  String? get key => debugKey ?? (_fromEnv.isNotEmpty ? _fromEnv : _key);
  bool get hasKey => (key ?? '').isNotEmpty;
  bool get loaded => _loaded;

  Future<void> load() async {
    try {
      _key = await SecretStore.instance.read(_storageKey);
    } catch (e) {
      debugPrint('AgnesKeyStore.load failed: $e');
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> save(String value) async {
    final trimmed = value.trim();
    _key = trimmed.isEmpty ? null : trimmed;
    notifyListeners();
    try {
      await SecretStore.instance.write(_storageKey, _key);
    } catch (e) {
      debugPrint('AgnesKeyStore.save failed: $e');
    }
  }

  Future<void> clear() => save('');

  /// "sk-abcd…wxyz" — enough to recognise, not enough to leak.
  String? get masked {
    final k = key;
    if (k == null || k.length < 12) return k == null ? null : '••••';
    return '${k.substring(0, 7)}…${k.substring(k.length - 4)}';
  }
}
