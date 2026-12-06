import 'package:flutter/material.dart';

import 'package:provider/provider.dart';

import '../../estado/sesion.dart';
import '../tema/tema_zonalia.dart';
import 'ayuda_pantalla.dart';
import 'coach_marks.dart';
import 'marcas_tour.dart';
import 'primera_vez.dart';

/// Una cosa concreta que se puede hacer dentro de una parte de la app.
class DetalleTour {
  const DetalleTour(this.icono, this.texto);

  final IconData icono;
  final String texto;
}

/// Un paso del tour: qué es una parte de la app, dónde está y qué se hace ahí.
class PasoTour {
  const PasoTour(
    this.icono,
    this.titulo,
    this.texto, {
    this.color = PaletaZonalia.azul,
    this.donde,
    this.detalles = const [],
    this.marcas = const [],
    this.seccion,
  });

  final IconData icono;
  final String titulo;
  final String texto;

  /// Color del círculo del ícono: el de la sección o el del estado que explica.
  final Color color;

  /// Cómo llegar ahí ("Barra lateral → Paquetes"). Null en los pasos generales.
  final String? donde;

  /// Las subfunciones de esa parte, una por renglón con su ícono.
  final List<DetalleTour> detalles;

  /// Botones reales que señala el coach mark (ids de [MarcasTour]); se usa el
  /// primero que esté en pantalla. Vacío = burbuja al centro.
  final List<String> marcas;

  /// Sección del menú donde está ese botón; el tour la abre antes de señalarlo.
  final String? seccion;
}

// Pasos que comparten el administrador y el supervisor ---------------------------

const _bienvenidaOficina = PasoTour(
  Icons.waving_hand_rounded,
  'Bienvenido a Zonalia',
  'Desde aquí se organiza el reparto del día en las 5 zonas de Aguascalientes: '
      'Centro, Norte, Oriente, Sur y Poniente.',
  detalles: [
    DetalleTour(
      Icons.devices_rounded,
      'La misma cuenta sirve en Windows, en la web (/app/) y en Android.',
    ),
    DetalleTour(
      Icons.timer_rounded,
      'La sesión dura 8 horas y se guarda cifrada en el equipo.',
    ),
    DetalleTour(
      Icons.help_outline_rounded,
      'Este tutorial se abre cuando quieras con el botón ? de arriba.',
    ),
  ],
  marcas: [MarcasTour.ayuda],
);

const _navegacion = PasoTour(
  Icons.explore_rounded,
  'Cómo moverte',
  'Las secciones están siempre a la vista; solo ves las que tu rol puede usar.',
  donde: 'Riel lateral en escritorio y web · barra inferior en el teléfono',
  detalles: [
    DetalleTour(
      Icons.view_sidebar_rounded,
      'En pantallas anchas, el riel de la izquierda con el logo arriba.',
    ),
    DetalleTour(
      Icons.smartphone_rounded,
      'En el teléfono, la barra de abajo. Demo de fallas solo sale en '
      'escritorio.',
    ),
    DetalleTour(
      Icons.logout,
      'El botón de la puerta (arriba a la derecha) cierra tu sesión.',
    ),
  ],
  marcas: ['menu_Inicio'],
);

const _inicio = PasoTour(
  Icons.home_rounded,
  'Inicio',
  'El resumen del día. Se actualiza solo; arriba dice a qué hora fue la última '
      'vez.',
  donde: 'Inicio',
  detalles: [
    DetalleTour(
      Icons.looks_4_rounded,
      'Cuatro números grandes: entregados, en ruta, fallidos y por asignar.',
    ),
    DetalleTour(
      Icons.stacked_bar_chart,
      'Entregas de hoy por zona, con una barra del avance de cada una.',
    ),
    DetalleTour(
      Icons.upload_file_rounded,
      'Si aún no hay paquetes, el botón "Importar manifiesto" te lleva directo.',
    ),
  ],
  seccion: 'Inicio',
  marcas: [MarcasTour.inicioNumeros, MarcasTour.inicioImportar],
);

const _colores = PasoTour(
  Icons.palette_rounded,
  'Un color por estado',
  'Los mismos colores en números, etiquetas, marcadores del mapa y avance de '
      'cada zona.',
  color: PaletaZonalia.enRuta,
  detalles: [
    DetalleTour(Icons.check_circle, 'Verde: entregado.'),
    DetalleTour(Icons.local_shipping, 'Ámbar: en ruta.'),
    DetalleTour(Icons.cancel, 'Rojo: fallido (con el motivo).'),
    DetalleTour(Icons.inventory_2, 'Gris: por asignar.'),
  ],
  marcas: [MarcasTour.inicioNumeros, MarcasTour.repLista],
);

const _manifiesto = PasoTour(
  Icons.upload_file_rounded,
  'Manifiesto',
  'Cada mañana se sube el manifiesto de J&T. Cada paquete cae solo en su zona '
      'por el código postal.',
  donde: 'Manifiesto',
  detalles: [
    DetalleTour(
      Icons.attach_file,
      '"Elegir archivo": .csv o .json de hasta 2 MB.',
    ),
    DetalleTour(
      Icons.fact_check_rounded,
      'Al terminar ves cuántos se guardaron y cuáles se rechazaron y por qué.',
    ),
    DetalleTour(
      Icons.replay,
      'Corrige los rechazados y súbelo otra vez; las guías ya guardadas no '
      'se duplican.',
    ),
  ],
  seccion: 'Manifiesto',
  marcas: [MarcasTour.manifiestoElegir],
);

const _paquetes = PasoTour(
  Icons.inventory_2_rounded,
  'Paquetes: asignar',
  'Reparte los paquetes de una zona entre sus repartidores.',
  donde: 'Paquetes',
  detalles: [
    DetalleTour(
      Icons.place_rounded,
      'Elige la zona; cada botón dice cuántos le faltan por asignar.',
    ),
    DetalleTour(
      Icons.check_box_rounded,
      'Marca los paquetes (se ve colonia y código postal de cada uno).',
    ),
    DetalleTour(
      Icons.person_outline,
      'Elige un repartidor activo de esa zona y toca "Asignar N paquetes".',
    ),
  ],
  seccion: 'Paquetes',
  marcas: [MarcasTour.paquetesZonas],
);

const _mapa = PasoTour(
  Icons.map_rounded,
  'Mapa',
  'Dónde se confirmó cada entrega, con el GPS del teléfono del repartidor.',
  donde: 'Mapa',
  detalles: [
    DetalleTour(
      Icons.calendar_month_rounded,
      'Cambia el día con el calendario.',
    ),
    DetalleTour(
      Icons.filter_alt_rounded,
      'Filtra por zona o deja "Todas las zonas".',
    ),
    DetalleTour(
      Icons.touch_app_rounded,
      'Toca un marcador: guía, zona, resultado y hora.',
    ),
  ],
  seccion: 'Mapa',
  marcas: [MarcasTour.mapaCalendario],
);

const _reportes = PasoTour(
  Icons.bar_chart_rounded,
  'Reportes',
  'Cuatro gráficas calculadas en el nodo de analítica (N4).',
  donde: 'Reportes',
  detalles: [
    DetalleTour(Icons.calendar_view_week, 'Paquetes por día y zona.'),
    DetalleTour(Icons.looks_one_rounded, 'Entregas al primer intento.'),
    DetalleTour(Icons.timer_rounded, 'Minutos por entrega por repartidor.'),
    DetalleTour(Icons.warning_amber_rounded, 'Colonias con más fallas.'),
    DetalleTour(
      Icons.refresh,
      'Si una no carga, "Reintentar" vuelve a pedir solo esa.',
    ),
  ],
  seccion: 'Reportes',
  marcas: [MarcasTour.reportesGraficas],
);

const _mensajes = PasoTour(
  Icons.notifications_active_rounded,
  'Si algo sale mal',
  'La app te dice qué pasó y qué hacer, sin términos técnicos.',
  detalles: [
    DetalleTour(
      Icons.wifi_off,
      '"No hay conexión": revisa internet y Tailscale y toca Reintentar.',
    ),
    DetalleTour(
      Icons.lock_clock_rounded,
      'Sesión expirada: te regresa al inicio de sesión.',
    ),
    DetalleTour(
      Icons.gpp_maybe_rounded,
      'Certificado no confiable: falta instalar la CA de Zonalia en el equipo.',
    ),
  ],
);

// Pasos solo del administrador --------------------------------------------------

const _nodos = PasoTour(
  Icons.dns_rounded,
  'Estado de los nodos',
  'En Inicio, arriba, ves cómo están las 4 máquinas del sistema.',
  donde: 'Inicio → Nodos',
  detalles: [
    DetalleTour(Icons.public, 'N1: API y web.'),
    DetalleTour(Icons.storage, 'N2: base de datos primaria.'),
    DetalleTour(Icons.copy_all_rounded, 'N3: réplica de la base.'),
    DetalleTour(Icons.insights, 'N4: analítica y reportes.'),
    DetalleTour(
      Icons.error_outline,
      'Verde = arriba; rojo = caído, con el motivo y la hora.',
    ),
  ],
  seccion: 'Inicio',
  marcas: [MarcasTour.inicioNodos],
);

const _usuarios = PasoTour(
  Icons.group_rounded,
  'Usuarios',
  'Altas, cambios y bajas de supervisores y repartidores.',
  donde: 'Usuarios',
  detalles: [
    DetalleTour(Icons.search, 'Busca por nombre o usuario.'),
    DetalleTour(
      Icons.filter_list,
      'Filtra por rol: Todos, Administrador, Supervisor o Repartidor.',
    ),
    DetalleTour(
      Icons.person_add_alt_1_rounded,
      '"Nuevo usuario": nombre, usuario, rol, zona y paquetes por día.',
    ),
    DetalleTour(
      Icons.edit_rounded,
      'Toca un usuario para editarlo. Quitar "Activo" lo da de baja y cierra '
      'su sesión.',
    ),
  ],
  seccion: 'Usuarios',
  marcas: [MarcasTour.usuariosNuevo],
);

const _demo = PasoTour(
  Icons.bolt_rounded,
  'Demo de fallas',
  'Para la presentación: tira o aísla un nodo y muestra que el sistema sigue.',
  color: PaletaZonalia.fallido,
  donde: 'Demo de fallas (solo escritorio)',
  detalles: [
    DetalleTour(
      Icons.call_split,
      'Partición entre N2 y N3: cortar y reconectar.',
    ),
    DetalleTour(
      Icons.storage,
      'Caída de N2: en unos 15 s el vigilante promueve N3.',
    ),
    DetalleTour(Icons.insights, 'Caída de N4: los reportes se pausan.'),
    DetalleTour(
      Icons.verified_user_rounded,
      'Cada acción pide confirmar; viene apagada fuera de la presentación.',
    ),
  ],
  seccion: 'Demo de fallas',
  marcas: [MarcasTour.demoEscenarios],
);

// Pasos del repartidor ----------------------------------------------------------

const _bienvenidaRepartidor = PasoTour(
  Icons.waving_hand_rounded,
  'Bienvenido a Zonalia',
  'Aquí ves los paquetes que te tocan hoy, en el orden de entrega.',
  detalles: [
    DetalleTour(
      Icons.vpn_lock_rounded,
      'Antes de salir, abre Tailscale y revisa que diga Connected.',
    ),
    DetalleTour(
      Icons.timer_rounded,
      'Tu sesión dura 8 horas y se guarda cifrada en el teléfono.',
    ),
    DetalleTour(
      Icons.help_outline_rounded,
      'Este tutorial se abre cuando quieras con el botón ? de arriba.',
    ),
  ],
  marcas: [MarcasTour.ayuda],
);

const _misEntregas = PasoTour(
  Icons.list_alt_rounded,
  'Mis entregas',
  'Una tarjeta por paquete, en el orden de entrega.',
  donde: 'Mis entregas',
  detalles: [
    DetalleTour(
      Icons.tag,
      'El número de orden lleva el color del estado del paquete.',
    ),
    DetalleTour(
      Icons.home_work_rounded,
      'Destinatario, dirección y colonia en una línea.',
    ),
    DetalleTour(
      Icons.refresh,
      'El botón de actualizar (o jalar la lista hacia abajo) la vuelve a cargar.',
    ),
    DetalleTour(
      Icons.touch_app_rounded,
      'Toca la tarjeta para ver el detalle de la parada.',
    ),
  ],
  marcas: [MarcasTour.repLista],
);

const _iniciarRuta = PasoTour(
  Icons.play_arrow,
  'Inicia tu ruta',
  'Cuando salgas del centro de distribución, toca "Iniciar ruta".',
  color: PaletaZonalia.enRuta,
  donde: 'Mis entregas → Iniciar ruta',
  detalles: [
    DetalleTour(
      Icons.local_shipping,
      'Tus paquetes pasan a "En ruta" (ámbar) y ya los puedes confirmar.',
    ),
  ],
  marcas: [MarcasTour.repIniciar],
);

const _confirmar = PasoTour(
  Icons.check_circle_outline,
  'Confirma cada entrega',
  'Toca el botón verde "Confirmar entrega" de la tarjeta.',
  color: PaletaZonalia.entregado,
  donde: 'Tarjeta del paquete → Confirmar entrega',
  detalles: [
    DetalleTour(
      Icons.photo_camera_rounded,
      '"Tomar foto" de evidencia (puedes repetirla con "Tomar otra").',
    ),
    DetalleTour(
      Icons.my_location,
      'La ubicación se lee sola; "Volver a leer" si no la tomó bien.',
    ),
    DetalleTour(Icons.send, '"Enviar" y listo.'),
  ],
  marcas: [MarcasTour.repConfirmar],
);

const _fallida = PasoTour(
  Icons.cancel_rounded,
  'Cuando no se puede entregar',
  'Abre la parada y toca "No se pudo entregar".',
  color: PaletaZonalia.fallido,
  donde: 'Tarjeta → detalle → No se pudo entregar',
  detalles: [
    DetalleTour(
      Icons.format_list_bulleted,
      'Elige el motivo: nadie en casa, dirección incorrecta, lo rechazó o zona '
      'insegura.',
    ),
    DetalleTour(Icons.edit_note, '"Otro" te deja escribirlo.'),
    DetalleTour(Icons.photo_camera_rounded, 'También lleva foto y ubicación.'),
  ],
  marcas: [MarcasTour.repLista],
);

const _sinSenal = PasoTour(
  Icons.cloud_upload_rounded,
  'Sin señal no se pierde nada',
  'Si no hay datos, la confirmación se guarda en el teléfono y se envía sola '
      'cuando vuelve la señal.',
  donde: 'Mis entregas → aviso de pendientes',
  detalles: [
    DetalleTour(
      Icons.cloud_off_rounded,
      'Arriba de la lista sale cuántas siguen guardadas en el teléfono.',
    ),
    DetalleTour(
      Icons.send_rounded,
      '"Enviar ahora" las manda en cuanto tengas señal.',
    ),
  ],
  marcas: [MarcasTour.repPendientes],
);

const _recorrido = PasoTour(
  Icons.map_rounded,
  'Tu recorrido',
  'El botón del mapa (arriba) muestra la ruta que ya hiciste.',
  donde: 'Mis entregas → botón del mapa',
  detalles: [
    DetalleTour(
      Icons.format_list_numbered,
      'Cada entrega lleva su número: 1 es la primera que confirmaste.',
    ),
    DetalleTour(
      Icons.timeline,
      'Una línea las une en el orden en que las hiciste.',
    ),
  ],
  marcas: [MarcasTour.repMapa],
);

const _cerrarRepartidor = PasoTour(
  Icons.logout,
  'Al terminar el día',
  'Cierra tu sesión con el botón de la puerta, arriba a la derecha.',
  detalles: [
    DetalleTour(
      Icons.warning_amber_rounded,
      'Antes, revisa que no queden entregas pendientes de enviar.',
    ),
  ],
  marcas: [MarcasTour.cerrarSesion],
);

/// Pasos del tour según el rol: cada quien solo ve lo que puede usar. En el teléfono
/// no sale Demo de fallas (solo existe en escritorio).
List<PasoTour> pasosPara(String? rol, {bool escritorio = true}) =>
    switch (rol) {
      'repartidor' => const [
        _bienvenidaRepartidor,
        _misEntregas,
        _iniciarRuta,
        _confirmar,
        _fallida,
        _sinSenal,
        _recorrido,
        _colores,
        _cerrarRepartidor,
      ],
      _ => [
        _bienvenidaOficina,
        _navegacion,
        _inicio,
        if (rol == 'admin') _nodos,
        _colores,
        _manifiesto,
        _paquetes,
        _mapa,
        _reportes,
        if (rol == 'admin') ...[_usuarios, if (escritorio) _demo],
        _mensajes,
      ],
    };

/// Ancho a partir del cual hay menú lateral (igual que el marco).
const double _anchoEscritorio = 600;

/// Abre el tour completo con coach marks: señala cada botón real, sección por
/// sección.
Future<void> mostrarTour(BuildContext context, String? rol) => mostrarCoach(
  context,
  pasosPara(
    rol,
    escritorio: MediaQuery.sizeOf(context).width >= _anchoEscritorio,
  ),
);

/// Ayuda de la pantalla abierta: señala solo sus botones, y al final ofrece el
/// tutorial completo.
Future<void> mostrarAyuda(BuildContext context, String pantalla, String? rol) =>
    mostrarCoach(
      context,
      ayudaDe(pantalla, rol: rol),
      accionFinal: ('Tutorial completo', () => mostrarTour(context, rol)),
    );

/// Botón ? de la barra superior: explica la pantalla abierta (desde ahí se abre el
/// tutorial completo). La primera vez que alguien entra (por usuario y por rol) abre
/// solo el tutorial completo.
class BotonTutorial extends StatefulWidget {
  const BotonTutorial({super.key, required this.rol});

  final String? rol;

  @override
  State<BotonTutorial> createState() => _BotonTutorialState();
}

class _BotonTutorialState extends State<BotonTutorial> {
  @override
  void initState() {
    super.initState();
    if (MarcasTour.primeraVezAutomatica) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _primeraVez());
    }
  }

  Future<void> _primeraVez() async {
    final usuario = usuarioDelToken(context.read<Sesion>().token);
    if (!await PrimeraVez.pendiente(widget.rol, usuario)) return;
    await PrimeraVez.marcar(widget.rol, usuario);
    if (mounted) await mostrarTour(context, widget.rol);
  }

  /// Pantalla abierta: Mis entregas para el repartidor; la sección del menú para
  /// los demás.
  String get _pantalla => widget.rol == 'repartidor'
      ? AyudaPantalla.misEntregas
      : MarcasTour.seccionActual.value;

  @override
  Widget build(BuildContext context) => MarcaTour(
    MarcasTour.ayuda,
    child: IconButton(
      key: const Key('boton_tutorial'),
      tooltip: 'Ayuda de esta pantalla',
      icon: const Icon(Icons.help_outline_rounded),
      onPressed: () => mostrarAyuda(context, _pantalla, widget.rol),
    ),
  );
}

/// Botón ? de las pantallas internas (detalle de parada, Confirmar entrega, No se
/// pudo entregar, formulario de usuario): explica solo esa pantalla.
class BotonAyuda extends StatelessWidget {
  const BotonAyuda({super.key, required this.pantalla});

  /// Una de [AyudaPantalla].
  final String pantalla;

  @override
  Widget build(BuildContext context) => IconButton(
    key: const Key('boton_ayuda'),
    tooltip: 'Ayuda de esta pantalla',
    icon: const Icon(Icons.help_outline_rounded),
    onPressed: () =>
        mostrarAyuda(context, pantalla, context.read<Sesion?>()?.rol),
  );
}
