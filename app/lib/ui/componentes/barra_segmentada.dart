import 'package:flutter/material.dart';

import '../animacion/movimiento.dart';
import '../tema/tema_zonalia.dart';

/// Barra de avance partida por estado (entregados, en ruta, fallidos, por asignar),
/// cada parte con su color fijo. Al aparecer se llena de izquierda a derecha.
class BarraSegmentada extends StatelessWidget {
  const BarraSegmentada({super.key, required this.partes, this.alto = 10});

  /// (cantidad, color) de cada parte, en orden.
  final List<(int, Color)> partes;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final total = partes.fold(0, (s, p) => s + p.$1);
    final fondo = Theme.of(context).colorScheme.surfaceContainerHighest;
    return ClipRRect(
      borderRadius: BorderRadius.circular(alto),
      child: SizedBox(
        height: alto,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Movimiento.duracion(
            context,
            const Duration(milliseconds: 700),
          ),
          curve: Duracion.curva,
          builder: (context, llenado, _) => ColoredBox(
            color: fondo,
            child: total == 0
                ? const SizedBox.expand()
                : FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: llenado,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (cantidad, color) in partes)
                          if (cantidad > 0)
                            Expanded(
                              flex: cantidad,
                              child: ColoredBox(
                                color: color,
                                child: const SizedBox.expand(),
                              ),
                            ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
