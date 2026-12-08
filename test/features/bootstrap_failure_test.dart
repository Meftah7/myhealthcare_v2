import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'a bootstrap failure shows a retry screen instead of the login screen',
    (tester) async {
      SharedPreferences.setMockInitialValues({'ui.hasSeenOnboarding': true});
      final prefs = await SharedPreferences.getInstance();
      var attempts = 0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appBootstrapProvider.overrideWith((ref) async {
              attempts++;
              if (attempts == 1) throw Exception('storage unavailable');
            }),
          ],
          child: const MyHealthCareApp(),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Sign in'), findsNothing);
      expect(find.text("Couldn't load your data"), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't load your data"), findsNothing);
      expect(find.text('Sign in'), findsWidgets);
      expect(attempts, 2);
    },
  );
}
