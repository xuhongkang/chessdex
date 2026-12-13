import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/game/credential_store.dart';
import 'package:chessdex/game/secret_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('platforms and the AI key share the item without clobbering', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final storage = const FlutterSecureStorage();
    final secrets = SecretStore(storage: storage);
    final creds = CredentialStore(secrets: secrets);

    await creds.save(
      ChessPlatform.lichess,
      const StoredCredentials(username: 'a', password: '1'),
    );
    await creds.save(
      ChessPlatform.chesscom,
      const StoredCredentials(username: 'b', password: '2'),
    );
    await secrets.write('agnes.apiKey', 'sk-2');
    await creds.clear(ChessPlatform.lichess);

    final fresh = CredentialStore(secrets: SecretStore(storage: storage));
    expect(await fresh.load(ChessPlatform.lichess), isNull);
    expect((await fresh.load(ChessPlatform.chesscom))?.username, 'b');
    expect(await SecretStore(storage: storage).read('agnes.apiKey'), 'sk-2');
    expect((await storage.readAll()).length, 1);
  });
}
