import 'package:flutter_test/flutter_test.dart';
import 'package:watch_guard_flutter/core/helpers/time_helper.dart';

void main() {
  test('timestamp labels keep sub-minute values in seconds', () {
    final now = DateTime.utc(2026, 4, 30, 4, 5);

    expect(
      TimeHelper.formatTimestampLabel(
        now.subtract(const Duration(seconds: 50)).toIso8601String(),
        now: now,
      ),
      '50 сек назад',
    );
    expect(
      TimeHelper.formatTimestampLabel(
        now.subtract(const Duration(seconds: 59)).toIso8601String(),
        now: now,
      ),
      '59 сек назад',
    );
    expect(
      TimeHelper.formatTimestampLabel(
        now.subtract(const Duration(minutes: 2)).toIso8601String(),
        now: now,
      ),
      '2 мин назад',
    );
  });

  test('next due labels show seconds under one minute', () {
    final now = DateTime.utc(2026, 4, 30, 4, 5);

    expect(
      TimeHelper.formatNextDueLabelSeconds(
        now.subtract(const Duration(seconds: 10)).toIso8601String(),
        60,
        now: now,
      ),
      'через 50 сек',
    );
  });
}
