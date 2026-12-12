library;

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/di.dart';
import '../../domain/enums.dart';
import '../../features/auth/application/session.dart';

const supportedLocales = <Locale>[Locale('en'), Locale('ar')];

final settingsSaveFailureProvider = StateProvider<int>((ref) => 0);

Future<bool> _saveOrRollback<T>(
  Ref ref, {
  required T previous,
  required void Function(T value) apply,
  required Future<Object?> Function() write,
}) async {
  var ok = true;
  try {
    if (await write() == false) ok = false;
  } on Object {
    ok = false;
  }
  if (!ok) {
    apply(previous);
    ref.read(settingsSaveFailureProvider.notifier).state++;
  }
  return ok;
}

const _motionPrefKey = 'ui.motionPreference';

enum MotionPreference { system, reduced, full }

class MotionPreferenceController extends Notifier<MotionPreference> {
  @override
  MotionPreference build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_motionPrefKey);
    return switch (raw) {
      'reduced' => MotionPreference.reduced,
      'full' => MotionPreference.full,
      _ => MotionPreference.system,
    };
  }

  Future<void> set(MotionPreference pref) async {
    final previous = state;
    state = pref;
    await _saveOrRollback(
      ref,
      previous: previous,
      apply: (v) => state = v,
      write: () => ref
          .read(sharedPreferencesProvider)
          .setString(_motionPrefKey, pref.name),
    );
  }

  Future<void> reset() => set(MotionPreference.system);
}

final motionPreferenceProvider =
    NotifierProvider<MotionPreferenceController, MotionPreference>(
      MotionPreferenceController.new,
    );

const _themeModeKey = 'ui.themeMode';

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_themeModeKey);
    return switch (raw) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
  }

  Future<void> set(ThemeMode mode) async {
    final previous = state;
    state = mode;
    await _saveOrRollback(
      ref,
      previous: previous,
      apply: (v) => state = v,
      write: () => ref
          .read(sharedPreferencesProvider)
          .setString(_themeModeKey, mode.name),
    );
  }

  Future<void> reset() => set(ThemeMode.light);
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

const _localeKey = 'ui.locale';

class LocaleController extends Notifier<Locale?> {
  @override
  Locale? build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_localeKey);
    final locale = (raw == null || raw.isEmpty) ? null : Locale(raw);
    _syncIntlDefaultLocale(locale);
    return locale;
  }

  Future<void> set(Locale? locale) async {
    final previous = state;
    state = locale;
    _syncIntlDefaultLocale(locale);
    final prefs = ref.read(sharedPreferencesProvider);
    await _saveOrRollback(
      ref,
      previous: previous,
      apply: (v) {
        state = v;
        _syncIntlDefaultLocale(v);
      },
      write: () => locale == null
          ? prefs.remove(_localeKey)
          : prefs.setString(_localeKey, locale.languageCode),
    );
  }

  void _syncIntlDefaultLocale(Locale? locale) {
    final languageCode =
        locale?.languageCode ??
        (PlatformDispatcher.instance.locale.languageCode == 'ar' ? 'ar' : 'en');
    intl.Intl.defaultLocale = languageCode;
  }
}

final localeProvider = NotifierProvider<LocaleController, Locale?>(
  LocaleController.new,
);

const _textScaleKey = 'ui.textScale';

enum TextScaleLevel {
  xSmall(0.85, 'Small'),
  small(0.92, 'Default'),
  medium(1, 'Large'),
  large(1.15, 'Large'),
  xLarge(1.3, 'Large');

  const TextScaleLevel(this.factor, this.label);

  static const options = [xSmall, small, medium];

  final double factor;

  final String label;
}

class TextScaleController extends Notifier<TextScaleLevel> {
  @override
  TextScaleLevel build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_textScaleKey);
    return TextScaleLevel.values.firstWhere(
      (l) => l.name == raw,
      orElse: () => TextScaleLevel.small,
    );
  }

  Future<void> set(TextScaleLevel level) async {
    final previous = state;
    state = level;
    await _saveOrRollback(
      ref,
      previous: previous,
      apply: (v) => state = v,
      write: () => ref
          .read(sharedPreferencesProvider)
          .setString(_textScaleKey, level.name),
    );
  }

  Future<void> reset() => set(TextScaleLevel.small);
}

final textScaleProvider = NotifierProvider<TextScaleController, TextScaleLevel>(
  TextScaleController.new,
);

const _soundsKey = 'ui.sounds';

class SoundsEnabledController extends Notifier<bool> {
  @override
  bool build() =>
      ref.read(sharedPreferencesProvider).getBool(_soundsKey) ?? true;

  Future<void> set({required bool enabled}) async {
    final previous = state;
    state = enabled;
    await _saveOrRollback(
      ref,
      previous: previous,
      apply: (v) => state = v,
      write: () =>
          ref.read(sharedPreferencesProvider).setBool(_soundsKey, enabled),
    );
  }

  Future<void> reset() => set(enabled: true);
}

final soundsEnabledProvider = NotifierProvider<SoundsEnabledController, bool>(
  SoundsEnabledController.new,
);

const _highContrastKey = 'ui.highContrast';

class HighContrastController extends Notifier<bool> {
  @override
  bool build() =>
      ref.read(sharedPreferencesProvider).getBool(_highContrastKey) ?? false;

  Future<void> set({required bool enabled}) async {
    final previous = state;
    state = enabled;
    await _saveOrRollback(
      ref,
      previous: previous,
      apply: (v) => state = v,
      write: () => ref
          .read(sharedPreferencesProvider)
          .setBool(_highContrastKey, enabled),
    );
  }

  Future<void> reset() => set(enabled: false);
}

final highContrastProvider = NotifierProvider<HighContrastController, bool>(
  HighContrastController.new,
);

const _adminStatusKey = 'ui.adminStatus';

enum AdminStatus {
  available('Available'),
  meeting('In a meeting'),
  away('Away'),
  off('Off');

  const AdminStatus(this.label);

  final String label;
}

class AdminStatusController extends Notifier<AdminStatus> {
  @override
  AdminStatus build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_adminStatusKey);
    return AdminStatus.values.firstWhere(
      (s) => s.name == raw,
      orElse: () => AdminStatus.available,
    );
  }

  Future<void> set(AdminStatus status) async {
    final previous = state;
    state = status;
    await _saveOrRollback(
      ref,
      previous: previous,
      apply: (v) => state = v,
      write: () => ref
          .read(sharedPreferencesProvider)
          .setString(_adminStatusKey, status.name),
    );
  }
}

final adminStatusProvider =
    NotifierProvider<AdminStatusController, AdminStatus>(
      AdminStatusController.new,
    );

const _notifySmsKey = 'ui.notify.sms';
const _notifyEmailKey = 'ui.notify.email';
const _notifyPushKey = 'ui.notify.push';

class NotificationPrefs {
  const NotificationPrefs({
    this.sms = false,
    this.email = true,
    this.push = true,
  });

  final bool sms;
  final bool email;
  final bool push;

  NotificationPrefs copyWith({bool? sms, bool? email, bool? push}) =>
      NotificationPrefs(
        sms: sms ?? this.sms,
        email: email ?? this.email,
        push: push ?? this.push,
      );

  Set<ReminderChannel> get enabledChannels => {
    ReminderChannel.inApp,
    if (push) ReminderChannel.push,
    if (sms) ReminderChannel.sms,
    if (email) ReminderChannel.email,
  };
}

class NotificationPrefsController extends Notifier<NotificationPrefs> {
  String _key(String base) {
    final uid = _userId;
    return uid == null ? base : '$base.$uid';
  }

  String? _userId;

  @override
  NotificationPrefs build() {
    _userId = ref.watch(currentUserProvider)?.id;
    final prefs = ref.read(sharedPreferencesProvider);
    bool read(String base, bool fallback) =>
        prefs.getBool(_key(base)) ?? prefs.getBool(base) ?? fallback;
    return NotificationPrefs(
      sms: read(_notifySmsKey, false),
      email: read(_notifyEmailKey, true),
      push: read(_notifyPushKey, true),
    );
  }

  Future<void> setSms(bool value) => _set(sms: value);
  Future<void> setEmail(bool value) => _set(email: value);
  Future<void> setPush(bool value) => _set(push: value);

  Future<void> _set({bool? sms, bool? email, bool? push}) async {
    final previous = state;
    final next = state.copyWith(sms: sms, email: email, push: push);
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    await _saveOrRollback(
      ref,
      previous: previous,
      apply: (v) => state = v,
      write: () async =>
          await prefs.setBool(_key(_notifySmsKey), next.sms) &&
          await prefs.setBool(_key(_notifyEmailKey), next.email) &&
          await prefs.setBool(_key(_notifyPushKey), next.push),
    );
  }

  Future<void> reset() {
    const d = NotificationPrefs();
    return _set(sms: d.sms, email: d.email, push: d.push);
  }
}

final notificationPrefsProvider =
    NotifierProvider<NotificationPrefsController, NotificationPrefs>(
      NotificationPrefsController.new,
    );

const _hasSeenOnboardingKey = 'ui.hasSeenOnboarding';

/// Forgets an earlier launch's "seen" flag, so the intro shows on every start.
Future<void> showOnboardingAgain(SharedPreferences prefs) =>
    prefs.remove(_hasSeenOnboardingKey);

class HasSeenOnboardingController extends Notifier<bool> {
  @override
  bool build() =>
      ref.read(sharedPreferencesProvider).getBool(_hasSeenOnboardingKey) ??
      false;

  Future<void> markSeen() async {
    state = true;
    await ref
        .read(sharedPreferencesProvider)
        .setBool(_hasSeenOnboardingKey, true);
  }
}

final hasSeenOnboardingProvider =
    NotifierProvider<HasSeenOnboardingController, bool>(
      HasSeenOnboardingController.new,
    );

const _clinicOpenDaysKey = 'clinic.openDays';
const _clinicOpenHourKey = 'clinic.openHour';
const _clinicCloseHourKey = 'clinic.closeHour';

class ClinicSchedule {
  const ClinicSchedule({
    this.openDays = const {1, 2, 3, 4, 5, 6, 7},
    this.openHour = 8,
    this.closeHour = 20,
  });

  final Set<int> openDays;
  final int openHour;
  final int closeHour;

  ClinicSchedule copyWith({
    Set<int>? openDays,
    int? openHour,
    int? closeHour,
  }) => ClinicSchedule(
    openDays: openDays ?? this.openDays,
    openHour: openHour ?? this.openHour,
    closeHour: closeHour ?? this.closeHour,
  );
}

class ClinicScheduleController extends Notifier<ClinicSchedule> {
  @override
  ClinicSchedule build() {
    final prefs = ref.read(sharedPreferencesProvider);
    final days = prefs.getStringList(_clinicOpenDaysKey);
    return ClinicSchedule(
      openDays: days == null
          ? const {1, 2, 3, 4, 5, 6, 7}
          : days.map(int.parse).toSet(),
      openHour: prefs.getInt(_clinicOpenHourKey) ?? 8,
      closeHour: prefs.getInt(_clinicCloseHourKey) ?? 20,
    );
  }

  Future<bool> set(ClinicSchedule schedule) async {
    final previous = state;
    state = schedule;
    final saved = await _saveOrRollback(
      ref,
      previous: previous,
      apply: (v) => state = v,
      write: () async =>
          (await ref
                  .read(settingsRepositoryProvider)
                  .setClinicSchedule(
                    openDays: schedule.openDays,
                    openHour: schedule.openHour,
                    closeHour: schedule.closeHour,
                  ))
              .isOk,
    );
    if (saved) await _cache(schedule);
    return saved;
  }

  Future<void> hydrateFromDatabase() async {
    final repo = ref.read(settingsRepositoryProvider);
    final stored = (await repo.clinicSchedule()).valueOrNull;
    if (stored == null) {
      await repo.setClinicSchedule(
        openDays: state.openDays,
        openHour: state.openHour,
        closeHour: state.closeHour,
      );
      return;
    }
    final schedule = ClinicSchedule(
      openDays: stored.openDays,
      openHour: stored.openHour,
      closeHour: stored.closeHour,
    );
    state = schedule;
    await _cache(schedule);
  }

  Future<void> _cache(ClinicSchedule schedule) async {
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setStringList(
        _clinicOpenDaysKey,
        schedule.openDays.map((d) => d.toString()).toList(),
      );
      await prefs.setInt(_clinicOpenHourKey, schedule.openHour);
      await prefs.setInt(_clinicCloseHourKey, schedule.closeHour);
    } on Object {}
  }
}

final clinicScheduleProvider =
    NotifierProvider<ClinicScheduleController, ClinicSchedule>(
      ClinicScheduleController.new,
    );
