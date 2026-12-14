import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config/app_config.dart';
import 'providers/app_locale_provider.dart';
import 'screens/shell_screen.dart';
import 'theme/tactical_theme.dart';

export 'providers/app_locale_provider.dart' show appLocaleProvider;

/// Eigenständige „Field-Device“-Farb- und Typografie-Palette (Legal-by-Design).
///
/// Zentrale, markenneutrale Palette für die taktische Offline-Oberfläche.
abstract final class PalmGridTheme {
  static const Color scaffoldBg = TacticalTheme.slate;
  static const Color surfaceBg = TacticalTheme.slateRaised;
  static const Color surfaceElevated = Color(0xFF1F2B38);
  static const Color oceanAccent = TacticalTheme.oceanBlue;
  static const Color coralAccent = TacticalTheme.warmCoral;
  static const Color textPrimary = TacticalTheme.textPrimary;
  static const Color textSecondary = TacticalTheme.textSecondary;
  static const Color borderSubtle = Color(0xFF2B3A4A);

  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: oceanAccent,
      onPrimary: Color(0xFF071A18),
      secondary: coralAccent,
      onSecondary: Color(0xFF1E0B06),
      surface: surfaceBg,
      onSurface: textPrimary,
      error: Color(0xFFFF5252),
      onError: Colors.white,
      outline: borderSubtle,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      fontFamily: 'Inter',
      dividerColor: borderSubtle,
      dividerTheme: const DividerThemeData(
        color: borderSubtle,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surfaceBg,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Anton',
          fontSize: 20,
          letterSpacing: 0.6,
          color: textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceBg,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: borderSubtle),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceBg,
        indicatorColor: oceanAccent.withValues(alpha: 0.2),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>(
          (Set<WidgetState> states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? oceanAccent : textSecondary,
            );
          },
        ),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>(
          (Set<WidgetState> states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              size: 22,
              color: selected ? oceanAccent : textSecondary,
            );
          },
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceElevated,
        selectedColor: oceanAccent.withValues(alpha: 0.22),
        side: const BorderSide(color: borderSubtle),
        labelStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        checkmarkColor: oceanAccent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith<Color>(
            (Set<WidgetState> states) {
              if (states.contains(WidgetState.selected)) {
                return oceanAccent.withValues(alpha: 0.22);
              }
              return surfaceElevated;
            },
          ),
          foregroundColor: WidgetStateProperty.resolveWith<Color>(
            (Set<WidgetState> states) {
              if (states.contains(WidgetState.selected)) {
                return oceanAccent;
              }
              return textSecondary;
            },
          ),
          side: const WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: borderSubtle),
          ),
          textStyle: const WidgetStatePropertyAll<TextStyle>(
            TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: oceanAccent,
          foregroundColor: const Color(0xFF071A18),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceBg,
        hintStyle: const TextStyle(color: textSecondary, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: oceanAccent, width: 1.5),
        ),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          fontFamily: 'Anton',
          fontSize: 24,
          letterSpacing: 0.5,
          color: textPrimary,
        ),
        titleLarge: TextStyle(
          fontFamily: 'Inter',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        titleMedium: TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        bodyMedium: TextStyle(
          fontFamily: 'Inter',
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: textPrimary,
          height: 1.35,
        ),
        bodySmall: TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: textSecondary,
          height: 1.35,
        ),
      ),
    );
  }
}

/// Wurzel-Widget der Offline-First-Companion-App.
class PalmGridApp extends ConsumerWidget {
  const PalmGridApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(appLocaleProvider);

    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: PalmGridTheme.dark(),
      themeMode: ThemeMode.dark,
      locale: locale,
      supportedLocales: const <Locale>[
        Locale('de'),
        Locale('en'),
      ],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const ShellScreen(),
    );
  }
}
