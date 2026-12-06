import 'package:flutter/material.dart';

import '../tema/tema_zonalia.dart';
import 'ayuda_pantalla.dart';
import 'marcas_tour.dart';

/// Un botón (o control) explicado en el Centro de ayuda.
class BotonExplicado {
  const BotonExplicado(
    this.icono,
    this.nombre,
    this.queHace, {
    this.alTocarlo,
    this.quien,
    this.marca,
    this.color = PaletaZonalia.azul,
  });

  final IconData icono;
  final String nombre;

  /// Para qué sirve, en una o dos frases.
  final String queHace;

  /// Qué pasa justo después de tocarlo (lo que la persona va a ver).
  final String? alTocarlo;

  /// Quién lo tiene, si no lo tienen todos ("Solo administrador").
  final String? quien;

  /// Id de [MarcasTour] o [MarcasInternas] para señalarlo en la pantalla real.
  final String? marca;
  final Color color;

  /// Texto para el buscador: nombre y explicación juntos, sin mayúsculas ni acentos.
  String get textoBuscable =>
      sinAcentos('$nombre $queHace ${alTocarlo ?? ''}'.toLowerCase());
}

/// Una pantalla explicada: para qué sirve y todos sus botones.
class PantallaExplicada {
  const PantallaExplicada(
    this.titulo,
    this.icono,
    this.proposito,
    this.botones, {
    this.seccion,
  });

  final String titulo;
  final IconData icono;
  final String proposito;
  final List<BotonExplicado> botones;

  /// Sección del menú donde vive (para abrirla antes de señalar). Null en las
  /// pantallas internas.
  final String? seccion;
}

String sinAcentos(String texto) => texto
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u')
    .replaceAll('ü', 'u');

const _admin = 'Solo administrador';

/// Botones que están siempre a la mano, en cualquier pantalla.
List<BotonExplicado> botonesGenerales(
  String? rol, {
  required bool escritorio,
}) => [
  const BotonExplicado(
    Icons.help_outline_rounded,
    'Ayuda (?)',
    'Abre este Centro de ayuda con la explicación de la pantalla en la que '
        'estás.',
    alTocarlo:
        'Desde aquí puedes pedir que te señale cada botón o ver el '
        'tutorial completo.',
    marca: MarcasTour.ayuda,
  ),
  const BotonExplicado(
    Icons.logout_rounded,
    'Cerrar sesión',
    'Sale de tu cuenta en este dispositivo.',
    alTocarlo: 'Regresas al login y se borra la sesión de este equipo.',
    marca: MarcasTour.cerrarSesion,
  ),
  if (rol != 'repartidor')
    BotonExplicado(
      escritorio ? Icons.view_sidebar_rounded : Icons.menu_rounded,
      escritorio ? 'Menú lateral' : 'Barra de abajo',
      escritorio
          ? 'Cada ícono abre una sección. En pantallas anchas se ve el '
                'nombre junto al ícono.'
          : 'Las secciones principales. Si tu rol tiene más de 5, las '
                'demás están en "Más".',
      alTocarlo: 'Cambia de sección; la que está abierta queda resaltada.',
      marca: MarcasTour.menu('Inicio'),
    ),
  if (rol == 'admin' && !escritorio)
    const BotonExplicado(
      Icons.more_horiz_rounded,
      'Más',
      'Guarda las secciones que no caben en la barra (por ejemplo, '
          'Usuarios).',
      alTocarlo: 'Abre una hoja con esas secciones.',
      marca: MarcasTour.menuMas,
    ),
];

/// Explicación completa de una pantalla para un rol. Null si no existe.
PantallaExplicada? explicacionDe(
  String pantalla, {
  String? rol,
}) => switch (pantalla) {
  'Inicio' => PantallaExplicada(
    'Inicio',
    Icons.space_dashboard_rounded,
    'El resumen del día: cuántos paquetes van en cada estado, cómo va cada '
        'zona y, para el administrador, cómo están los nodos. Se actualiza '
        'solo cada 30 segundos.',
    [
      const BotonExplicado(
        Icons.pin_rounded,
        'Los 4 números',
        'Entregados (verde), en ruta (ámbar), fallidos (rojo) y por asignar '
            '(gris), sumando las 5 zonas.',
        alTocarlo: 'Solo informan; cuentan desde cero al cargar.',
        marca: MarcasTour.inicioNumeros,
      ),
      if (rol == 'admin')
        const BotonExplicado(
          Icons.dns_rounded,
          'Tarjetas de nodos',
          'Una por nodo (N1 a N4). Verde: funciona. Rojo: no responde, con '
              'la hora y el motivo en palabras normales.',
          alTocarlo:
              'Solo informan. Si un nodo está en rojo, revisa esa laptop '
              'o avisa a quien la tiene.',
          quien: _admin,
          marca: MarcasTour.inicioNodos,
        ),
      const BotonExplicado(
        Icons.stacked_bar_chart_rounded,
        'Avance por zona',
        'Una barra por zona partida por estado, con el texto exacto debajo '
            '(cuántos entregados de cuántos).',
        alTocarlo: 'Solo informa.',
        marca: MarcasTour.inicioZonas,
      ),
      const BotonExplicado(
        Icons.upload_file_rounded,
        'Importar manifiesto',
        'Aparece cuando todavía no hay paquetes hoy.',
        alTocarlo: 'Te lleva a la sección Manifiesto para subir el archivo.',
        marca: MarcasTour.inicioImportar,
      ),
    ],
    seccion: 'Inicio',
  ),
  'Paquetes' => const PantallaExplicada(
    'Paquetes',
    Icons.inventory_2_rounded,
    'Aquí se reparten los paquetes del día: eliges una zona, marcas los '
        'paquetes y se los pasas a un repartidor de esa zona.',
    [
      BotonExplicado(
        Icons.place_rounded,
        'Botones de zona',
        'Uno por zona, con cuántos paquetes le faltan por asignar entre '
            'paréntesis.',
        alTocarlo: 'Muestra los paquetes sin repartidor de esa zona.',
        marca: MarcasTour.paquetesZonas,
      ),
      BotonExplicado(
        Icons.check_box_rounded,
        'Casillas de los paquetes',
        'Marca cada paquete que quieras asignar. "Paquetes por asignar" '
            'marca o desmarca todos.',
        alTocarlo: 'El botón de abajo cuenta cuántos llevas marcados.',
        marca: MarcasTour.paquetesLista,
      ),
      BotonExplicado(
        Icons.person_rounded,
        'Repartidor',
        'Lista solo a los repartidores activos de esa zona, con cuántos '
            'paquetes llevan y cuántos pueden llevar.',
        alTocarlo: 'Queda elegido para la asignación.',
        marca: MarcasTour.paquetesRepartidor,
      ),
      BotonExplicado(
        Icons.send_rounded,
        'Asignar N paquetes',
        'Se activa cuando hay paquetes marcados y un repartidor elegido.',
        alTocarlo:
            'Los paquetes pasan a ese repartidor y le aparecen en Mis '
            'entregas. Si se llena su capacidad del día, la app lo dice y '
            'conserva lo que ya se asignó.',
        marca: MarcasTour.paquetesAsignar,
        color: PaletaZonalia.entregado,
      ),
    ],
    seccion: 'Paquetes',
  ),
  'Manifiesto' => const PantallaExplicada(
    'Manifiesto',
    Icons.upload_file_rounded,
    'Carga el manifiesto que manda J&T con los paquetes del día. Cada '
        'paquete cae solo en su zona por el código postal.',
    [
      BotonExplicado(
        Icons.attach_file_rounded,
        'Elegir archivo',
        'Acepta .csv o .json de hasta 2 MB.',
        alTocarlo:
            'Se sube y aparece el resultado: cuántos se cargaron, cuántos '
            'venían repetidos y cuáles tienen errores.',
        marca: MarcasTour.manifiestoElegir,
      ),
      BotonExplicado(
        Icons.fact_check_rounded,
        'Resultado de la carga',
        'Las cifras de lo que entró. Un paquete repetido no se vuelve a '
            'cargar; un renglón con error dice qué le falta.',
        alTocarlo: 'Solo informa. Puedes subir otro archivo enseguida.',
      ),
    ],
    seccion: 'Manifiesto',
  ),
  'Mapa' => PantallaExplicada(
    'Mapa',
    Icons.map_rounded,
    'Dónde se entregó (o no se pudo entregar) cada paquete del día elegido. '
        'No muestra datos del destinatario.',
    [
      const BotonExplicado(
        Icons.calendar_month_rounded,
        'Calendario',
        'Elige el día de las entregas que quieres ver.',
        alTocarlo: 'El mapa se recarga con las entregas de ese día.',
        marca: MarcasTour.mapaCalendario,
      ),
      if (rol != 'repartidor')
        const BotonExplicado(
          Icons.filter_alt_rounded,
          'Zona',
          'Deja "Todas las zonas" o elige una.',
          alTocarlo: 'Solo quedan los pines de esa zona.',
          marca: MarcasTour.mapaZona,
        ),
      const BotonExplicado(
        Icons.location_on_rounded,
        'Pines',
        'Gota verde con palomita: entregado. Gota roja con tache: no se '
            'pudo entregar. La punta marca el lugar exacto.',
        alTocarlo:
            'El pin crece y se abre su ficha: guía, zona, hora y '
            '"Centrar en el mapa".',
        marca: MarcasTour.mapaMarcadores,
        color: PaletaZonalia.entregado,
      ),
      const BotonExplicado(
        Icons.legend_toggle_rounded,
        'Leyenda',
        'Abajo a la izquierda: qué significa cada color y cuántas entregas '
            'hay de cada uno.',
        alTocarlo: 'Solo informa.',
        marca: MarcasTour.mapaLeyenda,
      ),
      const BotonExplicado(
        Icons.zoom_in_map_rounded,
        'Acercar, alejar y ver todas',
        'Abajo a la derecha. También puedes pellizcar o usar la rueda del '
            'ratón.',
        alTocarlo:
            '"Ver todas" acomoda el mapa para que quepan todos los pines.',
        marca: MarcasTour.mapaControles,
      ),
    ],
    seccion: 'Mapa',
  ),
  'Reportes' => const PantallaExplicada(
    'Reportes',
    Icons.insert_chart_rounded,
    'Cuatro gráficas de entregas y fallas por zona. Las calcula el nodo de '
        'analítica (N4).',
    [
      BotonExplicado(
        Icons.insert_chart_rounded,
        'Las 4 gráficas',
        'Cada tarjeta dice qué mide. Mientras carga se ve una silueta '
            'gris.',
        alTocarlo: 'Solo informan.',
        marca: MarcasTour.reportesGraficas,
      ),
      BotonExplicado(
        Icons.refresh_rounded,
        'Reintentar',
        'Sale en la gráfica que no pudo cargar (por ejemplo, si N4 está '
            'apagado).',
        alTocarlo: 'Vuelve a pedir solo esa gráfica.',
      ),
    ],
    seccion: 'Reportes',
  ),
  'Usuarios' => const PantallaExplicada(
    'Usuarios',
    Icons.group_rounded,
    'Altas, cambios y bajas de administradores, supervisores y '
        'repartidores.',
    [
      BotonExplicado(
        Icons.search_rounded,
        'Buscar',
        'Escribe parte del nombre o del usuario.',
        alTocarlo: 'La lista se filtra mientras escribes.',
        quien: _admin,
        marca: MarcasTour.usuariosBuscar,
      ),
      BotonExplicado(
        Icons.filter_list_rounded,
        'Filtro por rol',
        'Todos, Administrador, Supervisor o Repartidor.',
        alTocarlo: 'Solo quedan los de ese rol.',
        quien: _admin,
        marca: MarcasTour.usuariosFiltro,
      ),
      BotonExplicado(
        Icons.person_add_alt_1_rounded,
        'Nuevo usuario',
        'Da de alta a alguien.',
        alTocarlo: 'Abre el formulario vacío.',
        quien: _admin,
        marca: MarcasTour.usuariosNuevo,
      ),
      BotonExplicado(
        Icons.edit_rounded,
        'Tocar un usuario',
        'Cada renglón trae sus iniciales, su rol y su zona. "Baja" en rojo '
            'quiere decir que ya no puede entrar.',
        alTocarlo: 'Abre su formulario para editarlo o darlo de baja.',
        quien: _admin,
      ),
    ],
    seccion: 'Usuarios',
  ),
  'Demo de fallas' => const PantallaExplicada(
    'Demo de fallas',
    Icons.bolt_rounded,
    'Control de misión para la presentación: tira, aísla o levanta nodos '
        'de verdad para mostrar que el sistema aguanta. Solo funciona si la '
        'API se levantó con la demostración activada.',
    [
      BotonExplicado(
        Icons.satellite_alt_rounded,
        'Tarjetas de escenario',
        'Una por escenario (partición N2-N3, caída de N4, caída de N2). La '
            'luz que late dice cómo está el nodo.',
        alTocarlo: 'Solo informan.',
        quien: _admin,
        marca: MarcasTour.demoEscenarios,
        color: PaletaZonalia.fallido,
      ),
      BotonExplicado(
        Icons.power_settings_new_rounded,
        'Cortar, Tirar, Reconectar o Levantar',
        'Mandan la orden al agente de la laptop de ese nodo.',
        alTocarlo:
            'Pide confirmar con "Hacerlo". Cada clic queda en la '
            'bitácora de accesos. N2 no tiene "Levantar" para no tener dos '
            'primarios.',
        quien: _admin,
        color: PaletaZonalia.fallido,
      ),
    ],
    seccion: 'Demo de fallas',
  ),
  AyudaPantalla.misEntregas => const PantallaExplicada(
    'Mis entregas',
    Icons.local_shipping_rounded,
    'Tu ruta del día: arriba cuánto llevas y tu siguiente parada; abajo el '
        'resto en orden.',
    [
      BotonExplicado(
        Icons.play_arrow_rounded,
        'Iniciar ruta',
        'Tócalo al salir del centro de distribución.',
        alTocarlo: 'Tus paquetes pasan a "En ruta" (ámbar).',
        marca: MarcasTour.repIniciar,
        color: PaletaZonalia.enRuta,
      ),
      BotonExplicado(
        Icons.check_circle_rounded,
        'Confirmar entrega',
        'El botón verde de la siguiente parada (y de cada paquete en '
            'ruta).',
        alTocarlo: 'Abre la confirmación: foto, ubicación y Enviar.',
        marca: MarcasTour.repConfirmar,
        color: PaletaZonalia.entregado,
      ),
      BotonExplicado(
        Icons.list_alt_rounded,
        'Tarjeta de cada parada',
        'Número de orden, destinatario, dirección y estado.',
        alTocarlo:
            'Abre el detalle con referencias, teléfono y los botones de '
            'entregado o no se pudo.',
        marca: MarcasTour.repLista,
      ),
      BotonExplicado(
        Icons.cloud_upload_rounded,
        'Enviar ahora',
        'Sale cuando hay entregas guardadas sin señal.',
        alTocarlo: 'Las manda en ese momento (también se mandan solas).',
        marca: MarcasTour.repPendientes,
      ),
      BotonExplicado(
        Icons.map_rounded,
        'Mapa de mis entregas',
        'El ícono de mapa de arriba.',
        alTocarlo:
            'Abre el mapa con tus entregas numeradas y la línea de tu '
            'recorrido.',
        marca: MarcasTour.repMapa,
      ),
      BotonExplicado(
        Icons.refresh_rounded,
        'Actualizar',
        'Vuelve a leer tu ruta. También funciona jalando la lista hacia '
            'abajo.',
        alTocarlo: 'Aparecen los paquetes que te acaban de asignar.',
        marca: MarcasTour.repActualizar,
      ),
    ],
  ),
  AyudaPantalla.parada => const PantallaExplicada(
    'Detalle de parada',
    Icons.home_work_rounded,
    'Todo lo de una entrega para encontrar el lugar y registrar qué pasó.',
    [
      BotonExplicado(
        Icons.home_work_rounded,
        'Datos de la entrega',
        'Destinatario, dirección, colonia, referencias, teléfono y guía.',
        alTocarlo: 'Solo informan.',
        marca: MarcasInternas.paradaDatos,
      ),
      BotonExplicado(
        Icons.check_circle_rounded,
        'Confirmar entrega',
        'Cuando le diste el paquete al destinatario.',
        alTocarlo: 'Abre la confirmación con foto y ubicación.',
        marca: MarcasInternas.paradaEntregado,
        color: PaletaZonalia.entregado,
      ),
      BotonExplicado(
        Icons.cancel_rounded,
        'No se pudo entregar',
        'Cuando no se pudo (nadie en casa, dirección mala, etc.).',
        alTocarlo: 'Abre el registro con el motivo, la foto y la ubicación.',
        marca: MarcasInternas.paradaFallido,
        color: PaletaZonalia.fallido,
      ),
    ],
  ),
  AyudaPantalla.confirmar => const PantallaExplicada(
    'Confirmar entrega',
    Icons.task_alt_rounded,
    'La evidencia de que entregaste: una foto y el lugar.',
    [
      BotonExplicado(
        Icons.photo_camera_rounded,
        'Tomar foto',
        'Es obligatoria. "Tomar otra" la repite.',
        alTocarlo: 'Abre la cámara; la foto se ve en el recuadro.',
        marca: MarcasInternas.confirmarFoto,
      ),
      BotonExplicado(
        Icons.my_location_rounded,
        'Ubicación',
        'Se lee sola del GPS.',
        alTocarlo: '"Volver a leer" la pide otra vez si salió mal.',
        marca: MarcasInternas.confirmarUbicacion,
      ),
      BotonExplicado(
        Icons.send_rounded,
        'Enviar',
        'Necesita la foto; si falta, te avisa.',
        alTocarlo:
            'Sale el círculo verde con la palomita. Sin señal se guarda en '
            'el teléfono y se manda sola después.',
        marca: MarcasInternas.confirmarEnviar,
        color: PaletaZonalia.entregado,
      ),
    ],
  ),
  AyudaPantalla.noSePudo => const PantallaExplicada(
    'No se pudo entregar',
    Icons.cancel_rounded,
    'Registra por qué no se entregó, con foto y lugar.',
    [
      BotonExplicado(
        Icons.format_list_bulleted_rounded,
        'Motivo',
        'Nadie en casa, dirección incorrecta, lo rechazó, zona insegura u '
            '"Otro".',
        alTocarlo: 'Con "Otro" aparece un campo para escribirlo.',
        marca: MarcasInternas.confirmarMotivo,
        color: PaletaZonalia.fallido,
      ),
      BotonExplicado(
        Icons.photo_camera_rounded,
        'Tomar foto',
        'Evidencia del lugar.',
        alTocarlo: 'Abre la cámara.',
        marca: MarcasInternas.confirmarFoto,
      ),
      BotonExplicado(
        Icons.my_location_rounded,
        'Ubicación',
        'Se lee sola del GPS.',
        alTocarlo: '"Volver a leer" la pide otra vez.',
        marca: MarcasInternas.confirmarUbicacion,
      ),
      BotonExplicado(
        Icons.send_rounded,
        'Enviar',
        'Registra la parada como fallida con su motivo.',
        alTocarlo: 'Regresas a Mis entregas con la parada en rojo.',
        marca: MarcasInternas.confirmarEnviar,
      ),
    ],
  ),
  AyudaPantalla.formularioUsuario => const PantallaExplicada(
    'Formulario de usuario',
    Icons.badge_rounded,
    'Los datos de una persona. Lo mismo sirve para dar de alta y para '
        'editar.',
    [
      BotonExplicado(
        Icons.badge_rounded,
        'Usuario, nombre y contraseña',
        'El usuario va sin espacios y no se repite. La contraseña, de al '
            'menos 10 caracteres (al editar, déjala vacía para no '
            'cambiarla).',
        quien: _admin,
        marca: MarcasInternas.usuarioDatos,
      ),
      BotonExplicado(
        Icons.admin_panel_settings_rounded,
        'Rol, zona y paquetes por día',
        'El repartidor lleva zona y cuántos paquetes puede llevar al día.',
        alTocarlo: 'Al elegir Repartidor aparecen zona y capacidad.',
        quien: _admin,
        marca: MarcasInternas.usuarioRol,
      ),
      BotonExplicado(
        Icons.toggle_on_rounded,
        'Activo',
        'Apagado = baja: la persona ya no puede entrar.',
        alTocarlo: 'Al guardar se cierra su sesión si estaba dentro.',
        quien: _admin,
        marca: MarcasInternas.usuarioActivo,
      ),
      BotonExplicado(
        Icons.save_rounded,
        'Dar de alta o Guardar',
        'Revisa los campos y guarda en la base.',
        alTocarlo:
            'Pide confirmar; luego regresas a Usuarios con el cambio '
            'hecho.',
        quien: _admin,
        marca: MarcasInternas.usuarioGuardar,
        color: PaletaZonalia.entregado,
      ),
    ],
  ),
  _ => null,
};

/// Las pantallas que puede abrir un rol, en el orden de la app.
List<String> pantallasDe(String? rol, {required bool escritorio}) =>
    rol == 'repartidor'
    ? const [
        AyudaPantalla.misEntregas,
        AyudaPantalla.parada,
        AyudaPantalla.confirmar,
        AyudaPantalla.noSePudo,
        'Mapa',
      ]
    : [
        'Inicio',
        'Paquetes',
        'Manifiesto',
        'Mapa',
        'Reportes',
        if (rol == 'admin') ...[
          'Usuarios',
          AyudaPantalla.formularioUsuario,
          if (escritorio) 'Demo de fallas',
        ],
      ];
