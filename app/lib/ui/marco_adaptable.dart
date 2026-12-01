import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado/sesion.dart';
import 'boton_cerrar_sesion.dart';
import 'pantallas/pantalla_asignacion.dart';
import 'pantallas/pantalla_importar.dart';
import 'pantallas/pantalla_panel.dart';
import 'pantallas/pantalla_reportes.dart';
import 'pantallas/pantalla_seccion.dart';
import 'pantallas/pantalla_usuarios.dart';
import 'seccion.dart';

/// Ancho a partir del cual se usa el riel lateral (tabletas, escritorio y web).
const double anchoRiel = 600;

/// Marco de la app: navegación inferior en teléfono y riel lateral en pantallas anchas.
class MarcoAdaptable extends StatefulWidget {
  const MarcoAdaptable({super.key});

  @override
  State<MarcoAdaptable> createState() => _MarcoAdaptableState();
}

class _MarcoAdaptableState extends State<MarcoAdaptable> {
  int _indice = 0;

  void _cambiar(int indice) {
    setState(() => _indice = indice);
  }

  @override
  Widget build(BuildContext context) {
    final rol = context.watch<Sesion>().rol;
    final visibles = seccionesPara(rol);
    final seccion = visibles[_indice.clamp(0, visibles.length - 1)];
    final Widget contenido = switch (seccion.titulo) {
      'Inicio' => const PantallaPanel(),
      'Paquetes' => const PantallaAsignacion(),
      'Manifiesto' => const PantallaImportar(),
      'Reportes' => const PantallaReportes(),
      'Usuarios' => const PantallaUsuarios(),
      _ => PantallaSeccion(seccion: seccion),
    };
    final ancho = MediaQuery.sizeOf(context).width;

    if (ancho < anchoRiel) {
      return Scaffold(
        appBar: AppBar(
          title: Text(seccion.titulo),
          actions: const [BotonCerrarSesion()],
        ),
        body: contenido,
        bottomNavigationBar: NavigationBar(
          selectedIndex: visibles.indexOf(seccion),
          onDestinationSelected: _cambiar,
          destinations: [
            for (final s in visibles)
              NavigationDestination(icon: Icon(s.icono), label: s.titulo),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(seccion.titulo),
        actions: const [BotonCerrarSesion()],
      ),
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: visibles.indexOf(seccion),
            onDestinationSelected: _cambiar,
            labelType: NavigationRailLabelType.all,
            scrollable: rol == 'admin',
            destinations: [
              for (final s in visibles)
                NavigationRailDestination(
                  icon: Icon(s.icono),
                  label: Text(s.titulo),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: contenido),
        ],
      ),
    );
  }
}
