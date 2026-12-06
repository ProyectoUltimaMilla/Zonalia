import 'package:flutter/material.dart';

import '../tema/tema_zonalia.dart';
import 'marcas_tour.dart';
import 'tour_guiado.dart';

/// Pantallas que tienen su propia ayuda (botón ?). Las secciones del menú usan su
/// título ("Inicio", "Paquetes"...); las internas, estos nombres.
abstract final class AyudaPantalla {
  static const misEntregas = 'Mis entregas';
  static const parada = 'Detalle de parada';
  static const confirmar = 'Confirmar entrega';
  static const noSePudo = 'No se pudo entregar';
  static const formularioUsuario = 'Formulario de usuario';
}

/// Marcas de las pantallas internas (las de las secciones están en [MarcasTour]).
abstract final class MarcasInternas {
  static const paradaDatos = 'parada_datos';
  static const paradaEntregado = 'parada_entregado';
  static const paradaFallido = 'parada_fallido';
  static const confirmarFoto = 'confirmar_foto';
  static const confirmarMotivo = 'confirmar_motivo';
  static const confirmarUbicacion = 'confirmar_ubicacion';
  static const confirmarEnviar = 'confirmar_enviar';
  static const usuarioDatos = 'usuario_datos';
  static const usuarioRol = 'usuario_rol';
  static const usuarioActivo = 'usuario_activo';
  static const usuarioGuardar = 'usuario_guardar';
}

PasoTour _p(
  IconData icono,
  String titulo,
  String texto,
  List<String> marcas, {
  Color color = PaletaZonalia.azul,
  String? seccion,
}) => PasoTour(
  icono,
  titulo,
  texto,
  color: color,
  marcas: marcas,
  seccion: seccion,
);

/// Pasos de la ayuda de una pantalla: un paso por botón importante, señalándolo.
/// Si una pantalla no tiene ayuda propia, explica la sección con el paso del tour.
List<PasoTour> ayudaDe(String pantalla, {String? rol}) => switch (pantalla) {
  'Inicio' => [
    _p(
      Icons.space_dashboard_rounded,
      'Inicio',
      'El resumen del día; se actualiza solo cada 30 segundos.',
      [MarcasTour.inicioNumeros, MarcasTour.inicioImportar],
      seccion: 'Inicio',
    ),
    if (rol == 'admin')
      _p(
        Icons.dns_rounded,
        'Nodos',
        'Verde = funcionando. Rojo = no responde, con la hora y el motivo en '
            'palabras normales.',
        [MarcasTour.inicioNodos],
        seccion: 'Inicio',
      ),
    _p(
      Icons.stacked_bar_chart_rounded,
      'Avance por zona',
      'Cada barra se parte por estado: verde entregado, rojo fallido, ámbar en '
          'ruta y gris por salir o por asignar.',
      [MarcasTour.inicioZonas],
      seccion: 'Inicio',
    ),
  ],
  'Paquetes' => [
    _p(
      Icons.place_rounded,
      'Elige la zona',
      'Cada botón dice cuántos paquetes le faltan por asignar.',
      [MarcasTour.paquetesZonas],
      seccion: 'Paquetes',
    ),
    _p(
      Icons.check_box_rounded,
      'Marca los paquetes',
      'Toca cada paquete o "Paquetes por asignar" para marcarlos todos.',
      [MarcasTour.paquetesLista],
      seccion: 'Paquetes',
    ),
    _p(
      Icons.person_rounded,
      'Elige al repartidor',
      'Solo salen los repartidores activos de esa zona.',
      [MarcasTour.paquetesRepartidor],
      seccion: 'Paquetes',
    ),
    _p(
      Icons.send_rounded,
      'Asigna',
      '"Asignar N paquetes" se los pasa al repartidor; ya los ve en su teléfono.',
      [MarcasTour.paquetesAsignar],
      seccion: 'Paquetes',
    ),
  ],
  'Manifiesto' => [
    _p(
      Icons.attach_file_rounded,
      'Elegir archivo',
      'Sube el manifiesto de J&T (.csv o .json, hasta 2 MB). Cada paquete cae '
          'solo en su zona por el código postal.',
      [MarcasTour.manifiestoElegir],
      seccion: 'Manifiesto',
    ),
  ],
  'Mapa' => [
    _p(
      Icons.calendar_month_rounded,
      'Calendario',
      'Cambia el día de las entregas que ves.',
      [MarcasTour.mapaCalendario],
      seccion: 'Mapa',
    ),
    _p(
      Icons.filter_alt_rounded,
      'Zona',
      'Filtra por una zona o deja "Todas las zonas".',
      [MarcasTour.mapaZona],
      seccion: 'Mapa',
    ),
    _p(
      Icons.touch_app_rounded,
      'Marcadores',
      'Toca un marcador para ver guía, zona, resultado y hora.',
      [MarcasTour.mapaMarcadores],
      seccion: 'Mapa',
    ),
  ],
  'Reportes' => [
    _p(
      Icons.insert_chart_rounded,
      'Las 4 gráficas',
      'Las calcula el nodo de analítica (N4). Si una no carga, "Reintentar" '
          'pide solo esa.',
      [MarcasTour.reportesGraficas],
      seccion: 'Reportes',
    ),
  ],
  'Usuarios' => [
    _p(
      Icons.search_rounded,
      'Buscar',
      'Escribe parte del nombre o del usuario.',
      [MarcasTour.usuariosBuscar],
      seccion: 'Usuarios',
    ),
    _p(
      Icons.filter_list_rounded,
      'Filtrar por rol',
      'Todos, Administrador, Supervisor o Repartidor.',
      [MarcasTour.usuariosFiltro],
      seccion: 'Usuarios',
    ),
    _p(
      Icons.person_add_alt_1_rounded,
      'Nuevo usuario',
      'Nombre, usuario, rol, zona y paquetes por día. Toca un usuario de la '
          'lista para editarlo.',
      [MarcasTour.usuariosNuevo],
      seccion: 'Usuarios',
    ),
  ],
  'Demo de fallas' => [
    _p(
      Icons.satellite_alt_rounded,
      'Control de misión',
      'Cada tarjeta es un nodo: la luz dice cómo está y los botones lo tiran, '
          'lo aíslan o lo levantan. Todo pide confirmar.',
      [MarcasTour.demoEscenarios],
      color: PaletaZonalia.fallido,
      seccion: 'Demo de fallas',
    ),
  ],
  AyudaPantalla.misEntregas => [
    _p(
      Icons.list_alt_rounded,
      'Tus paradas',
      'Arriba la siguiente parada en grande; abajo el resto en orden. Toca una '
          'para ver el detalle.',
      [MarcasTour.repLista],
    ),
    _p(
      Icons.play_arrow_rounded,
      'Iniciar ruta',
      'Tócalo al salir del centro de distribución; tus paquetes pasan a "En '
          'ruta".',
      [MarcasTour.repIniciar],
      color: PaletaZonalia.enRuta,
    ),
    _p(
      Icons.check_circle_rounded,
      'Confirmar entrega',
      'Foto, ubicación y Enviar.',
      [MarcasTour.repConfirmar],
      color: PaletaZonalia.entregado,
    ),
    _p(
      Icons.cloud_upload_rounded,
      'Pendientes de enviar',
      'Sin señal se guardan en el teléfono; "Enviar ahora" las manda.',
      [MarcasTour.repPendientes],
    ),
    _p(
      Icons.map_rounded,
      'Tu recorrido',
      'El mapa une tus entregas en el orden en que las hiciste.',
      [MarcasTour.repMapa],
    ),
    _p(
      Icons.refresh_rounded,
      'Actualizar',
      'Vuelve a leer tu ruta (también jalando la lista hacia abajo).',
      [MarcasTour.repActualizar],
    ),
  ],
  AyudaPantalla.parada => [
    _p(
      Icons.home_work_rounded,
      'Datos de la entrega',
      'Destinatario, dirección, colonia, referencias, teléfono y guía.',
      [MarcasInternas.paradaDatos],
    ),
    _p(
      Icons.check_circle_rounded,
      'Confirmar entrega',
      'Cuando se lo diste al destinatario.',
      [MarcasInternas.paradaEntregado],
      color: PaletaZonalia.entregado,
    ),
    _p(
      Icons.cancel_rounded,
      'No se pudo entregar',
      'Elige el motivo; también lleva foto y ubicación.',
      [MarcasInternas.paradaFallido],
      color: PaletaZonalia.fallido,
    ),
  ],
  AyudaPantalla.confirmar => [
    _p(
      Icons.photo_camera_rounded,
      'Foto de evidencia',
      'Es obligatoria. "Tomar otra" la repite.',
      [MarcasInternas.confirmarFoto],
    ),
    _p(
      Icons.my_location_rounded,
      'Ubicación',
      'Se lee sola. "Volver a leer" si no la tomó bien.',
      [MarcasInternas.confirmarUbicacion],
    ),
    _p(
      Icons.send_rounded,
      'Enviar',
      'Sin señal se guarda en el teléfono y se manda sola después.',
      [MarcasInternas.confirmarEnviar],
      color: PaletaZonalia.entregado,
    ),
  ],
  AyudaPantalla.noSePudo => [
    _p(
      Icons.format_list_bulleted_rounded,
      'Motivo',
      'Nadie en casa, dirección incorrecta, lo rechazó, zona insegura u "Otro" '
          'para escribirlo.',
      [MarcasInternas.confirmarMotivo],
      color: PaletaZonalia.fallido,
    ),
    _p(
      Icons.my_location_rounded,
      'Ubicación',
      'Se lee sola; puedes escribirla si no la tomó.',
      [MarcasInternas.confirmarUbicacion],
    ),
    _p(
      Icons.send_rounded,
      'Enviar',
      'Queda registrada como fallida con su motivo.',
      [MarcasInternas.confirmarEnviar],
    ),
  ],
  AyudaPantalla.formularioUsuario => [
    _p(
      Icons.badge_rounded,
      'Datos',
      'Nombre completo y usuario (sin espacios). La contraseña, de al menos 10 '
          'caracteres.',
      [MarcasInternas.usuarioDatos],
    ),
    _p(
      Icons.admin_panel_settings_rounded,
      'Rol y zona',
      'El repartidor lleva zona y cuántos paquetes puede llevar por día.',
      [MarcasInternas.usuarioRol],
    ),
    _p(
      Icons.toggle_on_rounded,
      'Activo',
      'Quitarlo da de baja al usuario y cierra su sesión.',
      [MarcasInternas.usuarioActivo],
    ),
    _p(Icons.save_rounded, 'Guardar', 'Guarda los cambios en la base.', [
      MarcasInternas.usuarioGuardar,
    ]),
  ],
  _ => pasosPara(rol).where((p) => p.titulo == pantalla).toList(),
};
