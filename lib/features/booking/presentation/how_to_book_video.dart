/// The "How to book an appointment" walkthrough video, shown at the top of
/// the Specialty guide (where "Need help choosing a clinic?" → "Yes, Please"
/// leads). The video is bundled with the app and only loaded when the patient
/// taps play; they can pause, stop, scrub and open it full screen.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../app/theme/theme.dart';
import '../../../core/presentation/readable_label.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../l10n/app_localizations.dart';

const howToBookVideoAsset = 'assets/videos/how-to-book.mp4';

class HowToBookVideoCard extends StatefulWidget {
  const HowToBookVideoCard({super.key});

  @override
  State<HowToBookVideoCard> createState() => _HowToBookVideoCardState();
}

class _HowToBookVideoCardState extends State<HowToBookVideoCard> {
  VideoPlayerController? _controller;
  bool _loading = false;
  bool _failed = false;

  @override
  void dispose() {
    final controller = _controller;
    if (controller != null) unawaited(controller.dispose());
    super.dispose();
  }

  Future<void> _start() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final controller = VideoPlayerController.asset(howToBookVideoAsset);
    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      await controller.play();
      setState(() {
        _controller = controller;
        _loading = false;
      });
    } on Object {
      await controller.dispose();
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _openFullScreen() async {
    final controller = _controller;
    if (controller == null) return;
    await showDialog<void>(
      context: context,
      builder: (dialog) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: controller.value.aspectRatio,
                    child: _TapToToggle(controller: controller),
                  ),
                ),
              ),
              _VideoControls(
                controller: controller,
                onDark: true,
                fullScreenIcon: Icons.fullscreen_exit,
                fullScreenTooltip: AppLocalizations.of(
                  dialog,
                )!.paVideoExitFullScreen,
                onFullScreen: () => Navigator.of(dialog).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final palette = PatientPalette.of(context);
    final controller = _controller;
    return SurfaceCard(
      key: const ValueKey('how-to-book-video'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconTile(icon: Icons.play_circle_outline),
              const SizedBox(width: Space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ReadableLabel(
                      t.paHowToBookVideoTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    ReadableLabel(
                      t.paHowToBookVideoBody,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: ColoredBox(
              color: Colors.black,
              child: controller == null
                  ? AspectRatio(
                      aspectRatio: 16 / 9,
                      child: _Poster(loading: _loading, onPlay: _start),
                    )
                  : AspectRatio(
                      aspectRatio: controller.value.aspectRatio,
                      child: _TapToToggle(controller: controller),
                    ),
            ),
          ),
          if (_failed) ...[
            const SizedBox(height: Space.sm),
            Text(
              t.paVideoUnavailable,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: palette.danger,
              ),
            ),
          ],
          if (controller != null)
            _VideoControls(
              controller: controller,
              fullScreenIcon: Icons.fullscreen,
              fullScreenTooltip: t.paVideoFullScreen,
              onFullScreen: _openFullScreen,
            ),
        ],
      ),
    );
  }
}

/// Before the video is loaded: a large play button.
class _Poster extends StatelessWidget {
  const _Poster({required this.loading, required this.onPlay});

  final bool loading;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final palette = PatientPalette.of(context);
    return Center(
      child: loading
          ? const CircularProgressIndicator(color: Colors.white)
          : IconButton.filled(
              key: const ValueKey('how-to-book-video-play'),
              tooltip: t.paVideoPlay,
              iconSize: 40,
              style: IconButton.styleFrom(
                backgroundColor: palette.action,
                foregroundColor: palette.onAction,
                padding: const EdgeInsets.all(Space.md),
              ),
              onPressed: onPlay,
              icon: const Icon(Icons.play_arrow_rounded),
            ),
    );
  }
}

/// The video itself; tapping it plays or pauses.
class _TapToToggle extends StatelessWidget {
  const _TapToToggle({required this.controller});

  final VideoPlayerController controller;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () =>
          controller.value.isPlaying ? controller.pause() : controller.play(),
      child: VideoPlayer(controller),
    );
  }
}

/// Play/pause, stop, the scrubbable progress bar, the time and full screen.
class _VideoControls extends StatelessWidget {
  const _VideoControls({
    required this.controller,
    required this.fullScreenIcon,
    required this.fullScreenTooltip,
    required this.onFullScreen,
    this.onDark = false,
  });

  final VideoPlayerController controller;
  final IconData fullScreenIcon;
  final String fullScreenTooltip;
  final VoidCallback onFullScreen;
  final bool onDark;

  static String _time(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final palette = PatientPalette.of(context);
    final foreground = onDark ? Colors.white : palette.text;
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final playing = value.isPlaying;
        return Padding(
          padding: const EdgeInsets.only(top: Space.xs),
          child: Column(
            children: [
              VideoProgressIndicator(
                controller,
                allowScrubbing: true,
                padding: const EdgeInsets.symmetric(vertical: Space.xs),
                colors: VideoProgressColors(
                  playedColor: palette.action,
                  bufferedColor: palette.action.withValues(alpha: .3),
                  backgroundColor: foreground.withValues(alpha: .15),
                ),
              ),
              Row(
                children: [
                  IconButton(
                    key: const ValueKey('how-to-book-video-toggle'),
                    tooltip: playing ? t.paVideoPause : t.paVideoPlay,
                    color: foreground,
                    onPressed: () =>
                        playing ? controller.pause() : controller.play(),
                    icon: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('how-to-book-video-stop'),
                    tooltip: t.paVideoStop,
                    color: foreground,
                    onPressed: () async {
                      await controller.pause();
                      await controller.seekTo(Duration.zero);
                    },
                    icon: const Icon(Icons.stop_rounded),
                  ),
                  Expanded(
                    child: Text(
                      '${_time(value.position)} / ${_time(value.duration)}',
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: foreground),
                    ),
                  ),
                  IconButton(
                    tooltip: fullScreenTooltip,
                    color: foreground,
                    onPressed: onFullScreen,
                    icon: Icon(fullScreenIcon),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
