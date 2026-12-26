// When the app lock is on, Kashew asks again for the fingerprint, face or
// screen lock after it has been in the background for a while, not only when
// it starts. The wait is a setting ("relockAfterMinutes"):
// 0 locks as soon as the app leaves the screen, -1 only locks at start.
class AppLock {
  static const int onlyAtStart = -1;

  // The choices offered in Settings, in minutes
  static const List<int> choices = [0, 1, 5, 15, onlyAtStart];

  static bool shouldLock({
    required DateTime? backgroundedAt,
    required DateTime now,
    required int relockAfterMinutes,
  }) {
    if (backgroundedAt == null || relockAfterMinutes < 0) return false;
    return now.difference(backgroundedAt) >=
        Duration(minutes: relockAfterMinutes);
  }
}
