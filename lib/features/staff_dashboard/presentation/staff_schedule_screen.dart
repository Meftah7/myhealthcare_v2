library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../app/theme/theme.dart';
import '../../../core/presentation/app_card.dart';
import '../../../core/presentation/responsive.dart';
import '../../../core/presentation/states.dart';
import '../../../domain/entities/entities.dart';
import '../../../l10n/app_localizations.dart';
import '../application/staff_providers.dart';
import 'schedule_appointment_card.dart';
import 'schedule_queue_strip.dart';
import 'staff_top_actions.dart';

class StaffScheduleScreen extends ConsumerWidget {
  const StaffScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(scheduleViewProvider);
    final focused = ref.watch(scheduleFocusedDayProvider);

    void goUp(ScheduleView to) =>
        ref.read(scheduleViewProvider.notifier).state = to;

    final title = switch (view) {
      ScheduleView.year => '${focused.year}',
      ScheduleView.month => DateFormat('MMMM').format(focused),
      ScheduleView.day => DateFormat('EEE d').format(focused),
    };

    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 104,
        backgroundColor: theme.appBarTheme.backgroundColor,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        ),
        leadingWidth: view == ScheduleView.year ? null : 108,
        leading: switch (view) {
          ScheduleView.year => null,
          ScheduleView.month => _UpButton(
            label: '${focused.year}',
            onTap: () => goUp(ScheduleView.year),
          ),
          ScheduleView.day => _UpButton(
            label: DateFormat('MMM').format(focused),
            onTap: () => goUp(ScheduleView.month),
          ),
        },
        title: Text(
          title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.appBarTheme.foregroundColor,
          ),
        ),
        actions: [
          IconButton(
            tooltip: Localizations.localeOf(context).languageCode == 'ar'
                ? '\u0627\u0644\u062a\u063a\u0637\u064a\u0629 \u0648\u0627\u0644\u0625\u062c\u0627\u0632\u0627\u062a'
                : 'Cover and time off',
            onPressed: () => context.push('/staff/schedule/work'),
            icon: const Icon(Icons.event_busy_outlined),
          ),
          const StaffTopActions(),
        ],
      ),
      body: switch (view) {
        ScheduleView.year => const _YearView(),
        ScheduleView.month => const _MonthView(),
        ScheduleView.day => const _DayView(),
      },
    );
  }
}

class _UpButton extends StatelessWidget {
  const _UpButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: onTap,
        icon: Icon(rtl ? Icons.chevron_right : Icons.chevron_left, size: 20),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: TextButton.styleFrom(
          padding: const EdgeInsetsDirectional.only(end: Space.xs),
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }
}

class _YearView extends ConsumerWidget {
  const _YearView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final focused = ref.watch(scheduleFocusedDayProvider);
    final size = WindowSize.of(context);
    final columns = size.isCompact ? 3 : (size.isMedium ? 4 : 6);

    void setYear(int year) =>
        ref.read(scheduleFocusedDayProvider.notifier).state = DateTime(
          year,
          focused.month,
        );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Space.maxContentWidth),
        child: Column(
          children: [
            _StepperBar(
              label: '${focused.year}',
              onPrevious: () => setYear(focused.year - 1),
              onNext: () => setYear(focused.year + 1),
              onToday: () => _jumpToToday(ref, ScheduleView.year),
              isToday: focused.year == DateTime.now().year,
            ),
            Expanded(
              child: GridView.count(
                crossAxisCount: columns,
                padding: const EdgeInsets.fromLTRB(
                  Space.md,
                  0,
                  Space.md,
                  Space.xxl,
                ),
                mainAxisSpacing: Space.md,
                crossAxisSpacing: Space.md,
                mainAxisExtent: _MiniMonth.extentFor(context),
                children: [
                  for (var m = 1; m <= 12; m++)
                    _MiniMonth(
                      year: focused.year,
                      month: m,
                      onTap: () {
                        ref.read(scheduleFocusedDayProvider.notifier).state =
                            DateTime(focused.year, m);
                        ref.read(scheduleViewProvider.notifier).state =
                            ScheduleView.month;
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniMonth extends StatelessWidget {
  const _MiniMonth({
    required this.year,
    required this.month,
    required this.onTap,
  });

  final int year;
  final int month;
  final VoidCallback onTap;

  static const int _maxWeekRows = 6;

  static double _cellSize(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(15);

  static double extentFor(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: 'May', style: _labelStyle(context)),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final label = painter.height.ceilToDouble() + 1;
    painter.dispose();
    return Space.xs * 2 + label + Space.xxs + _cellSize(context) * _maxWeekRows;
  }

  static TextStyle? _labelStyle(BuildContext context) => Theme.of(
    context,
  ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();
    final first = DateTime(year, month);
    final lead = first.weekday - 1;
    final days = DateUtils.getDaysInMonth(year, month);
    final rows = ((lead + days) / 7).ceil();
    final isThisMonth = now.year == year && now.month == month;
    final cell = _cellSize(context);

    return Semantics(
      button: true,
      label: DateFormat('MMMM yyyy').format(first),
      excludeSemantics: true,
      child: AppCard(
        padding: const EdgeInsets.all(Space.xs),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                DateFormat('MMM').format(first),
                maxLines: 1,
                style: _labelStyle(context)?.copyWith(
                  color: isThisMonth ? scheme.primary : scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: Space.xxs),
            for (var r = 0; r < rows; r++)
              Row(
                children: [
                  for (var c = 0; c < 7; c++)
                    Expanded(
                      child: _miniCell(
                        theme,
                        r * 7 + c - lead + 1,
                        days,
                        now,
                        cell,
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _miniCell(
    ThemeData theme,
    int day,
    int days,
    DateTime now,
    double cell,
  ) {
    if (day < 1 || day > days) return SizedBox(height: cell);
    final isToday = now.year == year && now.month == month && now.day == day;
    return SizedBox(
      height: cell,
      child: Center(
        child: isToday
            ? Container(
                width: cell,
                height: cell,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 9,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onPrimary,
                  ),
                ),
              )
            : Text(
                '$day',
                style: TextStyle(
                  fontSize: 9,
                  height: 1,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
      ),
    );
  }
}

class _MonthView extends ConsumerWidget {
  const _MonthView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final focused = ref.watch(scheduleFocusedDayProvider);
    final month = ref.watch(staffMonthProvider);
    final gridStart = monthGridStart(focused);
    final now = DateTime.now();

    void setMonth(int delta) =>
        ref.read(scheduleFocusedDayProvider.notifier).state = DateTime(
          focused.year,
          focused.month + delta,
        );

    return month.when(
      loading: () => const SkeletonList(),
      error: (e, _) => ErrorStateView(
        message: t.couldNotLoadYourCalendar,
        onRetry: () => ref.invalidate(staffMonthProvider),
      ),
      data: (appts) {
        final counts = <DateTime, int>{};
        for (final a in appts) {
          final key = dayOf(a.slotStart);
          counts[key] = (counts[key] ?? 0) + 1;
        }

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Space.maxContentWidth),
            child: Column(
              children: [
                _StepperBar(
                  label: DateFormat('MMMM yyyy').format(focused),
                  onPrevious: () => setMonth(-1),
                  onNext: () => setMonth(1),
                  onToday: () => _jumpToToday(ref, ScheduleView.month),
                  isToday:
                      focused.year == now.year && focused.month == now.month,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.md),
                  child: Row(
                    children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(
                          child: Center(
                            child: Text(
                              DateFormat(
                                'E',
                              ).format(gridStart.add(Duration(days: i)))[0],
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: Space.xs),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.md,
                      0,
                      Space.md,
                      Space.md,
                    ),
                    child: Column(
                      children: [
                        for (var week = 0; week < 6; week++)
                          Expanded(
                            child: Row(
                              children: [
                                for (var d = 0; d < 7; d++)
                                  Expanded(
                                    child: _MonthCell(
                                      date: gridStart.add(
                                        Duration(days: week * 7 + d),
                                      ),
                                      inMonth:
                                          gridStart
                                              .add(Duration(days: week * 7 + d))
                                              .month ==
                                          focused.month,
                                      count:
                                          counts[gridStart.add(
                                            Duration(days: week * 7 + d),
                                          )] ??
                                          0,
                                      selected: isSameCalendarDay(
                                        gridStart.add(
                                          Duration(days: week * 7 + d),
                                        ),
                                        focused,
                                      ),
                                      onTap: () {
                                        ref
                                            .read(
                                              scheduleFocusedDayProvider
                                                  .notifier,
                                            )
                                            .state = gridStart.add(
                                          Duration(days: week * 7 + d),
                                        );
                                        ref
                                            .read(scheduleViewProvider.notifier)
                                            .state = ScheduleView
                                            .day;
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MonthCell extends StatelessWidget {
  const _MonthCell({
    required this.date,
    required this.inMonth,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final DateTime date;
  final bool inMonth;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isToday = isSameCalendarDay(date, DateTime.now());

    final Color numberColor;
    if (isToday) {
      numberColor = scheme.onPrimary;
    } else if (!inMonth) {
      numberColor = scheme.onSurfaceVariant.withValues(alpha: 0.45);
    } else {
      numberColor = scheme.onSurface;
    }

    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final label = [
      DateFormat('EEEE d MMMM').format(date),
      if (isToday) ar ? 'اليوم' : 'today',
      if (count > 0)
        ar
            ? '$count ${count == 1 ? 'زيارة' : 'زيارات'}'
            : '$count ${count == 1 ? 'visit' : 'visits'}',
    ].join(', ');
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.chip,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isToday
                      ? scheme.primary
                      : selected
                      ? scheme.secondaryContainer
                      : null,
                ),
                child: Text(
                  '${date.day}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: selected && !isToday
                        ? scheme.onSecondaryContainer
                        : numberColor,
                    fontWeight: isToday || selected ? FontWeight.w700 : null,
                    fontFeatures: kTabularFigures,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: 5,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < count.clamp(0, 3); i++)
                      Container(
                        width: 4,
                        height: 4,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: inMonth
                              ? scheme.primary
                              : scheme.primary.withValues(alpha: 0.4),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const double _timeGutter = 56;
const double _appointmentGap = 8;
const int _hoursInDay = 24;

class _DayView extends ConsumerStatefulWidget {
  const _DayView();

  @override
  ConsumerState<_DayView> createState() => _DayViewState();
}

class _DayViewState extends ConsumerState<_DayView> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey _timelineKey = GlobalKey();
  Timer? _tick;
  Timer? _highlightClear;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToNow());
  }

  _RenderDayTimeline? get _timeline =>
      _timelineKey.currentContext?.findRenderObject() as _RenderDayTimeline?;

  void _scrollToNow() {
    if (!_scroll.hasClients) return;
    final target = _timeline?.timelineY((_now.hour - 1).clamp(0, 22) * 60);
    if (target == null) return;
    _scroll.jumpTo(target.clamp(0, _scroll.position.maxScrollExtent));
  }

  void _focusAppointment(String appointmentId) {
    final target = _timeline?.appointmentTop(appointmentId);
    if (target != null && _scroll.hasClients) {
      final y = (target - 100).clamp(0.0, _scroll.position.maxScrollExtent);
      unawaited(
        _scroll.animateTo(y, duration: Motion.slow, curve: Motion.standard),
      );
    }
    ref.read(scheduleHighlightIdProvider.notifier).state = appointmentId;
    _highlightClear?.cancel();
    _highlightClear = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) {
        ref.read(scheduleHighlightIdProvider.notifier).state = null;
      }
    });
  }

  void _zoom(double factor) {
    final next = (ref.read(scheduleHourHeightProvider) * factor).clamp(
      scheduleHourHeightMin,
      scheduleHourHeightMax,
    );
    ref.read(scheduleHourHeightProvider.notifier).state = next;
  }

  @override
  void dispose() {
    _tick?.cancel();
    _highlightClear?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _shiftDay(int days) {
    final focused = ref.read(scheduleFocusedDayProvider);
    ref.read(scheduleFocusedDayProvider.notifier).state = focused.add(
      Duration(days: days),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final focused = ref.watch(scheduleFocusedDayProvider);
    final month = ref.watch(staffMonthProvider);
    final appts = ref.watch(staffFocusedDayProvider);
    final hourHeight = ref.watch(scheduleHourHeightProvider);
    final isToday = isSameCalendarDay(focused, _now);
    final compact = hourHeight < scheduleCompactBelow;
    final clusters = _clusterDay(appts);

    ref.listen(scheduleQueueCurrentIdProvider, (_, next) {
      if (next != null) _focusAppointment(next);
    });

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Space.maxContentWidth),
        child: ScrollableHeaderBody(
          header: Column(
            children: [
              _WeekStrip(
                focused: focused,
                onPrevious: () => _shiftDay(-1),
                onNext: () => _shiftDay(1),
              ),
              if (month.isLoading)
                const LinearProgressIndicator(minHeight: 2)
              else
                const SizedBox(height: 2),
              if (isToday) const ScheduleQueueStrip(),
              _ZoomBar(onOut: () => _zoom(1 / 1.25), onIn: () => _zoom(1.25)),
              if (appts.isEmpty && !month.isLoading)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.sm),
                  child: Text(
                    t.nothingBookedThisDay,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          body: SingleChildScrollView(
            controller: _scroll,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.md,
                Space.sm,
                Space.md,
                Space.xxl,
              ),
              child: _DayTimeline(
                key: _timelineKey,
                clusters: clusters,
                hourHeight: hourHeight,
                nowMinute: isToday ? _minuteOfDay(_now) : null,
                children: [
                  for (var h = 0; h < _hoursInDay; h++) _HourRule(hour: h),
                  for (final cluster in clusters)
                    for (final slot in cluster.slots)
                      ScheduleAppointmentCard(
                        key: ValueKey(slot.appointment.id),
                        appointment: slot.appointment,
                        compact: compact,
                      ),
                  if (isToday) _NowLine(now: _now),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

int _minuteOfDay(DateTime time) => time.hour * 60 + time.minute;

class _ZoomBar extends StatelessWidget {
  const _ZoomBar({required this.onOut, required this.onIn});

  final VoidCallback onOut;
  final VoidCallback onIn;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.md, Space.xs, Space.xs, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          IconButton(
            tooltip: t.compressTheDay,
            visualDensity: VisualDensity.compact,
            onPressed: onOut,
            icon: Icon(Icons.remove, color: scheme.onSurfaceVariant),
          ),
          IconButton(
            tooltip: t.expandTheDay,
            visualDensity: VisualDensity.compact,
            onPressed: onIn,
            icon: Icon(Icons.add, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _HourRule extends StatelessWidget {
  const _HourRule({required this.hour});

  final int hour;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: _timeGutter,
          child: Transform.translate(
            offset: const Offset(0, -6),
            child: Text(
              DateFormat('HH:mm').format(DateTime(2000, 1, 1, hour)),
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: kTabularFigures,
              ),
            ),
          ),
        ),
        Expanded(child: Container(height: 1, color: scheme.outlineVariant)),
      ],
    );
  }
}

class _NowLine extends StatelessWidget {
  const _NowLine({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colour = scheme.error;
    return Row(
      children: [
        SizedBox(
          width: _timeGutter,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: Space.xxs),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.xs,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: colour,
                  borderRadius: Radii.pill,
                ),
                child: Text(
                  DateFormat('HH:mm').format(now),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onError,
                    fontWeight: FontWeight.w700,
                    fontFeatures: kTabularFigures,
                  ),
                ),
              ),
            ),
          ),
        ),
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
        ),
        Expanded(child: Container(height: 2, color: colour)),
      ],
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.focused,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime focused;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final weekStart = focused.subtract(Duration(days: focused.weekday - 1));

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.xs,
        Space.xs,
        Space.xs,
        Space.xs,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: t.previousDayTooltip,
            icon: Icon(rtl ? Icons.chevron_right : Icons.chevron_left),
            onPressed: onPrevious,
          ),
          for (var i = 0; i < 7; i++)
            Expanded(
              child: _WeekStripDay(date: weekStart.add(Duration(days: i))),
            ),
          IconButton(
            tooltip: t.nextDayTooltip,
            icon: Icon(rtl ? Icons.chevron_left : Icons.chevron_right),
            onPressed: onNext,
          ),
        ],
      ),
    ).withDivider(scheme.outlineVariant);
  }
}

extension on Widget {
  Widget withDivider(Color colour) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      this,
      Container(height: 1, color: colour),
    ],
  );
}

class _WeekStripDay extends ConsumerWidget {
  const _WeekStripDay({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final focused = ref.watch(scheduleFocusedDayProvider);
    final selected = isSameCalendarDay(date, focused);
    final isToday = isSameCalendarDay(date, DateTime.now());

    return InkWell(
      onTap: () =>
          ref.read(scheduleFocusedDayProvider.notifier).state = dayOf(date),
      borderRadius: Radii.chip,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xxs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              DateFormat('E').format(date)[0],
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected
                    ? scheme.primary
                    : isToday
                    ? scheme.secondaryContainer
                    : null,
              ),
              child: Text(
                '${date.day}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: selected
                      ? scheme.onPrimary
                      : isToday
                      ? scheme.onSecondaryContainer
                      : scheme.onSurface,
                  fontWeight: selected || isToday ? FontWeight.w700 : null,
                  fontFeatures: kTabularFigures,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperBar extends StatelessWidget {
  const _StepperBar({
    required this.label,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
    required this.isToday,
  });

  final String label;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.xs, 0, Space.xs, Space.xs),
      child: Row(
        children: [
          IconButton(
            tooltip: t.previousTooltip,
            icon: Icon(rtl ? Icons.chevron_right : Icons.chevron_left),
            onPressed: onPrevious,
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall,
            ),
          ),
          IconButton(
            tooltip: t.nextLabel,
            icon: Icon(rtl ? Icons.chevron_left : Icons.chevron_right),
            onPressed: onNext,
          ),
          SizedBox(
            width: 64,
            child: isToday
                ? const SizedBox.shrink()
                : TextButton(onPressed: onToday, child: Text(t.todayLabel)),
          ),
        ],
      ),
    );
  }
}

void _jumpToToday(WidgetRef ref, ScheduleView keep) {
  ref.read(scheduleFocusedDayProvider.notifier).state = dayOf(DateTime.now());
  ref.read(scheduleViewProvider.notifier).state = keep;
}

typedef _DaySlot = ({Appointment appointment, int column});

typedef _DayCluster = ({
  DateTime start,
  DateTime end,
  int columns,
  List<_DaySlot> slots,
});

List<_DayCluster> _clusterDay(List<Appointment> appointments) {
  final clusters = <_DayCluster>[];
  var slots = <_DaySlot>[];
  var columnEnds = <DateTime>[];
  DateTime? end;

  for (final appointment in appointments) {
    if (end != null && !appointment.slotStart.isBefore(end)) {
      clusters.add((
        start: slots.first.appointment.slotStart,
        end: end,
        columns: columnEnds.length,
        slots: slots,
      ));
      slots = [];
      columnEnds = [];
      end = null;
    }
    var column = columnEnds.indexWhere(
      (columnEnd) => !columnEnd.isAfter(appointment.slotStart),
    );
    if (column == -1) {
      column = columnEnds.length;
      columnEnds.add(appointment.slotEnd);
    } else {
      columnEnds[column] = appointment.slotEnd;
    }
    slots.add((appointment: appointment, column: column));
    if (end == null || appointment.slotEnd.isAfter(end)) {
      end = appointment.slotEnd;
    }
  }
  if (end != null) {
    clusters.add((
      start: slots.first.appointment.slotStart,
      end: end,
      columns: columnEnds.length,
      slots: slots,
    ));
  }
  return clusters;
}

class _DayTimeline extends MultiChildRenderObjectWidget {
  const _DayTimeline({
    required this.clusters,
    required this.hourHeight,
    required this.nowMinute,
    required super.children,
    super.key,
  });

  final List<_DayCluster> clusters;
  final double hourHeight;
  final int? nowMinute;

  @override
  _RenderDayTimeline createRenderObject(BuildContext context) =>
      _RenderDayTimeline()..configure(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderDayTimeline renderObject,
  ) {
    renderObject.configure(this);
  }
}

class _DayTimelineParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderDayTimeline extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _DayTimelineParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _DayTimelineParentData> {
  late List<_DayCluster> _clusters;
  late double _hourHeight;
  int? _nowMinute;
  final _appointmentTops = <String, double>{};
  final _sections = <({int start, int end, double top, double bottom})>[];

  void configure(_DayTimeline widget) {
    _clusters = widget.clusters;
    _hourHeight = widget.hourHeight;
    _nowMinute = widget.nowMinute;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DayTimelineParentData) {
      child.parentData = _DayTimelineParentData();
    }
  }

  double? appointmentTop(String id) => _appointmentTops[id];

  double _pixels(int minutes) => minutes * _hourHeight / 60;

  double timelineY(int minute) {
    var extra = 0.0;
    for (final section in _sections) {
      if (minute < section.start) break;
      if (minute < section.end) {
        final fraction =
            (minute - section.start) / (section.end - section.start);
        return section.top + fraction * (section.bottom - section.top);
      }
      extra = section.bottom - _pixels(section.end);
    }
    return _pixels(minute) + extra;
  }

  @override
  void performLayout() {
    final children = getChildrenAsList();
    final width = constraints.maxWidth;
    final laneWidth = math.max(0.0, width - _timeGutter);
    _sections.clear();
    _appointmentTops.clear();
    var childIndex = _hoursInDay;
    var extra = 0.0;
    for (final cluster in _clusters) {
      final start = _minuteOfDay(cluster.start);
      final length = math.max(
        1,
        cluster.end.difference(cluster.start).inMinutes,
      );
      final end = start + length;
      final top = _pixels(start) + extra;
      final columnWidth = laneWidth / cluster.columns;
      final columnBottoms = List.filled(cluster.columns, top);
      for (final slot in cluster.slots) {
        final appointment = slot.appointment;
        final startOffset = _minuteOfDay(appointment.slotStart) - start;
        final cardTop = math.max(
          top + _pixels(startOffset),
          columnBottoms[slot.column],
        );
        final card = children[childIndex++];
        final cardWidth = math.max(0.0, columnWidth - 4);
        final minutes = appointment.slotEnd
            .difference(appointment.slotStart)
            .inMinutes;
        card.layout(
          BoxConstraints(
            minWidth: cardWidth,
            maxWidth: cardWidth,
            minHeight: math.max(26.0, _pixels(minutes)),
          ),
          parentUsesSize: true,
        );
        _position(card, _timeGutter + slot.column * columnWidth, cardTop);
        _appointmentTops[appointment.id] = cardTop;
        columnBottoms[slot.column] =
            cardTop + card.size.height + _appointmentGap;
      }
      final bottom = columnBottoms.fold(top + _pixels(length), math.max);
      _sections.add((start: start, end: end, top: top, bottom: bottom));
      extra = bottom - _pixels(end);
    }

    for (var hour = 0; hour < _hoursInDay; hour++) {
      final rule = children[hour];
      rule.layout(BoxConstraints.tightFor(width: width));
      _position(rule, 0, timelineY(hour * 60));
    }
    if (_nowMinute case final minute?) {
      final marker = children.last;
      marker.layout(BoxConstraints.tightFor(width: width));
      _position(marker, 0, timelineY(minute) - 9);
    }
    final height = math.max(
      timelineY(_hoursInDay * 60),
      _sections.lastOrNull?.bottom ?? 0.0,
    );
    size = constraints.constrain(Size(width, height));
  }

  void _position(RenderBox child, double x, double y) {
    (child.parentData! as _DayTimelineParentData).offset = Offset(x, y);
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
