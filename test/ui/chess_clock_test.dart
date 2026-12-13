import 'package:flutter_test/flutter_test.dart';

import 'package:chessdex/ui/widgets/chess_clock.dart';

void main() {
  test('formatChessClock collapses scraped newlines', () {
    expect(formatChessClock('0\n:\n00'), '0:00');
    expect(formatChessClock('1 : 23'), '1:23');
    expect(formatChessClock('10:05.3'), '10:05.3');
    expect(formatChessClock(''), '--:--');
  });

  test('clockSeconds parses formatted clocks', () {
    expect(clockSeconds('1:23'), 83);
    expect(clockSeconds('0:09.4'), closeTo(9.4, 1e-9));
    expect(clockSeconds('1:00:00'), 3600);
    expect(clockSeconds('∞'), isNull);
    expect(clockSeconds(''), isNull);
  });
}
