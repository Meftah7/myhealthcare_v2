// "Need help choosing a clinic?" → "Yes, Please" opens the Specialty guide,
// whose "How to book an appointment" video can be played, paused, stopped
// and opened full screen. A fake player stands in for the platform's.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:myhealthcare/app/router.dart';
import 'package:myhealthcare/domain/entities/entities.dart';
import 'package:myhealthcare/features/booking/application/booking_providers.dart';
import 'package:myhealthcare/features/booking/presentation/book_appointment_landing.dart';
import 'package:myhealthcare/features/booking/presentation/how_to_book_video.dart';
import 'package:myhealthcare/l10n/app_localizations.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

class _FakeVideoPlayer extends VideoPlayerPlatform {
  final calls = <String>[];
  final assets = <String?>[];
  final _events = StreamController<VideoEvent>.broadcast();
  final disposed = Completer<void>();

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    assets.add(options.dataSource.asset);
    return 1;
  }

  @override
  Future<int?> create(DataSource dataSource) async {
    assets.add(dataSource.asset);
    return 1;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) {
    scheduleMicrotask(
      () => _events.add(
        VideoEvent(
          eventType: VideoEventType.initialized,
          duration: const Duration(minutes: 1, seconds: 5),
          size: const Size(1280, 720),
        ),
      ),
    );
    return _events.stream;
  }

  @override
  Future<void> play(int playerId) async => calls.add('play');

  @override
  Future<void> pause(int playerId) async => calls.add('pause');

  @override
  Future<void> seekTo(int playerId, Duration position) async =>
      calls.add('seek ${position.inSeconds}');

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Future<void> dispose(int playerId) async {
    calls.add('dispose');
    disposed.complete();
  }

  @override
  Widget buildView(int playerId) => const ColoredBox(color: Colors.black);

  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      const ColoredBox(color: Colors.black);
}

void main() {
  late _FakeVideoPlayer player;

  setUp(() => VideoPlayerPlatform.instance = player = _FakeVideoPlayer());

  for (final locale in ['en', 'ar']) {
    testWidgets('Yes, Please shows the How to book video ($locale)', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      // Tall enough for the "Need help?" sheet in the test font.
      tester.view.physicalSize = const Size(390, 1000);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => Scaffold(
              body: HelpChoosingCard(onTap: () => showAssistanceSheet(context)),
            ),
          ),
          GoRoute(
            path: AppRoutes.patientSpecialtyGuide,
            builder: (_, _) => const SpecialtyGuideScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            departmentsProvider.overrideWith(
              (ref) async => [const Department(id: 'dept_gp', name: 'GP')],
            ),
          ],
          child: MaterialApp.router(
            locale: Locale(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final t = AppLocalizations.of(
        tester.element(find.byType(HelpChoosingCard)),
      )!;

      await tester.tap(find.byType(HelpChoosingCard));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.paYesPlease));
      await tester.pumpAndSettle();

      expect(find.byType(SpecialtyGuideScreen), findsOneWidget);
      expect(find.byType(HowToBookVideoCard), findsOneWidget);
      expect(find.text(t.paHowToBookVideoTitle), findsOneWidget);
      // Nothing is loaded until the patient asks for it.
      expect(player.assets, isEmpty);

      await tester.tap(find.byKey(const ValueKey('how-to-book-video-play')));
      await tester.pumpAndSettle();
      expect(player.assets, [howToBookVideoAsset]);
      expect(player.calls, contains('play'));
      expect(find.text('00:00 / 01:05'), findsOneWidget);
      expect(find.byTooltip(t.paVideoPause), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('how-to-book-video-toggle')));
      await tester.pumpAndSettle();
      expect(player.calls.last, 'pause');
      expect(find.byTooltip(t.paVideoPlay), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('how-to-book-video-stop')));
      await tester.pumpAndSettle();
      expect(player.calls.sublist(player.calls.length - 2), [
        'pause',
        'seek 0',
      ]);

      await tester.tap(find.byTooltip(t.paVideoFullScreen));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      await tester.tap(find.byTooltip(t.paVideoExitFullScreen));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      // Leaving the page releases the player.
      await tester.runAsync(
        () => player.disposed.future.timeout(const Duration(seconds: 5)),
      );
      expect(player.calls.last, 'dispose');
    });
  }
}
