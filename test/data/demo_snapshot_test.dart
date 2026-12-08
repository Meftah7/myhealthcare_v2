import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/data/seed/seeder.dart';

void main() {
  test('shipped demo snapshot matches the current schema and seed', () async {
    final shipped = File('web/demo_seed.sqlite');
    expect(shipped.existsSync(), isTrue, reason: 'snapshot missing');

    final temp = await Directory.systemTemp.createTemp('demo-snapshot-');
    addTearDown(() => temp.delete(recursive: true));
    final copy = await shipped.copy(
      '${temp.path}${Platform.pathSeparator}demo.sqlite',
    );

    final db = AppDatabase(NativeDatabase(copy));
    addTearDown(db.close);
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    final seed = await db
        .customSelect('SELECT seed_version FROM app_settings WHERE id = 1')
        .getSingle();

    expect(
      version.read<int>('user_version'),
      db.schemaVersion,
      reason: 'schema changed — regenerate the snapshot',
    );
    expect(
      seed.read<int>('seed_version'),
      Seeder.seedVersion,
      reason: 'seed data changed — regenerate the snapshot',
    );
    final admin = await (db.select(
      db.users,
    )..where((u) => u.email.equals('admin@myhealth.demo'))).getSingleOrNull();
    expect(admin, isNotNull);
  });
}
