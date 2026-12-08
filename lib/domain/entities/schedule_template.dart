library;

import 'package:freezed_annotation/freezed_annotation.dart';

part 'schedule_template.freezed.dart';

@freezed
abstract class ScheduleTemplate with _$ScheduleTemplate {
  const factory ScheduleTemplate({
    required String id,
    required String staffId,

    required int weekday,

    required int startMinutes,
    required int endMinutes,
    required int slotMinutes,
  }) = _ScheduleTemplate;
}

class NewScheduleTemplate {
  const NewScheduleTemplate({
    required this.weekday,
    required this.startMinutes,
    required this.endMinutes,
    this.slotMinutes = 20,
  });

  final int weekday;
  final int startMinutes;
  final int endMinutes;
  final int slotMinutes;
}
