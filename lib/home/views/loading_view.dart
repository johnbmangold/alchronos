import 'package:alchronos/l10n/app_localizations.dart';
import 'package:alchronos/main.dart';
import 'package:material_ui/material_ui.dart';

/// The view displayed when the home screen is in a loading state.
class LoadingView extends StatefulWidget {
  /// Creates a [LoadingView].
  const new({super.key});

  @override
  State<LoadingView> createState() => _LoadingViewState();
}

class _LoadingViewState extends State<LoadingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final color = Theme.of(context).extension<CustomColors>()!.brand!;
    return Scaffold(
      body: Semantics(
        label: l10n.loadingLabel,
        excludeSemantics: true,
        child: Center(
          key: const Key('loadingView'),
          child: Stack(
            alignment: Alignment.center,
            children: [
              FadeTransition(
                opacity: Tween<double>(begin: 0.5, end: 0).animate(_controller),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 1, end: 1.6).animate(_controller),
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                    ),
                  ),
                ),
              ),
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
                child: const Center(child: Icon(Icons.emoji_food_beverage)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
