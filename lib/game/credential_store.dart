import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/game/secret_store.dart';

class StoredCredentials {
  const StoredCredentials({required this.username, required this.password});
  final String username;
  final String password;
}

class CredentialStore {
  CredentialStore({SecretStore? secrets})
    : _secrets = secrets ?? SecretStore.instance;

  final SecretStore _secrets;

  String _userKey(ChessPlatform p) => '${p.id}.username';
  String _passKey(ChessPlatform p) => '${p.id}.password';

  Future<void> save(ChessPlatform platform, StoredCredentials creds) =>
      _secrets.writeAll({
        _userKey(platform): creds.username,
        _passKey(platform): creds.password,
      });

  Future<StoredCredentials?> load(ChessPlatform platform) async {
    final user = await _secrets.read(_userKey(platform));
    final pass = await _secrets.read(_passKey(platform));
    if (user == null || pass == null) return null;
    return StoredCredentials(username: user, password: pass);
  }

  Future<void> clear(ChessPlatform platform) async {
    try {
      await _secrets.writeAll({
        _userKey(platform): null,
        _passKey(platform): null,
      });
    } catch (_) {}
  }
}
