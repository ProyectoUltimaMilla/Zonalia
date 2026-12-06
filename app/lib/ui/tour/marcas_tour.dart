import 'package:flutter/widgets.dart';

/// Marcas del tutorial (versión 1.2): una GlobalKey por cada botón real que el tour
/// señala (coach marks). Cada pantalla envuelve su botón en [MarcaTour] con el id de
/// aquí; el tour busca esa llave, oscurece lo demás y lo ilumina.
///
/// También lleva qué sección está abierta ([seccionActual], la pone el marco) y la
/// sección que el tour pide abrir ([seccionPedida], el marco la escucha y cambia).
abstract final class MarcasTour {
  static final Map<String, GlobalKey> _llaves = {};

  /// La llave de un id (siempre la misma para el mismo id).
  static GlobalKey de(String id) =>
      _llaves.putIfAbsent(id, () => GlobalKey(debugLabel: 'tour:$id'));

  /// El id ya está dibujado en pantalla.
  static bool visible(String id) => _llaves[id]?.currentContext != null;

  /// Título de la sección abierta en el marco ("Inicio", "Paquetes"...).
  static final ValueNotifier<String> seccionActual = ValueNotifier('Inicio');

  /// Sección que el tour quiere abrir; el marco la abre y la regresa a null.
  static final ValueNotifier<String?> seccionPedida = ValueNotifier(null);

  /// El tour sale solo la primera vez que alguien entra. Las pruebas lo apagan
  /// (test/flutter_test_config.dart) para que no tape las pantallas que prueban.
  static bool primeraVezAutomatica = true;

  /// Id del botón del menú de una sección (barra inferior o riel lateral).
  static String menu(String seccion) => 'menu_$seccion';

  // Barra superior y menú
  static const ayuda = 'ayuda';
  static const cerrarSesion = 'cerrar_sesion';
  static const menuMas = 'menu_Más';

  // Login
  static const loginAyuda = 'login_ayuda';

  // Inicio
  static const inicioNumeros = 'inicio_numeros';
  static const inicioNodos = 'inicio_nodos';
  static const inicioZonas = 'inicio_zonas';
  static const inicioImportar = 'inicio_importar';

  // Paquetes
  static const paquetesZonas = 'paquetes_zonas';
  static const paquetesLista = 'paquetes_lista';
  static const paquetesRepartidor = 'paquetes_repartidor';
  static const paquetesAsignar = 'paquetes_asignar';

  // Manifiesto
  static const manifiestoElegir = 'manifiesto_elegir';

  // Mapa
  static const mapaCalendario = 'mapa_calendario';
  static const mapaZona = 'mapa_zona';
  static const mapaMarcadores = 'mapa_marcadores';
  static const mapaLeyenda = 'mapa_leyenda';
  static const mapaControles = 'mapa_controles';

  // Reportes
  static const reportesGraficas = 'reportes_graficas';

  // Usuarios
  static const usuariosBuscar = 'usuarios_buscar';
  static const usuariosFiltro = 'usuarios_filtro';
  static const usuariosNuevo = 'usuarios_nuevo';

  // Demo de fallas
  static const demoEscenarios = 'demo_escenarios';

  // Repartidor
  static const repLista = 'rep_lista';
  static const repIniciar = 'rep_iniciar';
  static const repConfirmar = 'rep_confirmar';
  static const repPendientes = 'rep_pendientes';
  static const repMapa = 'rep_mapa';
  static const repActualizar = 'rep_actualizar';
}

/// Marca un widget para que el tour lo pueda señalar. No cambia cómo se ve.
class MarcaTour extends StatelessWidget {
  const MarcaTour(this.id, {super.key, required this.child});

  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      KeyedSubtree(key: MarcasTour.de(id), child: child);
}
