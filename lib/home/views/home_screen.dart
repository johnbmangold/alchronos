import 'dart:async';

import 'package:alchronos/home/views/home_running_view.dart';
import 'package:alchronos/home/views/home_start_view.dart';
import 'package:alchronos/home/views/loading_view.dart';
import 'package:alchronos/l10n/app_localizations.dart';
import 'package:alchronos/presentation/home/home_notifier.dart';
import 'package:alchronos/presentation/home/home_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The main screen of the application that displays the timer states.
class HomeScreen extends ConsumerStatefulWidget {
  /// Creates a [HomeScreen].
  const new({super.key});

  /// The default [MaterialPageRoute] for navigating to this screen.
  static MaterialPageRoute<HomeScreen> get route =>
      MaterialPageRoute(builder: (context) => const HomeScreen());

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // Initialize the home notifier
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref.read(homeNotifierProvider.notifier).init());
    });
  }

  @override
  Widget build(BuildContext context) {
    return const HomeBody();
  }
}

/// The body of the [HomeScreen] that transitions between different home states.
class HomeBody extends ConsumerWidget {
  /// Creates a [HomeBody].
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(homeNotifierProvider);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return AnimatedSwitcher(
      duration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 300),
      child: switch (state) {
        (HomeStart _) => const HomeStartView(),
        (final HomeRunning runningState) => HomeRunningView(
          partialRunData: runningState.partialRunData,
          totalDurationInSeconds: runningState.totalDurationInSeconds,
          isPaused: runningState.isPaused,
          remainingSecondsWhenPaused: runningState.remainingSecondsWhenPaused,
        ),
        (final HomeError errorState) => _ErrorView(
          message: errorState.message,
          onRetry: () => ref.read(homeNotifierProvider.notifier).init(),
        ),
        (_) => const LoadingView(),
      },
    );
  }
}

class _ErrorView extends StatelessWidget {
  const new({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 64,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.errorTitle,
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: Text(l10n.tryAgain),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
