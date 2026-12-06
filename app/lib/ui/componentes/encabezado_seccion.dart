import 'package:flutter/material.dart';

import '../tema/tema_zonalia.dart';

/// Título de un bloque dentro de una pantalla ("Nodos", "Avance por zona"), con
/// una línea opcional debajo y una acción a la derecha.
class EncabezadoSeccion extends StatelessWidget {
  const EncabezadoSeccion(
    this.titulo, {
    super.key,
    this.subtitulo,
    this.icono,
    this.accion,
  });

  final String titulo;
  final String? subtitulo;
  final IconData? icono;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Espacio.xl, bottom: Espacio.m),
      child: Row(
        children: [
          if (icono != null) ...[
            Icon(icono, size: 22, color: tema.colorScheme.primary),
            const SizedBox(width: Espacio.s),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(titulo, style: tema.textTheme.titleMedium),
                ),
                if (subtitulo != null)
                  Text(
                    subtitulo!,
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          ?accion,
        ],
      ),
    );
  }
}
