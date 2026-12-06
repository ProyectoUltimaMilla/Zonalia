import 'package:flutter/material.dart';

import '../tema/tema_zonalia.dart';
import 'movimiento.dart';

/// Entrada escalonada: el hijo aparece y sube un poco. El [indice] retrasa cada
/// elemento de una lista unos 60 ms más que el anterior (tarjetas de Inicio, Mis
/// entregas). No usa temporizadores: el retraso es parte de la misma animación.
class Aparecer extends StatefulWidget {
  const Aparecer({
    super.key,
    required this.child,
    this.indice = 0,
    this.desde = const Offset(0, 0.06),
  });

  final Widget child;
  final int indice;

  /// De dónde viene, en fracciones de su propio tamaño.
  final Offset desde;

  @override
  State<Aparecer> createState() => _AparecerState();
}

class _AparecerState extends State<Aparecer>
    with SingleTickerProviderStateMixin {
  static const _paso = 60;
  late final int _retraso = widget.indice.clamp(0, 8) * _paso;
  late final AnimationController _control = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: Duracion.media.inMilliseconds + _retraso),
  );
  late final Animation<double> _avance = CurvedAnimation(
    parent: _control,
    curve: Interval(
      _retraso / _control.duration!.inMilliseconds,
      1,
      curve: Duracion.curva,
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Movimiento.reducido(context)) {
      _control.value = 1;
    } else if (_control.isDismissed) {
      _control.forward();
    }
  }

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _avance,
      child: SlideTransition(
        position: Tween(begin: widget.desde, end: Offset.zero).animate(_avance),
        child: widget.child,
      ),
    );
  }
}
