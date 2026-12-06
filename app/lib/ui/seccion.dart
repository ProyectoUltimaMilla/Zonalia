import 'package:flutter/material.dart';

/// Una sección de la navegación principal.
class Seccion {
  const Seccion(
    this.titulo,
    this.icono,
    this.descripcion, {
    this.soloAdmin = false,
    this.soloEscritorio = false,
  });

  final String titulo;
  final IconData icono;
  final String descripcion;

  /// Solo el administrador la ve en la navegación (#38).
  final bool soloAdmin;

  /// Solo en pantallas anchas (escritorio y web), donde se hace la presentación.
  final bool soloEscritorio;
}

/// En el teléfono caben 5 botones en la barra inferior sin partir las etiquetas
/// ("Paquet/es"). Si un rol tiene más, los últimos van en "Más".
const int maximoBarraInferior = 5;

/// Secciones de la app. Cada una tendrá su pantalla en su issue
/// (#40 asignación, #38 usuarios, #42 manifiesto y reportes, #43 panel, #54 mapa).
const List<Seccion> secciones = [
  Seccion(
    'Inicio',
    Icons.space_dashboard_rounded,
    'Entregas del día y estado de los nodos',
  ),
  Seccion('Paquetes', Icons.inventory_2_rounded, 'Asignar paquetes por zona'),
  Seccion(
    'Manifiesto',
    Icons.upload_file_rounded,
    'Importar el manifiesto del día',
  ),
  Seccion('Mapa', Icons.map_rounded, 'Dónde se entregó cada paquete'),
  Seccion('Reportes', Icons.insert_chart_rounded, 'Entregas y fallas por zona'),
  Seccion(
    'Usuarios',
    Icons.group_rounded,
    'Usuarios y repartidores',
    soloAdmin: true,
  ),
  // Botones para tirar nodos en la presentación (#140). La API los apaga por omisión.
  Seccion(
    'Demo de fallas',
    Icons.bolt_rounded,
    'Simular caídas de nodos en la presentación',
    soloAdmin: true,
    soloEscritorio: true,
  ),
];

/// Las secciones que ve un rol: el supervisor no ve las de solo administrador, y en el
/// teléfono no salen las de solo escritorio.
List<Seccion> seccionesPara(String? rol, {bool escritorio = true}) => [
  for (final s in secciones)
    if ((!s.soloAdmin || rol == 'admin') && (!s.soloEscritorio || escritorio))
      s,
];
