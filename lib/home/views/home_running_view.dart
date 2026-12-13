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
  Timer? _timer;
  final _oneSecond = const Duration(seconds: 1);
  String _formattedDuration = '';
  double _opacity = 0;
  int _timeInSeconds = 0;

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
  void didUpdateWidget(covariant HomeRunningView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isPaused != oldWidget.isPaused ||
        widget.partialRunData.endTime != oldWidget.partialRunData.endTime) {
      _syncRemainingTime(fromInitState: false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.resumed && !widget.isPaused) {
      _syncRemainingTime(fromInitState: false);
      if (mounted) {
        setState(() {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final customColors = Theme.of(context).extension<CustomColors>()!;
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: _opacity,
            child: Column(
              children: [
                _buildWaveWidget(
                  double.infinity,
                  50,
                  customColors.drinkStartColor!,
                ),
                Flexible(
                  flex: 100,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          customColors.drinkStartColor!,
                          customColors.drinkEndColor!,
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Lottie.asset(
                MediaQuery.of(context).platformBrightness == Brightness.light
                    ? 'assets/lottie/activeDrinkLight.json'
                    : 'assets/lottie/activeDrinkDark.json',
                key: const Key('activeDrinkAnimation'),
                width: lottieWidthHeight,
                height: lottieWidthHeight,
                controller: _controller,
                onLoaded: (composition) async {
                  _controller.duration = composition.duration;
                  await _startAnimationController();
                },
              ),
              const SizedBox(height: 16),
              // Circular Progress Indicator
              Semantics(
                label: 'Timer progress: ${(_opacity * 100).round()}% complete',
                value: _formattedDuration,
                child: SizedBox(
                  width: 200,
                  height: 200,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Background circle
                      Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest
                              .withValues(
                                alpha:
                                    Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? 0.5
                                    : 0.3,
                              ),
                        ),
                      ),
                      // Progress circle
                      SizedBox(
                        width: 200,
                        height: 200,
                        child: CircularProgressIndicator(
                          value: _opacity,
                          strokeWidth: 8,
                          backgroundColor: Colors.transparent,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      // Timer text in center
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _formattedDuration,
                            key: const Key('runningTimer'),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                            semanticsLabel: l10n.runningTimerSemanticsLabel,
                          ),
                          if (widget.isPaused)
                            Text(
                              l10n.paused,
                              style: TextStyle(
                                fontSize: 14,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.isPaused)
                    Semantics(
                      button: true,
                      label: 'Resume timer',
                      child: ElevatedButton.icon(
                        onPressed: _resumeTimer,
                        icon: const Icon(Icons.play_arrow),
                        label: Text(l10n.resumeTimer),
                        key: const Key('resumeButton'),
                      ),
                    )
                  else
                    Semantics(
                      button: true,
                      label: 'Pause timer',
                      child: ElevatedButton.icon(
                        onPressed: _pauseTimer,
                        icon: const Icon(Icons.pause),
                        label: Text(l10n.pauseTimer),
                        key: const Key('pauseButton'),
                      ),
                    ),
                  const SizedBox(width: 16),
                  Semantics(
                    button: true,
                    label: 'Stop timer',
                    child: ElevatedButton.icon(
                      onPressed: () =>
                          ref.read(homeNotifierProvider.notifier).reset(),
                      icon: const Icon(Icons.stop),
                      label: Text(l10n.stopTimer),
                      key: const Key('stopButton'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.error,
                        foregroundColor: Theme.of(context).colorScheme.onError,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _startAnimationController() async {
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
      if (_timeInSeconds <= 0) {
        _timer?.cancel();
        // This is intentionally not awaited as we don't need
        // to wait for the reset to complete
        unawaited(ref.read(homeNotifierProvider.notifier).reset());
      } else if (!widget.isPaused) {
        _timeInSeconds--;
        _calculateTimeDisplay();
        // Only call setState if the display actually changed
        if (mounted) {
          setState(() {});
        }
      }
    });
  }

  Future<void> _pauseTimer() async {
    await ref.read(homeNotifierProvider.notifier).pauseTimer();
  }

  Future<void> _resumeTimer() async {
    await ref.read(homeNotifierProvider.notifier).resumeTimer();
  }

  void _calculateTimeDisplay() {
    final timeDifference = Duration(seconds: _timeInSeconds);
    if (widget.totalDurationInSeconds <= 0) {
      _opacity = 1.0;
    } else {
      final calculatedOpacity =
          (widget.totalDurationInSeconds - timeDifference.inSeconds) /
          widget.totalDurationInSeconds;
      _opacity = switch (calculatedOpacity) {
        < 0.0 => 0.0,
        > 1.0 => 1.0,
        _ => calculatedOpacity,
      };
    }
    _formattedDuration = _format(timeDifference);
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
      _timeInSeconds = widget.remainingSecondsWhenPaused ?? _timeInSeconds;
      _calculateTimeDisplay();
      return;
    }

    final seconds = widget.partialRunData.endTime
        .difference(DateTime.now())
        .inSeconds;

    if (seconds <= 0) {
      _timer?.cancel();
      _timeInSeconds = 0;
      _calculateTimeDisplay();
      if (fromInitState) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            unawaited(ref.read(homeNotifierProvider.notifier).reset());
          }
        });
      } else {
        unawaited(ref.read(homeNotifierProvider.notifier).reset());
      }
      return;
    }

    _timeInSeconds = seconds;
    _calculateTimeDisplay();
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
