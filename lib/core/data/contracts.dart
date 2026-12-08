library;

import 'package:flutter/foundation.dart';

import '../utils/ids.dart';

abstract final class PageLimits {
  static const defaultSize = 50;
  static const maxSize = 200;
}

@immutable
class PageRequest {
  const PageRequest({this.offset = 0, this.size = PageLimits.defaultSize})
    : assert(offset >= 0),
      assert(size > 0 && size <= PageLimits.maxSize);

  final int offset;
  final int size;

  PageRequest get next => PageRequest(offset: offset + size, size: size);
}

@immutable
class Page<T> {
  const Page({
    required this.items,
    required this.offset,
    required this.hasMore,
    this.total,
  });

  const Page.empty() : items = const [], offset = 0, hasMore = false, total = 0;

  final List<T> items;
  final int offset;

  final bool hasMore;

  final int? total;

  Page<T> append(Page<T> next) => Page(
    items: [...items, ...next.items],
    offset: offset,
    hasMore: next.hasMore,
    total: next.total ?? total,
  );
}

Future<Page<T>> loadPages<T>(
  int pages,
  Future<Page<T>> Function(PageRequest request) fetch, {
  int size = PageLimits.defaultSize,
}) async {
  var request = PageRequest(size: size);
  var all = await fetch(request);
  for (var i = 1; i < pages && all.hasMore; i++) {
    request = request.next;
    all = all.append(await fetch(request));
  }
  return all;
}

@immutable
class IdempotencyKey {
  const IdempotencyKey(this.value);

  factory IdempotencyKey.generate() => IdempotencyKey(newId('idem'));

  final String value;

  @override
  bool operator ==(Object other) =>
      other is IdempotencyKey && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'IdempotencyKey($value)';
}

@immutable
class Freshness {
  const Freshness({required this.fetchedAt, this.fromCache = false});

  factory Freshness.now() => Freshness(fetchedAt: DateTime.now());

  final DateTime fetchedAt;

  final bool fromCache;

  Duration age([DateTime? now]) =>
      (now ?? DateTime.now()).difference(fetchedAt);

  bool isStale({Duration after = const Duration(minutes: 2), DateTime? now}) =>
      fromCache || age(now) > after;
}
