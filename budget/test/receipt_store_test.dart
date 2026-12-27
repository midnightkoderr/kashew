import 'dart:io';

import 'package:budget/struct/receiptStore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late ReceiptStore store;
  late String picture;

  setUp(() {
    root = Directory.systemTemp.createTempSync('receipts');
    store = ReceiptStore(Directory('${root.path}/receipts'));
    picture = '${root.path}/picture.jpg';
    File(picture).writeAsStringSync('picture');
  });
  tearDown(() => root.deleteSync(recursive: true));

  List<String> marked() {
    final folder = Directory('${root.path}/receipts/deleted');
    return folder.existsSync()
        ? folder.listSync().map((f) => f.uri.pathSegments.last).toList()
        : [];
  }

  test('photos belong to one transaction and keep their order', () async {
    expect(store.photosOf('a'), isEmpty);
    await store.add('a', picture);
    await store.add('a', picture);
    await store.add('a__b', picture);
    expect(store.photosOf('a').length, 2);
    expect(store.photosOf('a__b').length, 1);
    expect(store.photosOf('a').first.readAsStringSync(), 'picture');
    expect(File(picture).existsSync(), isTrue);
  });

  test('odd keys give safe file names', () async {
    await store.add('../x/ü', picture);
    expect(store.photosOf('../x/ü').single.parent.path, store.directory.path);
  });

  test('a deleted photo is marked for the backup', () async {
    await store.add('a', picture);
    final photo = store.photosOf('a').single;
    await store.delete(photo);
    expect(store.photosOf('a'), isEmpty);
    expect(marked(), [photo.uri.pathSegments.last]);
  });

  test('photos come back with their transaction', () async {
    await store.add('a', picture);
    await store.cleanUp({});
    expect(store.all(), isEmpty);
    await store.cleanUp({'a'});
    expect(store.all().length, 1);
    await store.cleanUp({});
    // Undone before the next clean-up
    expect(store.photosOf('a').length, 1);
    expect(marked(), isEmpty);
  });

  test('photos without a transaction go after 30 days', () async {
    await store.add('a', picture);
    await store.add('b', picture);
    // The photo can be old, only the time without a transaction counts
    store.photosOf('a').single.setLastModifiedSync(DateTime(2020));
    final start = DateTime(2027);
    await store.cleanUp({'b'}, now: start);
    await store.cleanUp({'b'}, now: start.add(const Duration(days: 29)));
    expect(marked(), isEmpty);
    await store.cleanUp({'b'}, now: start.add(const Duration(days: 31)));
    expect(marked().length, 1);
    expect(store.photosOf('a'), isEmpty);
    expect(store.photosOf('b').length, 1);
  });
}
