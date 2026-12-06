import 'package:flutter/material.dart';

import '../animacion/movimiento.dart';
import '../tema/tema_zonalia.dart';

/// Brillo que recorre los esqueletos de carga (shimmer). Envuelve uno o varios
/// [Esqueleto]; todos brillan juntos.
class Brillo extends StatefulWidget {
  const Brillo({super.key, required this.child});

  final Widget child;

  @override
  State<Brillo> createState() => _BrilloState();
}

class _BrilloState extends State<Brillo> with SingleTickerProviderStateMixin {
  late final AnimationController _control = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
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
    final base = Theme.of(context).colorScheme.surfaceContainerHighest;
    final luz = Color.alphaBlend(Colors.white.withValues(alpha: 0.5), base);
    return Semantics(
      label: 'Cargando',
      child: AnimatedBuilder(
        animation: _control,
        child: widget.child,
        builder: (context, hijo) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) {
            final x = -1.5 + 3 * _control.value;
            return LinearGradient(
              begin: Alignment(x - 0.6, 0),
              end: Alignment(x + 0.6, 0),
              colors: [base, luz, base],
            ).createShader(rect);
          },
          child: hijo,
        ),
      ),
    );
  }
}

/// Bloque gris con esquinas redondas que ocupa el lugar de algo que está cargando.
class Esqueleto extends StatelessWidget {
  const Esqueleto({
    super.key,
    this.ancho = double.infinity,
    this.alto = 16,
    this.radio = Radios.s,
  });

  final double ancho;
  final double alto;
  final double radio;

  @override
  Widget build(BuildContext context) => Container(
    width: ancho,
    height: alto,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(radio),
    ),
  );
}

/// Lista de tarjetas esqueleto: lo que se ve mientras carga una lista.
class ListaEsqueleto extends StatelessWidget {
  const ListaEsqueleto({super.key, this.filas = 5, this.altoFila = 72});

  final int filas;
  final double altoFila;

  @override
  Widget build(BuildContext context) {
    return Brillo(
      child: ListView.separated(
        key: const Key('cargando_esqueleto'),
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(Espacio.l),
        itemCount: filas,
        separatorBuilder: (_, _) => const SizedBox(height: Espacio.m),
        itemBuilder: (_, _) => Row(
          children: [
            const Esqueleto(ancho: 44, alto: 44, radio: 22),
            const SizedBox(width: Espacio.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Esqueleto(alto: 14),
                  const SizedBox(height: Espacio.s),
                  Esqueleto(ancho: 160, alto: 12, radio: Radios.s),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
