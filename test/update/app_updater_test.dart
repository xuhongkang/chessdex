import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/update/app_updater.dart';

void main() {
  test('isNewer compares dotted versions', () {
    expect(AppUpdater.isNewer('1.1.1', '1.1.0'), isTrue);
    expect(AppUpdater.isNewer('1.2.0', '1.1.9'), isTrue);
    expect(AppUpdater.isNewer('2.0.0', '1.9.9'), isTrue);
    expect(AppUpdater.isNewer('1.1.0', '1.1.0'), isFalse);
    expect(AppUpdater.isNewer('1.0.9', '1.1.0'), isFalse);
    expect(AppUpdater.isNewer('v1.1.2', '1.1.1'), isTrue);
  });
}
