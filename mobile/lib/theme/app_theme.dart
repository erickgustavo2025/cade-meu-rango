import 'package:material_ui/material_ui.dart';

class RangoColors {
  RangoColors._();

  static const ink = Color(0xFF0B0B0B);
  static const charcoal = Color(0xFF171717);
  static const raised = Color(0xFF222222);
  static const orange = Color(0xFFFF5B0A);
  static const gold = Color(0xFFFFAD0A);
  static const cream = Color(0xFFF5EEE4);
  static const paper = Color(0xFFFFF9F0);
  static const muted = Color(0xFFBDB4A8);
  static const success = Color(0xFF4EC96B);
  static const danger = Color(0xFFFF625F);
}

class AppTheme {
  AppTheme._();

  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: RangoColors.orange,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFF4A1B05),
      onPrimaryContainer: RangoColors.cream,
      secondary: RangoColors.gold,
      onSecondary: RangoColors.ink,
      secondaryContainer: Color(0xFF4B3400),
      onSecondaryContainer: RangoColors.cream,
      error: RangoColors.danger,
      surface: RangoColors.charcoal,
      onSurface: RangoColors.cream,
      outline: Color(0xFF5B5149),
      outlineVariant: Color(0xFF332D29),
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: RangoColors.ink,
    );

    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        displayLarge: _display(base.textTheme.displayLarge),
        displayMedium: _display(base.textTheme.displayMedium),
        displaySmall: _display(base.textTheme.displaySmall),
        headlineLarge: _display(base.textTheme.headlineLarge),
        headlineMedium: _display(base.textTheme.headlineMedium),
        headlineSmall: _display(base.textTheme.headlineSmall),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: RangoColors.cream,
        ),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.35),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.35),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: RangoColors.ink,
        foregroundColor: RangoColors.cream,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: RangoColors.cream,
          fontFamily: 'sans-serif-condensed',
          fontSize: 20,
          fontWeight: FontWeight.w900,
          fontStyle: FontStyle.italic,
          letterSpacing: -.3,
        ),
      ),
      cardTheme: const CardThemeData(
        color: RangoColors.charcoal,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.symmetric(vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: Color(0xFF342D29)),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: RangoColors.charcoal,
        labelStyle: TextStyle(color: RangoColors.muted),
        hintStyle: TextStyle(color: Color(0xFF817970)),
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          borderSide: BorderSide(color: Color(0xFF4A423C)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          borderSide: BorderSide(color: Color(0xFF4A423C)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          borderSide: BorderSide(color: RangoColors.orange, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          borderSide: BorderSide(color: RangoColors.danger),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          side: const BorderSide(color: Color(0xFF655B53)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Color(0xFF111111),
        indicatorColor: Color(0xFF4A1B05),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
        height: 72,
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: RangoColors.raised,
        side: const BorderSide(color: Color(0xFF453B34)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
        labelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          color: RangoColors.cream,
        ),
        iconTheme: const IconThemeData(color: RangoColors.orange),
      ),
      dividerTheme: const DividerThemeData(color: Color(0xFF382F2A)),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: RangoColors.paper,
        contentTextStyle: TextStyle(color: RangoColors.ink, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: RangoColors.charcoal,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(24)),
        ),
      ),
    );
  }

  static TextStyle? _display(TextStyle? source) => source?.copyWith(
        color: RangoColors.cream,
        fontFamily: 'sans-serif-condensed',
        fontWeight: FontWeight.w900,
        fontStyle: FontStyle.italic,
        letterSpacing: -1,
        height: .98,
      );
}
