import 'package:flutter/material.dart';

import '../animacion/aparecer.dart';
import '../tema/tema_zonalia.dart';

/// Lo que se ve cuando no hay nada que mostrar: ícono grande, qué pasa y una acción
/// clara para salir de ahí.
class EstadoVacio extends StatelessWidget {
  const EstadoVacio({
    super.key,
    required this.icono,
    required this.titulo,
    required this.texto,
    this.accion,
  });

  final IconData icono;
  final String titulo;
  final String texto;

  /// Botón de la acción (por ejemplo, "Importar manifiesto"). Opcional.
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Aparecer(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(Espacio.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: tema.colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icono,
                    size: 48,
                    color: tema.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: Espacio.l),
                Text(
                  titulo,
                  style: tema.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Espacio.s),
                Text(
                  texto,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (accion != null) ...[
                  const SizedBox(height: Espacio.xl),
                  accion!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
