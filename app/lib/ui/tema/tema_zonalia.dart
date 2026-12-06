import 'package:flutter/material.dart';

/// Paleta de Zonalia, sacada del azul del logo.
///
/// - [azul]: el color del logo. Barras, botones principales y textos de marca.
/// - [azulProfundo]: barras en tema oscuro y fondos de marca.
/// - [ambar]: acento cálido (paquete). Botón flotante, indicador de la sección activa.
/// - Colores fijos por estado, los mismos en toda la app (etiquetas, números de Inicio,
///   marcadores y ruta del mapa): verde [entregado], ámbar [enRuta], rojo [fallido] y
///   gris [pendiente] (por asignar o por salir). Nunca se usa otro color para un estado.
abstract final class PaletaZonalia {
  static const Color azul = Color(0xFF1A3970);
  static const Color azulProfundo = Color(0xFF10254D);
  static const Color azulClaro = Color(0xFFDCE6F7);
  static const Color ambar = Color(0xFFF5A623);
  static const Color fondo = Color(0xFFF5F7FB);

  static const Color entregado = Color(0xFF2E7D32);
  static const Color enRuta = Color(0xFFF5A623);
  static const Color fallido = Color(0xFFC62828);
  static const Color pendiente = Color(0xFF757575);

  /// Texto oscuro sobre ámbar: el blanco no se lee bien sobre ese fondo.
  static Color textoSobre(Color fondo) =>
      fondo == enRuta ? const Color(0xFF3D2800) : Colors.white;

  /// Color de un estado de paquete o de un resultado de entrega.
  static Color deEstado(String estado) => switch (estado) {
    'entregado' => entregado,
    'en_ruta' => enRuta,
    'fallido' || 'devuelto' => fallido,
    _ => pendiente,
  };
}

/// Tema claro y oscuro de toda la app (Android, Windows y web usan el mismo).
abstract final class TemaZonalia {
  static ThemeData get claro => _tema(
    ColorScheme.fromSeed(
      seedColor: PaletaZonalia.azul,
      primary: PaletaZonalia.azul,
      onPrimary: Colors.white,
      primaryContainer: PaletaZonalia.azulClaro,
      onPrimaryContainer: PaletaZonalia.azulProfundo,
      secondary: PaletaZonalia.ambar,
      onSecondary: const Color(0xFF2B1D00),
      secondaryContainer: const Color(0xFFFFE3B0),
      onSecondaryContainer: const Color(0xFF2B1D00),
      surface: Colors.white,
    ),
    fondo: PaletaZonalia.fondo,
    barra: PaletaZonalia.azul,
  );

  static ThemeData get oscuro => _tema(
    ColorScheme.fromSeed(
      seedColor: PaletaZonalia.azul,
      brightness: Brightness.dark,
      secondary: PaletaZonalia.ambar,
      onSecondary: const Color(0xFF2B1D00),
    ),
    fondo: null,
    barra: PaletaZonalia.azulProfundo,
  );

  static ThemeData _tema(
    ColorScheme esquema, {
    required Color? fondo,
    required Color barra,
  }) {
    final redondo12 = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: esquema,
      scaffoldBackgroundColor: fondo ?? esquema.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: barra,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 2,
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: esquema.secondaryContainer,
        backgroundColor: esquema.surface,
        elevation: 3,
      ),
      navigationRailTheme: NavigationRailThemeData(
        indicatorColor: esquema.secondaryContainer,
        backgroundColor: esquema.surface,
        selectedIconTheme: IconThemeData(color: esquema.onSecondaryContainer),
        selectedLabelTextStyle: TextStyle(
          color: esquema.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: esquema.surface,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: esquema.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: esquema.surfaceContainerHighest.withValues(alpha: 0.4),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: redondo12,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: redondo12,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: esquema.secondary,
        foregroundColor: esquema.onSecondary,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      dividerTheme: DividerThemeData(color: esquema.outlineVariant),
    );
  }
}
