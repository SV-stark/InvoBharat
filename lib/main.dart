import 'dart:io';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:gap/gap.dart';

import 'package:invobharat/providers/database_provider.dart';
import 'package:invobharat/providers/business_profile_provider.dart';
import 'package:invobharat/providers/theme_provider.dart';
import 'package:invobharat/utils/app_router.dart';
import 'package:invobharat/services/logger_service.dart';

import 'package:flutter/foundation.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final talker = TalkerFlutter.init();

  // Ensure errors are logged without leaking sensitive stack traces in release mode
  ErrorWidget.builder = (final FlutterErrorDetails details) {
    talker.handle(details.exception, details.stack, 'Flutter Error');
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        color: const Color.fromARGB(255, 122, 16, 16),
        padding: const EdgeInsets.all(20),
        alignment: Alignment.center,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "Critical Application Error",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  decoration: TextDecoration.none,
                  fontWeight: FontWeight.bold,
                ),
                textDirection: TextDirection.ltr,
              ),
              const Gap(10),
              Text(
                kReleaseMode
                    ? "An unexpected error occurred. Please restart the application."
                    : details.exceptionAsString(),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  decoration: TextDecoration.none,
                ),
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
              ),
              if (!kReleaseMode) ...[
                const Gap(20),
                Text(
                  details.stack.toString(),
                  style: const TextStyle(
                    color: Colors.white38,
                    fontSize: 10,
                    fontFamily: 'Consolas',
                    decoration: TextDecoration.none,
                  ),
                  textDirection: TextDirection.ltr,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  };

  runApp(
    ProviderScope(
      observers: kReleaseMode ? [] : [RiverpodTalkerObserver(talker: talker)],
      overrides: [talkerProvider.overrideWithValue(talker)],
      child: const InvoBharatApp(),
    ),
  );
}

class InvoBharatApp extends ConsumerWidget {
  const InvoBharatApp({super.key});

  @override
  Widget build(final BuildContext context, final WidgetRef ref) {
    final profileColorValue = ref.watch(
      businessProfileProvider.select((final p) => p.colorValue),
    );
    final appInit = ref.watch(appInitializationProvider);

    final isDesktop = !kIsWeb && (Platform.isWindows || Platform.isLinux);

    return appInit.when(
      data: (_) {
        final profileColor = Color(profileColorValue);
        if (isDesktop) {
          final accentColor = _getAccentColor(profileColor);
          return fluent.FluentApp.router(
            title: 'InvoBharat',
            debugShowCheckedModeBanner: false,
            themeMode: _getFluentThemeMode(ref.watch(themeProvider)),
            theme: fluent.FluentThemeData(
              brightness: Brightness.light,
              visualDensity: fluent.VisualDensity.standard,
              shadowColor: fluent.Colors.black,
              accentColor: accentColor,
            ),
            darkTheme: fluent.FluentThemeData(
              brightness: Brightness.dark,
              visualDensity: fluent.VisualDensity.standard,
              shadowColor: fluent.Colors.black,
              accentColor: accentColor,
            ),
            routerConfig: appRouter,
          );
        }

        final themeMode = ref.watch(themeProvider);

        return MaterialApp.router(
          title: 'InvoBharat',
          debugShowCheckedModeBanner: false,
          themeMode: themeMode,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            colorScheme: ColorScheme.fromSeed(seedColor: profileColor),
            textTheme: ThemeData.light().textTheme.apply(
              fontFamily: 'NotoSans',
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorScheme: ColorScheme.fromSeed(
              seedColor: profileColor,
              brightness: Brightness.dark,
            ),
            textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'NotoSans'),
          ),
          routerConfig: appRouter,
        );
      },
      loading: () {
        if (isDesktop) {
          return fluent.FluentApp(
            home: fluent.ScaffoldPage(
              content: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const fluent.ProgressRing(),
                    const Gap(20),
                    Consumer(
                      builder: (final context, final ref, _) {
                        final status = ref.watch(migrationStatusProvider);
                        return Text(
                          status,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return MaterialApp(
          home: Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const Gap(20),
                  Consumer(
                    builder: (final context, final ref, _) {
                      final status = ref.watch(migrationStatusProvider);
                      return Text(
                        status,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
      error: (final err, final stack) {
        if (isDesktop) {
          return fluent.FluentApp(
            home: fluent.ScaffoldPage(
              content: Center(child: Text("Error initializing app: $err")),
            ),
          );
        }
        return MaterialApp(
          home: Scaffold(
            body: Center(child: Text("Error initializing app: $err")),
          ),
        );
      },
    );
  }

  fluent.ThemeMode _getFluentThemeMode(final ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return fluent.ThemeMode.system;
      case ThemeMode.light:
        return fluent.ThemeMode.light;
      case ThemeMode.dark:
        return fluent.ThemeMode.dark;
    }
  }

  fluent.AccentColor _getAccentColor(final Color color) {
    final colorMap = {
      fluent.Colors.teal.toARGB32(): fluent.Colors.teal,
      fluent.Colors.blue.toARGB32(): fluent.Colors.blue,
      fluent.Colors.red.toARGB32(): fluent.Colors.red,
      fluent.Colors.orange.toARGB32(): fluent.Colors.orange,
      fluent.Colors.green.toARGB32(): fluent.Colors.green,
      fluent.Colors.purple.toARGB32(): fluent.Colors.purple,
      fluent.Colors.magenta.toARGB32(): fluent.Colors.magenta,
      fluent.Colors.yellow.toARGB32(): fluent.Colors.yellow,
      Colors.teal.toARGB32(): fluent.Colors.teal,
      Colors.blue.toARGB32(): fluent.Colors.blue,
      Colors.indigo.toARGB32(): fluent.Colors.blue,
      Colors.purple.toARGB32(): fluent.Colors.purple,
      Colors.pink.toARGB32(): fluent.Colors.magenta,
      Colors.red.toARGB32(): fluent.Colors.red,
      Colors.deepOrange.toARGB32(): fluent.Colors.orange,
      Colors.orange.toARGB32(): fluent.Colors.orange,
      Colors.amber.toARGB32(): fluent.Colors.yellow,
      Colors.yellow.toARGB32(): fluent.Colors.yellow,
      Colors.green.toARGB32(): fluent.Colors.green,
    };

    if (colorMap.containsKey(color.toARGB32())) {
      return colorMap[color.toARGB32()]!;
    }

    final hsl = HSLColor.fromColor(color);
    final Map<String, Color> swatch = {
      'normal': color,
      'dark': hsl
          .withLightness((hsl.lightness - 0.15).clamp(0.0, 1.0))
          .toColor(),
      'light': hsl
          .withLightness((hsl.lightness + 0.15).clamp(0.0, 1.0))
          .toColor(),
      'darkest': hsl
          .withLightness((hsl.lightness - 0.3).clamp(0.0, 1.0))
          .toColor(),
      'darker': hsl
          .withLightness((hsl.lightness - 0.075).clamp(0.0, 1.0))
          .toColor(),
      'lighter': hsl
          .withLightness((hsl.lightness + 0.075).clamp(0.0, 1.0))
          .toColor(),
      'lightest': hsl
          .withLightness((hsl.lightness + 0.3).clamp(0.0, 1.0))
          .toColor(),
    };
    return fluent.AccentColor('normal', swatch);
  }
}
