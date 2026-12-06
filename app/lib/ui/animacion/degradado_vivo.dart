import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tema/tema_zonalia.dart';
import 'movimiento.dart';

/// Fondo de marca con "color shift": un degradado que se desplaza lento entre los
/// colores de [colores] (azules y violeta de Zonalia por omisión) en un ciclo de
/// [ciclo]. Lo usan el encabezado de Inicio, la tarjeta "Siguiente parada", el menú
/// lateral de escritorio y, en verdes, la pantalla de entrega confirmada.
///
/// Con "reducir movimiento" (o en las pruebas) queda quieto, con el mismo degradado.
class DegradadoVivo extends StatefulWidget {
  const DegradadoVivo({
    super.key,
    required this.child,
    this.colores = PaletaZonalia.degradadoMarca,
    this.ciclo = const Duration(seconds: 9),
    this.borderRadius,
  });

  final Widget child;
  final List<Color> colores;
  final Duration ciclo;
  final BorderRadius? borderRadius;

  @override
  State<DegradadoVivo> createState() => _DegradadoVivoState();
}

class _DegradadoVivoState extends State<DegradadoVivo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reloj = AnimationController(
    vsync: this,
    duration: widget.ciclo,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Movimiento.buclesEn(context)) {
      if (!_reloj.isAnimating) _reloj.repeat();
    } else {
      _reloj.stop();
    }
  }

  @override
  void dispose() {
    _reloj.dispose();
    super.dispose();
  }

  /// Degradado en el momento t (0 a 1): las puntas giran y los colores se recorren.
  LinearGradient _degradado(double t) {
    final angulo = 2 * math.pi * t;
    final inicio = Alignment(math.cos(angulo), math.sin(angulo) * 0.6);
    final n = widget.colores.length;
    Color color(double fase) {
      final x = ((t + fase) % 1) * n;
      final i = x.floor() % n;
      return Color.lerp(
        widget.colores[i],
        widget.colores[(i + 1) % n],
        x - x.floor(),
      )!;
    }

    return LinearGradient(
      begin: inicio,
      end: -inicio,
      colors: [color(0), color(1 / 3), color(2 / 3)],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _reloj,
      child: widget.child,
      builder: (context, hijo) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: _degradado(_reloj.value),
          borderRadius: widget.borderRadius,
        ),
        child: hijo,
      ),
    );
  }
}
