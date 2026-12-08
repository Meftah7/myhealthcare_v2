import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/data/repositories/mappers.dart';
import 'package:myhealthcare/data/seed/seeder.dart';

import '../support/test_database.dart';

void main() {
  test('an old "Not stated" issuer is read as no issuer', () async {
    final db = newTestDatabase();
    addTearDown(db.close);
    await Seeder(db).run();
    final row = (await db.select(db.medicalRecords).get()).first;

    String? issuerOf(String stored) => recordFrom(
      row.copyWith(sourceFacility: Value(stored)),
      const [],
    ).sourceFacility;

    expect(issuerOf('Not stated'), isNull);
    expect(issuerOf('City Lab'), 'City Lab');
  });
}
