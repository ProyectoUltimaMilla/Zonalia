import 'package:flutter/material.dart';

/// Las tres formas del logo.
enum VarianteLogo {
  /// Solo el repartidor: espacios chicos y casi cuadrados (pestaña del navegador,
  /// ícono de la app, riel lateral, barra del teléfono).
  mono,

  /// Solo las letras: franjas anchas y bajas, donde el repartidor quedaría tan chico
  /// que ya no se distingue.
  letras,

  /// Repartidor y letras: espacios amplios, como el inicio de sesión.
  completo,
}

/// Logo dinámico de Zonalia: si no se le dice qué variante usar, la elige según el
/// espacio que le toca (ver [elegirVariante]).
class LogoZonalia extends StatelessWidget {
  const LogoZonalia({
    super.key,
    this.variante,
    this.alto = 40,
    this.sobreColor = false,
  });

  /// null = la elige sola según el espacio.
  final VarianteLogo? variante;

  /// Alto que ocupa el logo si el espacio no lo limita.
  final double alto;

  /// true cuando va encima de un fondo de color (la barra azul): se usa la versión blanca.
  final bool sobreColor;

  /// Alto mínimo para que el repartidor se distinga junto a las letras.
  static const double altoMinimoCompleto = 120;

  /// A partir de esta proporción (ancho / alto) el espacio es una franja.
  static const double proporcionFranja = 3;

  /// Regla del logo dinámico.
  static VarianteLogo elegirVariante(double ancho, double alto) {
    if (alto >= altoMinimoCompleto && ancho >= alto * 0.9) {
      return VarianteLogo.completo;
    }
    if (ancho / alto >= proporcionFranja) return VarianteLogo.letras;
    return VarianteLogo.mono;
  }

  static String archivo(VarianteLogo variante, {required bool blanco}) {
    final nombre = switch (variante) {
      VarianteLogo.mono => 'mono',
      VarianteLogo.letras => 'letras',
      VarianteLogo.completo => 'completo',
    };
    return 'assets/marca/zonalia_$nombre${blanco ? '_blanco' : ''}.png';
  }

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final blanco = sobreColor || oscuro;
    return LayoutBuilder(
      builder: (context, espacio) {
        final altoReal = espacio.hasBoundedHeight
            ? alto.clamp(0, espacio.maxHeight).toDouble()
            : alto;
        final anchoReal = espacio.hasBoundedWidth ? espacio.maxWidth : altoReal;
        final elegida = variante ?? elegirVariante(anchoReal, altoReal);
        return Semantics(
          label: 'Zonalia',
          image: true,
          child: Image.asset(
            archivo(elegida, blanco: blanco),
            key: Key('logo_${elegida.name}'),
            height: altoReal,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
        );
      },
    );
  }
}
