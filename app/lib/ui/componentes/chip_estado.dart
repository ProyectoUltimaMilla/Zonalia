import 'package:flutter/material.dart';

import '../tema/tema_zonalia.dart';

/// Chip con el ícono y el color fijo de un estado (entregado, en ruta, fallido, por
/// asignar). Versión clara (fondo suave) para listas compactas; la etiqueta de color
/// lleno sigue siendo EtiquetaEstado.
class ChipEstado extends StatelessWidget {
  const ChipEstado({super.key, required this.estado, required this.texto});

  final String estado;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final color = PaletaZonalia.deEstado(estado);
    return Semantics(
      label: 'Estado: $texto',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: Espacio.m,
          vertical: Espacio.xs + 2,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(Radios.xl),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(PaletaZonalia.iconoDeEstado(estado), size: 16, color: color),
            const SizedBox(width: Espacio.xs + 2),
            Text(
              texto,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: estado == 'en_ruta' ? const Color(0xFF8A5A00) : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
