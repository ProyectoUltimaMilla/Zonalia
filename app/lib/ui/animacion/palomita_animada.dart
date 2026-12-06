import 'package:flutter/material.dart';

import '../tema/tema_zonalia.dart';
import 'movimiento.dart';

/// Círculo verde que rebota y una palomita que se dibuja: "Entrega confirmada".
class PalomitaAnimada extends StatefulWidget {
  const PalomitaAnimada({
    super.key,
    this.tamano = 120,
    this.color = PaletaZonalia.entregado,
  });

  final double tamano;
  final Color color;

  @override
  State<PalomitaAnimada> createState() => _PalomitaAnimadaState();
}

class _PalomitaAnimadaState extends State<PalomitaAnimada>
    with SingleTickerProviderStateMixin {
  late final AnimationController _control = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final Animation<double> _rebote = CurvedAnimation(
    parent: _control,
    curve: const Interval(0, 0.6, curve: Curves.elasticOut),
  );
  late final Animation<double> _trazo = CurvedAnimation(
    parent: _control,
    curve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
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
    return Semantics(
      label: 'Entrega confirmada',
      image: true,
      child: AnimatedBuilder(
        animation: _control,
        builder: (context, _) => Transform.scale(
          scale: _rebote.value,
          child: Container(
            width: widget.tamano,
            height: widget.tamano,
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: widget.color.withValues(alpha: 0.4),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: CustomPaint(painter: _Palomita(_trazo.value)),
          ),
        ),
      ),
    );
  }
}

/// Dibuja la palomita hasta [avance] (0 a 1) de su largo.
class _Palomita extends CustomPainter {
  _Palomita(this.avance);

  final double avance;

  @override
  void paint(Canvas canvas, Size size) {
    if (avance <= 0) return;
    final trazo = Path()
      ..moveTo(size.width * 0.28, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.67)
      ..lineTo(size.width * 0.73, size.height * 0.36);
    final pincel = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.08
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final parte in trazo.computeMetrics()) {
      canvas.drawPath(parte.extractPath(0, parte.length * avance), pincel);
    }
  }

  @override
  bool shouldRepaint(_Palomita anterior) => anterior.avance != avance;
}
