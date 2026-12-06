import 'package:flutter/material.dart';

import 'movimiento.dart';

/// Un número que cuenta desde 0 hasta su valor (los 4 números de Inicio). Si cambia
/// al actualizar, cuenta desde el anterior. Con "reducir movimiento" sale directo.
class NumeroAnimado extends StatelessWidget {
  const NumeroAnimado(
    this.valor, {
    super.key,
    this.style,
    this.duracion = const Duration(milliseconds: 900),
  });

  final int valor;
  final TextStyle? style;
  final Duration duracion;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      value: '$valor',
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: valor.toDouble()),
          duration: Movimiento.duracion(context, duracion),
          curve: Curves.easeOutCubic,
          builder: (context, actual, _) =>
              Text('${actual.round()}', style: style),
        ),
      ),
    );
  }
}
