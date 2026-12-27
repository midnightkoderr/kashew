// Why a file can't be restored. Kept apart from restoreDatabase.dart, which needs
// SQLite and can't be used on web.
enum BackupProblem { notKashewBackup, damaged, newerVersion }

class BackupRejected implements Exception {
  const BackupRejected(this.problem);
  final BackupProblem problem;

  @override
  String toString() => "Backup rejected: " + problem.name;
}
