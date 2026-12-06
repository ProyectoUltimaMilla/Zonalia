import 'package:flutter/material.dart';

import '../tema/tema_zonalia.dart';

/// Tarjeta base de la app: esquinas de 16, sombra suave y borde fino. Si tiene
/// [onTap], toda la tarjeta se puede tocar (con su efecto).
class TarjetaZonalia extends StatelessWidget {
  const TarjetaZonalia({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(Espacio.l),
    this.margin = EdgeInsets.zero,
    this.color,
    this.colorBorde,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? color;

  /// Borde de color (por ejemplo, el del estado). Null = borde gris fino.
  final Color? colorBorde;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final radio = BorderRadius.circular(Radios.l);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radio,
          boxShadow: Sombra.suave(tema.brightness),
        ),
        child: Material(
          color: color ?? tema.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radio,
            side: BorderSide(
              color:
                  colorBorde ??
                  tema.colorScheme.outlineVariant.withValues(alpha: 0.6),
              width: colorBorde == null ? 1 : 1.5,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}
