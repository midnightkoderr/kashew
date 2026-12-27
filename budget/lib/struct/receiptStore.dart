import 'package:path/path.dart' as p;
import 'package:universal_io/io.dart';

// Receipt photos are files in the app's own folder, not in the database, so it
// stays small. The name says which transaction a photo belongs to:
// receipts/<transactionPk>__<number>.jpg
//
// receipts/trash:   photos of transactions that don't exist anymore. They come
//                   back with the transaction (undo, restored backup)
// receipts/deleted: empty files with the names of photos that are gone for
//                   good. The backup removes its copy too, see ReceiptBackup.kt
class ReceiptStore {
  ReceiptStore(this.directory);
  final Directory directory;

  static const Duration keepInTrash = Duration(days: 30);

  Directory get _trash => Directory(p.join(directory.path, "trash"));
  Directory get _deleted => Directory(p.join(directory.path, "deleted"));

  static String? transactionPkOf(File file) {
    String name = p.basename(file.path);
    int end = name.lastIndexOf("__");
    if (end <= 0 || name.endsWith(".jpg") == false) return null;
    return Uri.decodeComponent(name.substring(0, end));
  }

  static List<File> _photosIn(Directory folder) {
    if (folder.existsSync() == false) return [];
    return folder
        .listSync()
        .whereType<File>()
        .where((file) => transactionPkOf(file) != null)
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
  }

  List<File> all() => _photosIn(directory);

  // Oldest first
  List<File> photosOf(String transactionPk) {
    for (File file in _photosIn(_trash)) {
      if (transactionPkOf(file) == transactionPk) _move(file, directory);
    }
    return all()
        .where((file) => transactionPkOf(file) == transactionPk)
        .toList();
  }

  Future<void> add(String transactionPk, String sourcePath) async {
    await directory.create(recursive: true);
    int number = DateTime.now().millisecondsSinceEpoch;
    String path(int number) => p.join(directory.path,
        Uri.encodeComponent(transactionPk) + "__" + number.toString() + ".jpg");
    while (File(path(number)).existsSync()) number++;
    // Under another name until it is complete
    File partial = await File(sourcePath).copy(path(number) + ".part");
    await partial.rename(path(number));
  }

  Future<void> delete(File file) async {
    await _deleted.create(recursive: true);
    await File(p.join(_deleted.path, p.basename(file.path))).create();
    if (await file.exists()) await file.delete();
  }

  // Also for a photo that is only in the backup folder
  Future<void> deleteNamed(String name) =>
      delete(File(p.join(directory.path, name)));

  // Call now and then with every transaction there is
  Future<void> cleanUp(Set<String> transactionPks, {DateTime? now}) async {
    now ??= DateTime.now();
    for (File file in _photosIn(_trash)) {
      if (transactionPks.contains(transactionPkOf(file))) {
        _move(file, directory);
      } else if (now.difference(file.lastModifiedSync()) > keepInTrash) {
        await delete(file);
      }
    }
    for (File file in all()) {
      if (transactionPks.contains(transactionPkOf(file))) continue;
      // The time in the trash counts from now
      _move(file, _trash).setLastModifiedSync(now);
    }
  }

  static File _move(File file, Directory folder) {
    folder.createSync(recursive: true);
    return file.renameSync(p.join(folder.path, p.basename(file.path)));
  }
}
