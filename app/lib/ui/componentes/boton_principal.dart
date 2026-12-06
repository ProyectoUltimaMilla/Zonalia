import 'package:flutter/material.dart';

import '../animacion/movimiento.dart';
import '../tema/tema_zonalia.dart';

/// Botón principal de una pantalla (Entrar, Asignar, Enviar). Mientras [cargando],
/// el texto cambia por tres puntos que saltan y el botón no se puede tocar.
class BotonPrincipal extends StatelessWidget {
  const BotonPrincipal({
    super.key,
    required this.texto,
    required this.onPressed,
    this.icono,
    this.cargando = false,
    this.color,
  });

  final String texto;
  final VoidCallback? onPressed;
  final IconData? icono;
  final bool cargando;

  /// Color de fondo (por ejemplo, verde para confirmar). Null = azul de marca.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final contenido = cargando
        ? const PuntosDeCarga(key: ValueKey('cargando'))
        : Row(
            key: const ValueKey('texto'),
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icono != null) ...[
                Icon(icono, size: 20),
                const SizedBox(width: Espacio.s),
              ],
              Flexible(child: Text(texto, overflow: TextOverflow.ellipsis)),
            ],
          );
    return FilledButton(
      onPressed: cargando ? null : onPressed,
      style: color == null
          ? null
          : FilledButton.styleFrom(
              backgroundColor: color,
              foregroundColor: PaletaZonalia.textoSobre(color!),
            ),
      child: AnimatedSwitcher(
        duration: Movimiento.duracion(context, Duracion.corta),
        child: contenido,
      ),
    );
  }
}

/// Tres puntos que saltan uno tras otro: "estoy trabajando". Reemplaza al círculo
/// de carga dentro de los botones.
class PuntosDeCarga extends StatefulWidget {
  const PuntosDeCarga({super.key, this.color});

  final Color? color;

  @override
  State<PuntosDeCarga> createState() => _PuntosDeCargaState();
}

class _PuntosDeCargaState extends State<PuntosDeCarga>
    with SingleTickerProviderStateMixin {
  late final AnimationController _control = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Movimiento.buclesEn(context)) _control.repeat();
  }

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color =
        widget.color ??
        DefaultTextStyle.of(context).style.color ??
        Theme.of(context).colorScheme.onPrimary;
    return Semantics(
      label: 'Cargando',
      child: SizedBox(
        height: 20,
        child: AnimatedBuilder(
          animation: _control,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                Transform.translate(
                  offset: Offset(0, -5 * _salto(_control.value, i)),
                  child: Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Cada punto salta en su tercio del ciclo.
  static double _salto(double t, int i) {
    final fase = (t - i * 0.18) % 1;
    return fase < 0.4
        ? Curves.easeOut.transform(1 - (fase - 0.2).abs() / 0.2)
        : 0;
  }
}
