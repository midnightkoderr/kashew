import 'package:budget/struct/csvDuplicates.dart';
import 'package:flutter_test/flutter_test.dart';

String key({
  String walletFk = "0",
  DateTime? date,
  double amount = -250,
  String name = "Coffee",
}) =>
    CsvDuplicates.key(
      walletFk: walletFk,
      date: date ?? DateTime(2026, 12, 20, 9, 30, 15),
      amount: amount,
      name: name,
    );

void main() {
  group('CsvDuplicates.key', () {
    test('ignores seconds, title case and spaces at the ends', () {
      expect(
        key(date: DateTime(2026, 12, 20, 9, 30, 59), name: "  coffee "),
        key(),
      );
    });

    test('a different minute, amount, title or account is not a duplicate',
        () {
      expect(key(date: DateTime(2026, 12, 20, 9, 31)), isNot(key()));
      expect(key(amount: -251), isNot(key()));
      expect(key(name: "Tea"), isNot(key()));
      expect(key(walletFk: "1"), isNot(key()));
    });

    test('amounts are compared to the cent', () {
      expect(key(amount: -250.001), key(amount: -250));
      expect(key(amount: -250.01), isNot(key(amount: -250)));
    });
  });

  group('CsvDuplicates.indexesToImport', () {
    test('importing the same file again adds nothing', () {
      final rows = [key(), key(name: "Tea"), key(amount: 5000, name: "Salary")];
      expect(CsvDuplicates.indexesToImport(rows, rows), isEmpty);
    });

    test('only new rows are imported, in order', () {
      expect(
        CsvDuplicates.indexesToImport(
          [key(name: "Tea")],
          [key(), key(name: "Tea"), key(name: "Lunch")],
        ),
        [0, 2],
      );
    });

    test('one saved transaction stands in for one row only', () {
      // Two identical coffees in the file, one already saved: import one
      expect(CsvDuplicates.indexesToImport([key()], [key(), key()]), [1]);
    });

    test('everything is imported when nothing is saved', () {
      expect(CsvDuplicates.indexesToImport([], [key(), key()]), [0, 1]);
    });
  });
}
