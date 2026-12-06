import 'package:flutter/material.dart';

import '../tema/tema_zonalia.dart';

/// Aviso de error en lenguaje normal, con botón Reintentar si se puede.
class AvisoError extends StatelessWidget {
  const AvisoError(
    this.mensaje, {
    super.key,
    this.onReintentar,
    this.icono = Icons.wifi_off_rounded,
  });

  final String mensaje;
  final VoidCallback? onReintentar;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(Espacio.l),
        decoration: BoxDecoration(
          color: esquema.errorContainer,
          borderRadius: BorderRadius.circular(Radios.l),
        ),
        child: Row(
          children: [
            Icon(icono, color: esquema.onErrorContainer),
            const SizedBox(width: Espacio.m),
            Expanded(
              child: Text(
                mensaje,
                style: TextStyle(color: esquema.onErrorContainer),
              ),
            ),
            if (onReintentar != null) ...[
              const SizedBox(width: Espacio.s),
              TextButton.icon(
                onPressed: onReintentar,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
                style: TextButton.styleFrom(
                  foregroundColor: esquema.onErrorContainer,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
