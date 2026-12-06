import 'package:flutter/material.dart';

import 'movimiento.dart';

/// Pulso suave (crece 4 % y regresa) para llamar la atención sobre el botón
/// principal, como "Confirmar entrega". Se apaga con "reducir movimiento".
class Pulso extends StatefulWidget {
  const Pulso({super.key, required this.child, this.activo = true});

  final Widget child;
  final bool activo;

  @override
  State<Pulso> createState() => _PulsoState();
}

class _PulsoState extends State<Pulso> with SingleTickerProviderStateMixin {
  late final AnimationController _control = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  void _decidir() {
    if (widget.activo && Movimiento.buclesEn(context)) {
      if (!_control.isAnimating) _control.repeat(reverse: true);
    } else {
      _control
        ..stop()
        ..value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _decidir();
  }

  @override
  void didUpdateWidget(Pulso anterior) {
    super.didUpdateWidget(anterior);
    _decidir();
  }

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: Tween(
      begin: 1.0,
      end: 1.04,
    ).animate(CurvedAnimation(parent: _control, curve: Curves.easeInOut)),
    child: widget.child,
  );
}
