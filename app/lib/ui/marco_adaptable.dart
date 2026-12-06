import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado/sesion.dart';
import 'animacion/animacion.dart';
import 'boton_cerrar_sesion.dart';
import 'marca/logo_zonalia.dart';
import 'pantallas/pantalla_asignacion.dart';
import 'pantallas/pantalla_demo_fallas.dart';
import 'pantallas/pantalla_importar.dart';
import 'pantallas/pantalla_mapa.dart';
import 'pantallas/pantalla_panel.dart';
import 'pantallas/pantalla_reportes.dart';
import 'pantallas/pantalla_seccion.dart';
import 'pantallas/pantalla_usuarios.dart';
import 'seccion.dart';
import 'tema/tema_zonalia.dart';
import 'tour/marcas_tour.dart';
import 'tour/tour_guiado.dart';

/// Ancho a partir del cual se usa el riel lateral (tabletas, escritorio y web).
const double anchoRiel = 600;

/// A partir de este ancho el menú lateral se abre con los nombres junto a los íconos.
const double anchoMenuAbierto = 1200;

/// Marco de la app: navegación inferior en teléfono y menú lateral en pantallas
/// anchas. Versión 1.2: menú lateral sobre el degradado de marca, cambio de sección
/// con fade/slide, "Más" en el teléfono cuando no caben las secciones y marcas para
/// que el tutorial señale cada botón del menú.
class MarcoAdaptable extends StatefulWidget {
  const MarcoAdaptable({super.key});

  @override
  State<MarcoAdaptable> createState() => _MarcoAdaptableState();
}

class _MarcoAdaptableState extends State<MarcoAdaptable> {
  int _indice = 0;
  List<Seccion> _visibles = const [];

  @override
  void initState() {
    super.initState();
    MarcasTour.seccionActual.value = 'Inicio';
    MarcasTour.seccionPedida.addListener(_abrirPedida);
  }

  @override
  void dispose() {
    MarcasTour.seccionPedida.removeListener(_abrirPedida);
    super.dispose();
  }

  void _cambiar(int indice) {
    setState(() => _indice = indice);
    MarcasTour.seccionActual.value = _visibles[indice].titulo;
  }

  /// El tutorial pidió abrir una sección (para señalar un botón que está ahí).
  void _abrirPedida() {
    final titulo = MarcasTour.seccionPedida.value;
    if (titulo == null) return;
    final i = _visibles.indexWhere((s) => s.titulo == titulo);
    if (i >= 0 && i != _indice) _cambiar(i);
    MarcasTour.seccionPedida.value = null;
  }

  Widget _pantalla(Seccion seccion) => switch (seccion.titulo) {
    'Inicio' => const PantallaPanel(),
    'Paquetes' => const PantallaAsignacion(),
    'Manifiesto' => const PantallaImportar(),
    'Mapa' => const PantallaMapa(),
    'Reportes' => const PantallaReportes(),
    'Usuarios' => const PantallaUsuarios(),
    'Demo de fallas' => const PantallaDemoFallas(),
    _ => PantallaSeccion(seccion: seccion),
  };

  @override
  Widget build(BuildContext context) {
    final rol = context.watch<Sesion>().rol;
    final ancho = MediaQuery.sizeOf(context).width;
    _visibles = seccionesPara(rol, escritorio: ancho >= anchoRiel);
    _indice = _indice.clamp(0, _visibles.length - 1);
    final seccion = _visibles[_indice];

    // Cambio de sección: la nueva aparece y sube un poco (fade/slide).
    final contenido = AnimatedSwitcher(
      duration: Movimiento.duracion(context, Duracion.media),
      switchInCurve: Duracion.curva,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (hijo, animacion) => FadeTransition(
        opacity: animacion,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.02),
            end: Offset.zero,
          ).animate(animacion),
          child: hijo,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey(seccion.titulo),
        child: _pantalla(seccion),
      ),
    );

    final acciones = [BotonTutorial(rol: rol), const BotonCerrarSesion()];

    if (ancho < anchoRiel) {
      return Scaffold(
        appBar: AppBar(
          // Espacio chico y cuadrado: el logo dinámico pone solo el repartidor.
          leading: const Padding(
            padding: EdgeInsets.all(10),
            child: LogoZonalia(alto: 36, sobreColor: true),
          ),
          title: Text(seccion.titulo),
          actions: acciones,
        ),
        body: contenido,
        bottomNavigationBar: _BarraInferior(
          secciones: _visibles,
          actual: _indice,
          onCambiar: _cambiar,
        ),
      );
    }

    final abierto = ancho >= anchoMenuAbierto;
    return Scaffold(
      body: Row(
        children: [
          _MenuLateral(
            secciones: _visibles,
            actual: _indice,
            abierto: abierto,
            desplazable: rol == 'admin',
            onCambiar: _cambiar,
          ),
          Expanded(
            child: Scaffold(
              appBar: AppBar(
                title: Text(seccion.titulo),
                automaticallyImplyLeading: false,
                actions: acciones,
              ),
              body: contenido,
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra inferior del teléfono. Si hay más de [maximoBarraInferior] secciones, las
/// últimas van en "Más" (una hoja que sube desde abajo).
class _BarraInferior extends StatelessWidget {
  const _BarraInferior({
    required this.secciones,
    required this.actual,
    required this.onCambiar,
  });

  final List<Seccion> secciones;
  final int actual;
  final ValueChanged<int> onCambiar;

  @override
  Widget build(BuildContext context) {
    final conMas = secciones.length > maximoBarraInferior;
    final enBarra = conMas
        ? secciones.sublist(0, maximoBarraInferior - 1)
        : secciones;
    final enMas = conMas
        ? secciones.sublist(maximoBarraInferior - 1)
        : <Seccion>[];
    final seleccion = actual < enBarra.length ? actual : enBarra.length;

    Future<void> abrirMas() async {
      final elegida = await showModalBottomSheet<int>(
        context: context,
        showDragHandle: true,
        builder: (contexto) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final s in enMas)
                MarcaTour(
                  MarcasTour.menu(s.titulo),
                  child: ListTile(
                    leading: Icon(s.icono),
                    title: Text(s.titulo),
                    subtitle: Text(s.descripcion),
                    selected: secciones.indexOf(s) == actual,
                    onTap: () =>
                        Navigator.of(contexto).pop(secciones.indexOf(s)),
                  ),
                ),
              const SizedBox(height: Espacio.s),
            ],
          ),
        ),
      );
      if (elegida != null) onCambiar(elegida);
    }

    return NavigationBar(
      selectedIndex: seleccion,
      onDestinationSelected: (i) =>
          i < enBarra.length ? onCambiar(i) : abrirMas(),
      destinations: [
        for (final s in enBarra)
          NavigationDestination(
            icon: MarcaTour(MarcasTour.menu(s.titulo), child: Icon(s.icono)),
            label: s.titulo,
          ),
        if (conMas)
          const NavigationDestination(
            icon: MarcaTour(
              MarcasTour.menuMas,
              child: Icon(Icons.more_horiz_rounded),
            ),
            label: 'Más',
          ),
      ],
    );
  }
}

/// Menú lateral de escritorio y web sobre el degradado azul de marca (color shift).
class _MenuLateral extends StatelessWidget {
  const _MenuLateral({
    required this.secciones,
    required this.actual,
    required this.abierto,
    required this.desplazable,
    required this.onCambiar,
  });

  final List<Seccion> secciones;
  final int actual;
  final bool abierto;
  final bool desplazable;
  final ValueChanged<int> onCambiar;

  @override
  Widget build(BuildContext context) {
    return DegradadoVivo(
      key: const Key('menu_lateral'),
      child: SafeArea(
        child: NavigationRail(
          selectedIndex: actual,
          onDestinationSelected: onCambiar,
          extended: abierto,
          minExtendedWidth: 220,
          labelType: abierto
              ? NavigationRailLabelType.none
              : NavigationRailLabelType.all,
          scrollable: desplazable,
          leading: Padding(
            padding: const EdgeInsets.symmetric(vertical: Espacio.l),
            child: abierto
                // Franja ancha y baja: el logo dinámico pone solo las letras.
                ? const SizedBox(
                    width: 160,
                    height: 32,
                    child: LogoZonalia(alto: 32, sobreColor: true),
                  )
                : const SizedBox(
                    width: 48,
                    height: 48,
                    child: LogoZonalia(alto: 48, sobreColor: true),
                  ),
          ),
          destinations: [
            for (final s in secciones)
              NavigationRailDestination(
                icon: MarcaTour(
                  MarcasTour.menu(s.titulo),
                  child: Icon(s.icono),
                ),
                label: Text(s.titulo),
              ),
          ],
        ),
      ),
    );
  }
}
