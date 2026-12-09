import 'package:flutter/material.dart';

/// Cores base da identidade visual, compartilhadas por temas e componentes.
const wine = Color(0xFF6D2437);
const cream = Color(0xFFFAF6EF);

/// Monta os temas claro e escuro com tokens Material 3 consistentes.
class AppTheme {
  static ThemeData get light => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: wine,
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: cream,
    useMaterial3: true,
    fontFamily: 'Roboto',
  );

  static ThemeData get dark {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFFF0A5B8),
      onPrimary: Color(0xFF42101F),
      secondary: Color(0xFFE6B7C3),
      onSecondary: Color(0xFF35151E),
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF690005),
      surface: Color(0xFF211A1D),
      onSurface: Color(0xFFF3E7EA),
      surfaceContainerHighest: Color(0xFF382D31),
      onSurfaceVariant: Color(0xFFD7C1C7),
      outline: Color(0xFFA98D95),
      outlineVariant: Color(0xFF59474D),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: Color(0xFFF3E7EA),
      onInverseSurface: Color(0xFF33292D),
      inversePrimary: Color(0xFF8E4056),
      surfaceTint: Color(0xFFF0A5B8),
    );

    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF171316),
      cardColor: scheme.surface,
      canvasColor: const Color(0xFF171316),
      dividerColor: scheme.outlineVariant,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF211A1D),
        foregroundColor: Color(0xFFF3E7EA),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF211A1D),
        indicatorColor: scheme.primary.withValues(alpha: .18),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerHighest,
        selectedColor: scheme.primary.withValues(alpha: .2),
        labelStyle: TextStyle(color: scheme.onSurface),
        secondaryLabelStyle: TextStyle(color: scheme.primary),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      useMaterial3: true,
      fontFamily: 'Roboto',
    );
  }
}
