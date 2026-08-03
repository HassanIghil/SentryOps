import 'package:flutter_test/flutter_test.dart';
import 'package:sentryops/services/push_service.dart';

void main() {
  test('PendingOpen consumes exactly once and notifies on every request', () {
    final pending = PendingOpen();
    var notified = 0;
    pending.addListener(() => notified++);

    expect(pending.isSet, isFalse);
    expect(pending.consume(), isFalse);

    pending.request();
    expect(notified, 1);
    expect(pending.isSet, isTrue);

    // A second tap while the flag is already set must still notify
    // listeners (no tap is ever lost).
    pending.request();
    expect(notified, 2);

    expect(pending.consume(), isTrue);
    expect(pending.isSet, isFalse);
    expect(pending.consume(), isFalse);
  });
}
