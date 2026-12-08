library;

import '../../core/result.dart';
import '../entities/entities.dart';

abstract interface class ResultReviewRepository {
  Future<Result<ResultReview?>> forRecord(String recordId);

  Future<Result<List<ResultReview>>> queueFor(String staffId);

  Future<Result<List<ResultReview>>> openReviews({
    bool needsAttentionOnly = false,
  });

  Future<Result<ResultReview>> assign({
    required String id,
    required String ownerStaffId,
    String? note,
    int? expectedVersion,
  });

  Future<Result<ResultReview>> startReview({
    required String id,
    required String staffId,
    int? expectedVersion,
  });

  Future<Result<ResultReview>> escalate({
    required String id,
    required String staffId,
    required String coverageStaffId,
    required String note,
    int? expectedVersion,
  });

  Future<Result<ResultReview>> resolve({
    required String id,
    required String staffId,
    required String note,
    int? expectedVersion,
  });
}
