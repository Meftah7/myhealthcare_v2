library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../failures.dart';
import 'contracts.dart';

@immutable
sealed class DataState<T> {
  const DataState();

  factory DataState.fromAsync(
    AsyncValue<T> value, {
    Freshness? freshness,
    Duration staleAfter = const Duration(minutes: 2),
  }) {
    final previous = value.hasValue ? value.value : null;
    if (value.hasError) {
      final error = value.error;
      return switch (error) {
        AccessDeniedFailure() ||
        SessionExpiredFailure() => DataAccessDenied<T>(error as AuthFailure),
        ConflictFailure() => DataConflict<T>(error, previous),
        OfflineFailure() => DataOffline<T>(previous, freshness),
        Failure() => DataFailed<T>(error, previous),
        _ => DataFailed<T>(UnexpectedFailure.from(error!), previous),
      };
    }
    if (value.isLoading) {
      return value.hasValue
          ? DataRefreshing<T>(previous as T, freshness)
          : DataInitial<T>();
    }
    final data = value.value as T;
    if (freshness != null && freshness.isStale(after: staleAfter)) {
      return DataStale<T>(data, freshness);
    }
    return DataReady<T>(data, freshness);
  }

  T? get data => null;

  bool get isAuthoritative => false;
}

class DataInitial<T> extends DataState<T> {
  const DataInitial();
}

class DataReady<T> extends DataState<T> {
  const DataReady(this.value, [this.freshness]);
  final T value;
  final Freshness? freshness;
  @override
  T get data => value;
  @override
  bool get isAuthoritative => true;
}

class DataRefreshing<T> extends DataState<T> {
  const DataRefreshing(this.value, [this.freshness]);
  final T value;
  final Freshness? freshness;
  @override
  T get data => value;
}

class DataStale<T> extends DataState<T> {
  const DataStale(this.value, this.freshness);
  final T value;
  final Freshness freshness;
  @override
  T get data => value;
}

class DataOffline<T> extends DataState<T> {
  const DataOffline(this.value, [this.freshness]);
  final T? value;
  final Freshness? freshness;
  @override
  T? get data => value;
}

class DataPartial<T> extends DataState<T> {
  const DataPartial(this.value, this.failures);
  final T value;
  final List<Failure> failures;
  @override
  T get data => value;
}

class DataConflict<T> extends DataState<T> {
  const DataConflict(this.failure, [this.value]);
  final ConflictFailure failure;
  final T? value;
  @override
  T? get data => value;
}

class DataAccessDenied<T> extends DataState<T> {
  const DataAccessDenied(this.failure);
  final AuthFailure failure;
}

class DataFailed<T> extends DataState<T> {
  const DataFailed(this.failure, [this.value]);
  final Failure failure;
  final T? value;
  @override
  T? get data => value;
}

extension AsyncCountX<T> on AsyncValue<List<T>> {
  int? get countOrNull => hasError || !hasValue ? null : value!.length;
}
