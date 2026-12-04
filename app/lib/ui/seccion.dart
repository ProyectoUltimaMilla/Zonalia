import 'package:flutter/material.dart';

/// Una sección de la navegación principal.
class Seccion {
  const Seccion(
    this.titulo,
    this.icono,
    this.descripcion, {
    this.soloAdmin = false,
  });

  final String titulo;
  final IconData icono;
  final String descripcion;

  /// Solo el administrador la ve en la navegación (#38).
  final bool soloAdmin;
}

/// Secciones de la app. Cada una tendrá su pantalla en su issue
/// (#40 asignación, #38 usuarios, #42 manifiesto y reportes, #43 panel, #54 mapa).
const List<Seccion> secciones = [
  Seccion(
    'Inicio',
    Icons.home_outlined,
    'Entregas del día y estado de los nodos',
  ),
  Seccion('Paquetes', Icons.inventory_2_outlined, 'Asignar paquetes por zona'),
  Seccion(
    'Manifiesto',
    Icons.upload_file_outlined,
    'Importar el manifiesto del día',
  ),
  Seccion('Mapa', Icons.map_outlined, 'Dónde se entregó cada paquete'),
  Seccion('Reportes', Icons.bar_chart_outlined, 'Entregas y fallas por zona'),
  Seccion(
    'Usuarios',
    Icons.group_outlined,
    'Usuarios y repartidores',
    soloAdmin: true,
  ),
];

/// Las secciones que ve un rol: el supervisor no ve las de solo administrador.
List<Seccion> seccionesPara(String? rol) => [
  for (final s in secciones)
    if (!s.soloAdmin || rol == 'admin') s,
];
