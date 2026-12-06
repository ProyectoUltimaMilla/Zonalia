import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado/sesion.dart';
import 'boton_cerrar_sesion.dart';
import 'pantallas/pantalla_asignacion.dart';
import 'marca/logo_zonalia.dart';
import 'pantallas/pantalla_importar.dart';
import 'pantallas/pantalla_mapa.dart';
import 'pantallas/pantalla_demo_fallas.dart';
import 'pantallas/pantalla_panel.dart';
import 'pantallas/pantalla_reportes.dart';
import 'pantallas/pantalla_seccion.dart';
import 'pantallas/pantalla_usuarios.dart';
import 'seccion.dart';
import 'tour/tour_guiado.dart';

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
    final visibles = seccionesPara(
      rol,
      escritorio: MediaQuery.sizeOf(context).width >= anchoRiel,
    );
    final seccion = visibles[_indice.clamp(0, visibles.length - 1)];
    final Widget contenido = switch (seccion.titulo) {
      'Inicio' => const PantallaPanel(),
      'Paquetes' => const PantallaAsignacion(),
      'Manifiesto' => const PantallaImportar(),
      'Mapa' => const PantallaMapa(),
      'Reportes' => const PantallaReportes(),
      'Usuarios' => const PantallaUsuarios(),
      'Demo de fallas' => const PantallaDemoFallas(),
      _ => PantallaSeccion(seccion: seccion),
    };
    final ancho = MediaQuery.sizeOf(context).width;

    if (ancho < anchoRiel) {
      return Scaffold(
        appBar: AppBar(
          // Espacio chico y cuadrado: el logo dinámico pone solo el repartidor.
          leading: const Padding(
            padding: EdgeInsets.all(10),
            child: LogoZonalia(alto: 36, sobreColor: true),
          ),
          title: Text(seccion.titulo),
          actions: [
            BotonTutorial(rol: rol),
            const BotonCerrarSesion(),
          ],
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
        // Franja ancha y baja: el logo dinámico pone solo las letras.
        leadingWidth: 160,
        leading: const Padding(
          padding: EdgeInsets.fromLTRB(16, 18, 8, 18),
          child: LogoZonalia(alto: 20, sobreColor: true),
        ),
        title: Text(seccion.titulo),
        actions: [
          BotonTutorial(rol: rol),
          const BotonCerrarSesion(),
        ],
      ),
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: visibles.indexOf(seccion),
            onDestinationSelected: _cambiar,
            labelType: NavigationRailLabelType.all,
            leading: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: SizedBox(
                width: 48,
                height: 48,
                child: LogoZonalia(alto: 48),
              ),
            ),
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
