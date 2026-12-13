import 'dart:developer' as developer;

import 'package:alchronos/home/views/home_screen.dart';
import 'package:alchronos/infrastructure/services/notification_service.dart';
import 'package:alchronos/l10n/app_localizations.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The fallback title used when no title is provided for the notification.
const fallbackTitle = 'Drink Timer Complete';

/// The fallback message used when no message is provided for the notification.
const fallbackMessage =
    "You can order another drink when you're feeling up to it.";

/// The main entry point for the Flutter application.
void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const ProviderScope(child: AlchronosApp()));
}

/// The root widget of the Alchronos application.
class AlchronosApp extends ConsumerStatefulWidget {
  /// Creates an [AlchronosApp] widget.
  const new({super.key});

  @override
  ConsumerState<AlchronosApp> createState() => _AlchronosAppState();
}

class _AlchronosAppState extends ConsumerState<AlchronosApp> {
  @override
  void initState() {
    super.initState();
    // Initialize notifications
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final notificationService = ref.read(notificationServiceProvider);
      await notificationService.initialize(headless: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final alchronosPink = Colors.pink.shade100;
    var lightCustomColors = CustomColors(
      brand: alchronosPink,
      drinkStartColor: Colors.amber.shade300,
      drinkEndColor: Colors.amberAccent.shade700,
    );
    var darkCustomColors = CustomColors(
      brand: alchronosPink,
      drinkStartColor: Colors.amber.shade400,
      drinkEndColor: Colors.amberAccent.shade400,
    );

    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        ColorScheme lightColorScheme;
        ColorScheme darkColorScheme;

        if (lightDynamic != null && darkDynamic != null) {
          lightColorScheme = lightDynamic.harmonized();
          lightCustomColors = lightCustomColors.harmonized(lightColorScheme);
          darkColorScheme = darkDynamic.harmonized();
          darkCustomColors = darkCustomColors.harmonized(darkColorScheme);
        } else {
          lightColorScheme = ColorScheme.fromSeed(seedColor: alchronosPink);
          darkColorScheme = ColorScheme.fromSeed(
            seedColor: alchronosPink,
            brightness: Brightness.dark,
          );
        }

        return MaterialApp(
          title: 'Alchronos',
          theme: ThemeData(
            colorScheme: lightColorScheme,
            extensions: [lightCustomColors],
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: darkColorScheme,
            extensions: [darkCustomColors],
            useMaterial3: true,
          ),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HomeScreen(),
        );
      },
    );
  }
}

/// Callback triggered when a notification is tapped while the app
/// is in the background.
@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse notificationResponse) {
  developer.log(
    'notification(${notificationResponse.id}) action tapped: '
    '${notificationResponse.actionId} with '
    'payload: ${notificationResponse.payload}',
    name: 'alchronos.notifications',
  );
  if (notificationResponse.input?.isNotEmpty ?? false) {
    developer.log(
      'notification action tapped with input: ${notificationResponse.input}',
      name: 'alchronos.notifications',
    );
  }
}

/// Defines custom theme colors extending the standard ThemeData.
@immutable
class CustomColors extends ThemeExtension<CustomColors> {
  /// Creates [CustomColors] with the specified brand and drink colors.
  const new({
    required this.brand,
    required this.drinkStartColor,
    required this.drinkEndColor,
  });

  /// The primary brand color.
  final Color? brand;

  /// The starting gradient color for the drink animation.
  final Color? drinkStartColor;

  /// The ending gradient color for the drink animation.
  final Color? drinkEndColor;

  @override
  CustomColors copyWith({
    Color? brand,
    Color? drinkStartColor,
    Color? drinkEndColor,
  }) {
    return CustomColors(
      brand: brand ?? this.brand,
      drinkStartColor: drinkStartColor ?? this.drinkStartColor,
      drinkEndColor: drinkEndColor ?? this.drinkEndColor,
    );
  }

  @override
  CustomColors lerp(ThemeExtension<CustomColors>? other, double t) {
    if (other is! CustomColors) {
      return this;
    }
    return CustomColors(
      brand: Color.lerp(brand, other.brand, t),
      drinkStartColor: Color.lerp(drinkStartColor, other.drinkStartColor, t),
      drinkEndColor: Color.lerp(drinkEndColor, other.drinkEndColor, t),
    );
  }

  /// Harmonizes the custom colors with the given dynamic [ColorScheme].
  CustomColors harmonized(ColorScheme dynamic) {
    return copyWith(
      brand: brand!.harmonizeWith(dynamic.primary),
      drinkStartColor: drinkStartColor!.harmonizeWith(dynamic.primary),
      drinkEndColor: drinkEndColor!.harmonizeWith(dynamic.primary),
    );
  }
}
