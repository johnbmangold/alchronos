import 'dart:async';
import 'dart:math' as math;

import 'package:alchronos/app_database.dart';
import 'package:alchronos/l10n/app_localizations.dart';
import 'package:alchronos/main.dart';
import 'package:alchronos/presentation/home/home_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

/// The view displayed when a timer is currently running.
class HomeRunningView extends ConsumerStatefulWidget {
  /// Creates a [HomeRunningView] displaying the given [partialRunData].
  const new({
    required this.partialRunData,
    required this.totalDurationInSeconds,
    this.isPaused = false,
    this.remainingSecondsWhenPaused,
    super.key,
  });

  /// The data for the current partial run.
  final PartialRunData partialRunData;

  /// The total duration of the timer in seconds.
  final int totalDurationInSeconds;

  /// Whether the timer is currently paused.
  final bool isPaused;

  /// The remaining seconds captured when the timer was paused.
  final int? remainingSecondsWhenPaused;

  @override
  ConsumerState<HomeRunningView> createState() => _HomeRunningViewState();
}

class _HomeRunningViewState extends ConsumerState<HomeRunningView>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  static const _timerTextStyle = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.bold,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  Timer? _timer;
  final _oneSecond = const Duration(seconds: 1);
  final ValueNotifier<int> _remainingSecondsNotifier = ValueNotifier<int>(0);

  /// The width and height of the lottie animation.
  final double lottieWidthHeight = 100;

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(vsync: this);
    WidgetsBinding.instance.addObserver(this);
    _syncRemainingTime(fromInitState: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.isPaused || MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (_controller.duration != null && !_controller.isAnimating) {
      unawaited(_startAnimationController());
    }
  }

  @override
  void didUpdateWidget(covariant HomeRunningView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isPaused != oldWidget.isPaused ||
        widget.partialRunData.endTime != oldWidget.partialRunData.endTime) {
      _syncRemainingTime(fromInitState: false);
    }

    if (widget.isPaused != oldWidget.isPaused) {
      if (widget.isPaused) {
        _controller.stop();
      } else if (_controller.duration != null) {
        unawaited(_startAnimationController());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _remainingSecondsNotifier.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.resumed && !widget.isPaused) {
      _syncRemainingTime(fromInitState: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final customColors = theme.extension<CustomColors>()!;
    final maxBgAlpha = isDark ? 0.25 : 0.35;

    return Scaffold(
      body: Stack(
        alignment: Alignment.center,
        children: [
          IgnorePointer(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: ValueListenableBuilder<int>(
                  valueListenable: _remainingSecondsNotifier,
                  builder: (context, remainingSeconds, _) {
                    final progress = _calculateProgress(remainingSeconds);
                    final bgAlpha = progress * maxBgAlpha;
                    final startColor = customColors.drinkStartColor!.withValues(
                      alpha: bgAlpha,
                    );
                    final endColor = customColors.drinkEndColor!.withValues(
                      alpha: bgAlpha,
                    );

                    return Column(
                      children: [
                        _buildWaveWidget(double.infinity, 50, startColor),
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [startColor, endColor],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: math.max(0, constraints.maxHeight - 32),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ExcludeSemantics(
                            child: RepaintBoundary(
                              child: Lottie.asset(
                                isDark
                                    ? 'assets/lottie/activeDrinkDark.json'
                                    : 'assets/lottie/activeDrinkLight.json',
                                key: const Key('activeDrinkAnimation'),
                                width: lottieWidthHeight,
                                height: lottieWidthHeight,
                                controller: _controller,
                                onLoaded: (composition) async {
                                  _controller.duration = composition.duration;
                                  await _startAnimationController();
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          ValueListenableBuilder<int>(
                            valueListenable: _remainingSecondsNotifier,
                            builder: (context, remainingSeconds, _) {
                              final progress = _calculateProgress(
                                remainingSeconds,
                              );
                              final formattedDuration = _format(
                                Duration(seconds: remainingSeconds),
                              );

                              return Semantics(
                                label: l10n.timerProgressSemanticsLabel(
                                  (progress * 100).round(),
                                  formattedDuration,
                                ),
                                excludeSemantics: true,
                                child: SizedBox(
                                  width: 200,
                                  height: 200,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Container(
                                        width: 200,
                                        height: 200,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: theme
                                              .colorScheme
                                              .surfaceContainerHighest
                                              .withValues(
                                                alpha: isDark ? 0.5 : 0.3,
                                              ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 200,
                                        height: 200,
                                        child: CircularProgressIndicator(
                                          value: progress,
                                          strokeWidth: 8,
                                          backgroundColor: Colors.transparent,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                theme.colorScheme.primary,
                                              ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(24),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                formattedDuration,
                                                key: const Key('runningTimer'),
                                                style: _timerTextStyle,
                                              ),
                                              if (widget.isPaused)
                                                Text(
                                                  l10n.paused,
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    color: theme
                                                        .colorScheme
                                                        .onSurfaceVariant,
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
                          ),
                          const SizedBox(height: 24),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 16,
                            runSpacing: 12,
                            children: [
                              if (widget.isPaused)
                                ElevatedButton.icon(
                                  onPressed: _resumeTimer,
                                  icon: const Icon(Icons.play_arrow),
                                  label: Text(l10n.resumeTimer),
                                  key: const Key('resumeButton'),
                                )
                              else
                                ElevatedButton.icon(
                                  onPressed: _pauseTimer,
                                  icon: const Icon(Icons.pause),
                                  label: Text(l10n.pauseTimer),
                                  key: const Key('pauseButton'),
                                ),
                              ElevatedButton.icon(
                                onPressed: () => _confirmStop(context, l10n),
                                icon: const Icon(Icons.stop),
                                label: Text(l10n.stopTimer),
                                key: const Key('stopButton'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: theme.colorScheme.error,
                                  foregroundColor: theme.colorScheme.onError,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmStop(BuildContext context, AppLocalizations l10n) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.stopTimerConfirmTitle),
        content: Text(l10n.stopTimerConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            child: Text(l10n.stopTimer),
          ),
        ],
      ),
    );

    if ((confirmed ?? false) && mounted) {
      await ref.read(homeNotifierProvider.notifier).reset();
    }
  }

  Future<void> _startAnimationController() async {
    if (!mounted) return;
    if (widget.isPaused || MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      return;
    }
    const start = 0.0;
    const stop = .78;
    await _controller.repeat(
      reverse: true,
      min: start,
      max: stop,
      period: _controller.duration! * (stop - start),
    );
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(_oneSecond, (timer) {
      final currentSeconds = _remainingSecondsNotifier.value;
      if (currentSeconds <= 0) {
        _timer?.cancel();
        if (mounted) {
          final l10n = AppLocalizations.of(context)!;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l10n.timerCompleteSnackbar)));
        }
        unawaited(
          ref
              .read(homeNotifierProvider.notifier)
              .reset(completedNaturally: true),
        );
      } else if (!widget.isPaused) {
        _remainingSecondsNotifier.value = currentSeconds - 1;
      }
    });
  }

  Future<void> _pauseTimer() async {
    await ref.read(homeNotifierProvider.notifier).pauseTimer();
  }

  Future<void> _resumeTimer() async {
    await ref.read(homeNotifierProvider.notifier).resumeTimer();
  }

  double _calculateProgress(int remainingSeconds) {
    if (widget.totalDurationInSeconds <= 0) {
      return 1;
    }
    final calculated =
        (widget.totalDurationInSeconds - remainingSeconds) /
        widget.totalDurationInSeconds;
    return switch (calculated) {
      < 0.0 => 0.0,
      > 1.0 => 1.0,
      _ => calculated,
    };
  }

  String _format(Duration duration) {
    final initialFormat = duration.toString().split('.').first.padLeft(8, '0');
    if (duration.inMinutes > 59) {
      return initialFormat;
    }

    return initialFormat.substring(initialFormat.indexOf(':') + 1);
  }

  Widget _buildWaveWidget(double width, double height, Color drinkColorStart) {
    return CustomPaint(
      size: Size(width, height),
      painter: _WavePainter(
        color: drinkColorStart,
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
    );
  }

  void _syncRemainingTime({required bool fromInitState}) {
    if (widget.isPaused) {
      _timer?.cancel();
      _remainingSecondsNotifier.value =
          widget.remainingSecondsWhenPaused ?? _remainingSecondsNotifier.value;
      return;
    }

    final seconds = widget.partialRunData.endTime
        .difference(DateTime.now())
        .inSeconds;

    if (seconds <= 0) {
      _timer?.cancel();
      _remainingSecondsNotifier.value = 0;
      if (fromInitState) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            unawaited(
              ref
                  .read(homeNotifierProvider.notifier)
                  .reset(completedNaturally: true),
            );
          }
        });
      } else {
        if (mounted) {
          final l10n = AppLocalizations.of(context)!;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l10n.timerCompleteSnackbar)));
        }
        unawaited(
          ref
              .read(homeNotifierProvider.notifier)
              .reset(completedNaturally: true),
        );
      }
      return;
    }

    _remainingSecondsNotifier.value = seconds;
    _startTimer();
  }
}

class _WavePainter extends CustomPainter {
  const new({required this.color, required this.backgroundColor});

  final Color color;
  final Color backgroundColor;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = backgroundColor;
    canvas.drawRect(Offset.zero & size, bgPaint);

    final wavePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final baseHeight = size.height * 0.75;
    final amplitude = size.height * 0.12;
    final path = Path()..moveTo(0, baseHeight);

    for (var x = 0.0; x <= size.width; x += 2) {
      final y =
          baseHeight + math.sin((x / size.width) * 2 * math.pi) * amplitude;
      path.lineTo(x, y);
    }

    path
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(path, wavePaint);
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.backgroundColor != backgroundColor;
  }
}
