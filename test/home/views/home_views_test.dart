import 'package:alchronos/app_database.dart';
import 'package:alchronos/home/views/home_running_view.dart';
import 'package:alchronos/home/views/home_start_view.dart';
import 'package:alchronos/l10n/app_localizations.dart';
import 'package:alchronos/main.dart';
import 'package:alchronos/presentation/home/home_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _StubDurationNotifier extends CurrentTimerDurationNotifier {
  @override
  Future<int> build() async => 60;
}

Widget _wrapWithApp(Widget child) {
  return ProviderScope(
    overrides: [
      currentTimerDurationProvider.overrideWith(_StubDurationNotifier.new),
    ],
    child: MaterialApp(
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.pink.shade100),
        extensions: [
          CustomColors(
            brand: Colors.pink.shade100,
            drinkStartColor: Colors.amber.shade300,
            drinkEndColor: Colors.amberAccent.shade700,
          ),
        ],
        useMaterial3: true,
      ),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  testWidgets('HomeStartView renders quick presets and Drink button', (
    tester,
  ) async {
    await tester.pumpWidget(_wrapWithApp(const HomeStartView()));
    await tester.pump();

    expect(find.text('15 min'), findsOneWidget);
    expect(find.text('30 min'), findsOneWidget);
    expect(find.text('45 min'), findsOneWidget);
    expect(find.byKey(const Key('drinkButton')), findsOneWidget);
  });

  testWidgets('HomeBottomSheet validates invalid custom duration inline', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrapWithApp(
        Builder(
          builder: (context) {
            final l10n = AppLocalizations.of(context)!;
            return Scaffold(
              body: HomeBottomSheet(
                l10n: l10n,
                initialDuration: TimerDuration.custom,
                currentMinutes: 60,
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byType(TextField), '0');
    await tester.tap(find.text('Done'));
    await tester.pump();

    expect(find.text('Enter a value between 1 and 1440'), findsOneWidget);
  });

  testWidgets('HomeRunningView shows Paused badge and Stop confirmation', (
    tester,
  ) async {
    final run = PartialRunData(
      id: 1,
      secondsRemaining: 3600,
      endTime: DateTime.now().add(const Duration(minutes: 30)),
      isPaused: true,
      remainingSecondsWhenPaused: 1800,
      pauseCount: 1,
    );

    await tester.pumpWidget(
      _wrapWithApp(
        HomeRunningView(
          partialRunData: run,
          totalDurationInSeconds: 3600,
          isPaused: true,
          remainingSecondsWhenPaused: 1800,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('30:00'), findsOneWidget);
    expect(find.text('Paused'), findsOneWidget);

    await tester.tap(find.byKey(const Key('stopButton')));
    await tester.pumpAndSettle();

    expect(find.text('Stop Timer?'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });
}
