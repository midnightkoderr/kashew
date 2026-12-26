import 'package:budget/struct/appLock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final left = DateTime(2026, 12, 26, 10, 0, 0);

  bool lockAfter(Duration away, int relockAfterMinutes) => AppLock.shouldLock(
        backgroundedAt: left,
        now: left.add(away),
        relockAfterMinutes: relockAfterMinutes,
      );

  group('AppLock.shouldLock', () {
    test('locks once the app was away for the chosen time', () {
      expect(lockAfter(Duration(seconds: 59), 1), isFalse);
      expect(lockAfter(Duration(minutes: 1), 1), isTrue);
      expect(lockAfter(Duration(minutes: 4), 5), isFalse);
      expect(lockAfter(Duration(minutes: 20), 15), isTrue);
    });

    test('immediately locks after any time away', () {
      expect(lockAfter(Duration.zero, 0), isTrue);
    });

    test('never locks again when set to only at start', () {
      expect(lockAfter(Duration(days: 3), AppLock.onlyAtStart), isFalse);
    });

    test('never locks when the app did not leave the screen', () {
      expect(
        AppLock.shouldLock(
            backgroundedAt: null, now: left, relockAfterMinutes: 0),
        isFalse,
      );
    });
  });
}
