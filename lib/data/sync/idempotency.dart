library;

import 'package:drift/drift.dart';

import '../../core/data/contracts.dart';
import '../../core/failures.dart';
import '../db/app_database.dart';

class IdempotencyGuard {
  IdempotencyGuard(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  Future<String?> prior(
    IdempotencyKey? key, {
    required String scope,
    required String? actorAccountId,
  }) async {
    if (key == null) return null;
    final row = await (_db.select(
      _db.idempotencyRecords,
    )..where((r) => r.key.equals(key.value))).getSingleOrNull();
    if (row == null) return null;
    if (row.scope != scope || row.actorAccountId != actorAccountId) {
      throw const ValidationFailure(
        'This request was already used for something else. Start again.',
      );
    }
    onDuplicatePrevented?.call(scope);
    return row.resultRef;
  }

  static void Function(String scope)? onDuplicatePrevented;

  Future<void> remember(
    IdempotencyKey? key, {
    required String scope,
    required String? actorAccountId,
    required String resultRef,
  }) async {
    if (key == null) return;
    await _db
        .into(_db.idempotencyRecords)
        .insert(
          IdempotencyRecordsCompanion.insert(
            key: key.value,
            scope: scope,
            actorAccountId: Value(actorAccountId),
            resultRef: resultRef,
            createdAt: _now(),
          ),
        );
  }
}
