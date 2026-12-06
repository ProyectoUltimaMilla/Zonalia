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
  static const Color azulBrillante = Color(0xFF2B5BB5);
  static const Color violeta = Color(0xFF4B3FA0);
  static const Color azulClaro = Color(0xFFDCE6F7);
  static const Color ambar = Color(0xFFF5A623);
  static const Color fondo = Color(0xFFF5F7FB);

  /// Fondo y superficies del tema oscuro: azul noche, no negro puro.
  static const Color fondoOscuro = Color(0xFF0B1324);
  static const Color superficieOscura = Color(0xFF131D33);

  static const Color entregado = Color(0xFF2E7D32);
  static const Color enRuta = Color(0xFFF5A623);
  static const Color fallido = Color(0xFFC62828);
  static const Color pendiente = Color(0xFF757575);

  /// Colores del degradado que se mueve en los fondos de marca (color shift).
  static const List<Color> degradadoMarca = [
    azulProfundo,
    azul,
    azulBrillante,
    violeta,
  ];

  /// El mismo efecto en verdes suaves, para "Entrega confirmada".
  static const List<Color> degradadoExito = [
    Color(0xFF1B5E20),
    entregado,
    Color(0xFF43A047),
    Color(0xFF26A69A),
  ];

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

  /// Ícono de cada estado (redondeado, el mismo en toda la app).
  static IconData iconoDeEstado(String estado) => switch (estado) {
    'entregado' => Icons.check_circle_rounded,
    'en_ruta' => Icons.local_shipping_rounded,
    'fallido' || 'devuelto' => Icons.cancel_rounded,
    _ => Icons.inventory_2_rounded,
  };
}

/// Espaciados: todo es múltiplo de 4 (4, 8, 12, 16, 24, 32, 48).
abstract final class Espacio {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

/// Radios de las esquinas.
abstract final class Radios {
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
}

/// Sombras suaves (en oscuro casi no se ven; ahí manda el borde).
abstract final class Sombra {
  static List<BoxShadow> suave(Brightness brillo) => [
    BoxShadow(
      color: brillo == Brightness.light
          ? const Color(0x14102540)
          : const Color(0x33000000),
      blurRadius: 16,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> elevada(Brightness brillo) => [
    BoxShadow(
      color: brillo == Brightness.light
          ? const Color(0x24102540)
          : const Color(0x55000000),
      blurRadius: 28,
      offset: const Offset(0, 10),
    ),
  ];
}

/// Duraciones y curva de las animaciones: entre 200 y 400 ms, siempre suaves.
abstract final class Duracion {
  static const Duration corta = Duration(milliseconds: 200);
  static const Duration media = Duration(milliseconds: 300);
  static const Duration larga = Duration(milliseconds: 400);
  static const Curve curva = Curves.easeOutCubic;
}

/// Fuente de la app (assets/fuentes, licencia OFL): Plus Jakarta Sans.
const String fuenteZonalia = 'PlusJakartaSans';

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
      primary: const Color(0xFFA9C2F2),
      onPrimary: PaletaZonalia.azulProfundo,
      primaryContainer: PaletaZonalia.azul,
      onPrimaryContainer: PaletaZonalia.azulClaro,
      secondary: PaletaZonalia.ambar,
      onSecondary: const Color(0xFF2B1D00),
      secondaryContainer: const Color(0xFF5C3F00),
      onSecondaryContainer: const Color(0xFFFFE3B0),
      surface: PaletaZonalia.superficieOscura,
      surfaceContainerHighest: const Color(0xFF223050),
    ),
    fondo: PaletaZonalia.fondoOscuro,
    barra: PaletaZonalia.azulProfundo,
  );

  /// Escala tipográfica: títulos con más peso y letra un poco más cerrada.
  static TextTheme _textos(TextTheme base, Color texto) => base
      .copyWith(
        displaySmall: base.displaySmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -1,
        ),
        headlineMedium: base.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        headlineSmall: base.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        titleSmall: base.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        labelMedium: base.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      )
      .apply(fontFamily: fuenteZonalia, bodyColor: texto, displayColor: texto);

  static ThemeData _tema(
    ColorScheme esquema, {
    required Color fondo,
    required Color barra,
  }) {
    final redondo = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radios.m),
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: esquema,
      fontFamily: fuenteZonalia,
    );
    return base.copyWith(
      scaffoldBackgroundColor: fondo,
      textTheme: _textos(base.textTheme, esquema.onSurface),
      appBarTheme: AppBarTheme(
        backgroundColor: barra,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 2,
        titleTextStyle: const TextStyle(
          fontFamily: fuenteZonalia,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: esquema.secondaryContainer,
        backgroundColor: esquema.surface,
        elevation: 3,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (estados) => TextStyle(
            fontFamily: fuenteZonalia,
            fontSize: 12,
            color: esquema.onSurface,
            fontWeight: estados.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      // El riel lateral va sobre el degradado azul de marca: textos claros.
      navigationRailTheme: NavigationRailThemeData(
        indicatorColor: esquema.secondaryContainer,
        backgroundColor: Colors.transparent,
        selectedIconTheme: IconThemeData(color: esquema.onSecondaryContainer),
        unselectedIconTheme: const IconThemeData(color: Colors.white70),
        unselectedLabelTextStyle: const TextStyle(
          fontFamily: fuenteZonalia,
          color: Colors.white70,
          fontWeight: FontWeight.w500,
        ),
        selectedLabelTextStyle: const TextStyle(
          fontFamily: fuenteZonalia,
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: esquema.surface,
        margin: const EdgeInsets.symmetric(
          horizontal: Espacio.l,
          vertical: Espacio.s,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radios.l),
          side: BorderSide(
            color: esquema.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: esquema.surfaceContainerHighest.withValues(alpha: 0.4),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radios.m),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radios.m),
          borderSide: BorderSide(color: esquema.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radios.m),
          borderSide: BorderSide(color: esquema.primary, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: redondo,
          textStyle: const TextStyle(
            fontFamily: fuenteZonalia,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: redondo,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: redondo),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: esquema.secondary,
        foregroundColor: esquema.onSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radios.l),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radios.xl),
        ),
        side: BorderSide(color: esquema.outlineVariant),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radios.xl),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radios.xl)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radios.m),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: esquema.outlineVariant.withValues(alpha: 0.6),
      ),
      // Transición al abrir una pantalla interna: se desliza y aparece (fade/slide).
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
