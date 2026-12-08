library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/app_sounds.dart';
import '../../../domain/entities/entities.dart';
import '../../auth/application/session.dart';
import '../application/notification_providers.dart';

class NotificationSoundCue extends ConsumerStatefulWidget {
  const NotificationSoundCue({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<NotificationSoundCue> createState() =>
      _NotificationSoundCueState();
}

class _NotificationSoundCueState extends ConsumerState<NotificationSoundCue> {
  String? _newestSeenId;
  String? _forUserId;

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(currentUserProvider)?.id;

    ref.listen<AsyncValue<List<AppNotification>>>(myNotificationsProvider, (
      _,
      next,
    ) {
      final feed = next.valueOrNull;
      if (feed == null) return;
      final newest = feed.isEmpty ? null : feed.first;

      if (_forUserId != userId) {
        _forUserId = userId;
        _newestSeenId = newest?.id;
        return;
      }

      if (newest == null || newest.id == _newestSeenId) return;
      _newestSeenId = newest.id;
      if (!newest.isRead) {
        unawaited(ref.read(soundPlayerProvider).play(AppSound.notification));
      }
    });

    return widget.child;
  }
}
