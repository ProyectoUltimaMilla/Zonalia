import 'package:flutter/material.dart';

import '../core/modelos/parada.dart';
import 'tema/tema_zonalia.dart';

/// Etiqueta con el estado de un paquete, siempre con su color fijo (verde entregado,
/// ámbar en ruta, rojo fallido, gris por asignar). La usan Mis entregas, el detalle de
/// la parada y las listas de paquetes.
class EtiquetaEstado extends StatelessWidget {
  const EtiquetaEstado(this.estado, {super.key});

  final String estado;

  @override
  Widget build(BuildContext context) {
    final color = PaletaZonalia.deEstado(estado);
    return Semantics(
      label: 'Estado: ${textoEstado(estado)}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          textoEstado(estado),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: PaletaZonalia.textoSobre(color),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
