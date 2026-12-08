library;

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/settings/ui_prefs.dart';
import '../../domain/enums.dart';

enum AppSound {
  notification('sounds/notification.wav'),

  presenceOnDuty('sounds/presence_on_duty.wav'),
  presenceInConsultation('sounds/presence_in_consultation.wav'),
  presenceOnBreak('sounds/presence_on_break.wav'),
  presenceOffShift('sounds/presence_off_shift.wav');

  const AppSound(this.asset);

  final String asset;

  static AppSound forPresence(PresenceStatus status) => switch (status) {
    PresenceStatus.onDuty => presenceOnDuty,
    PresenceStatus.inConsultation => presenceInConsultation,
    PresenceStatus.onBreak => presenceOnBreak,
    PresenceStatus.offShift => presenceOffShift,
  };

  static AppSound forAdminStatus(AdminStatus status) => switch (status) {
    AdminStatus.available => presenceOnDuty,
    AdminStatus.meeting => presenceInConsultation,
    AdminStatus.away => presenceOnBreak,
    AdminStatus.off => presenceOffShift,
  };
}

class SoundPlayer {
  SoundPlayer(this._ref);

  final Ref _ref;
  AudioPlayer? _player;

  Future<void> play(AppSound sound) async {
    if (!_ref.read(soundsEnabledProvider)) return;
    try {
      final player = _player ??= AudioPlayer(playerId: 'myhealth-cues');
      await player.setReleaseMode(ReleaseMode.stop);
      await player.stop();
      await player.play(AssetSource(sound.asset));
    } catch (_) {}
  }

  Future<void> dispose() async {
    try {
      await _player?.dispose();
    } catch (_) {}
    _player = null;
  }
}

final soundPlayerProvider = Provider<SoundPlayer>((ref) {
  final player = SoundPlayer(ref);
  ref.onDispose(() => unawaited(player.dispose()));
  return player;
});
