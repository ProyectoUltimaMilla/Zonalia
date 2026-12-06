import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_mapa.dart';
import '../../core/modelos/punto_entrega.dart';
import '../animacion/animacion.dart';
import '../componentes/componentes.dart';
import '../tema/tema_zonalia.dart';
import '../tour/marcas_tour.dart';

/// Centro de la ciudad de Aguascalientes: donde abre el mapa si no hay puntos.
const LatLng centroAguascalientes = LatLng(21.8818, -102.2916);

/// Las 5 zonas (db/catalogos/zonas.csv).
const Map<int, String> zonas = {
  1: 'Centro',
  2: 'Norte',
  3: 'Oriente',
  4: 'Sur',
  5: 'Poniente',
};

/// Mapa de entregas (#54): un marcador donde se entregó cada paquete del día.
/// El administrador y el supervisor ven todas y filtran por zona. El repartidor ve
/// solo las suyas (la API decide qué regresa) y, además, la ruta que ya recorrió:
/// una línea que une sus entregas en orden de hora, con cada marcador numerado.
/// No es una ruta sugerida: solo une los puntos donde ya confirmó.
///
/// Versión 1.2: pines en forma de gota con el color y el ícono del estado, que caen
/// uno tras otro; la línea del recorrido se dibuja en orden; el mapa de fondo va
/// tenue (u oscuro) para que resalten; filtros, leyenda y controles flotan encima.
class PantallaMapa extends StatefulWidget {
  const PantallaMapa({super.key, this.filtrarPorZona = true});

  /// El repartidor no filtra por zona: solo tiene la suya.
  final bool filtrarPorZona;

  /// Las pruebas lo apagan: los mosaicos de OpenStreetMap se bajan de internet.
  static bool mostrarMosaicos = true;

  @override
  State<PantallaMapa> createState() => _PantallaMapaState();
}

class _PantallaMapaState extends State<PantallaMapa> {
  late final ServicioMapa _servicio = ServicioMapa(context.read<ClienteApi>());
  final MapController _mapa = MapController();

  /// El repartidor ve su recorrido: los puntos en orden de hora y numerados.
  bool get _conRecorrido => !widget.filtrarPorZona;

  /// Los puntos en el orden en que se confirmaron (el 1 es la primera entrega).
  List<PuntoEntrega> get _enOrden =>
      [..._puntos]..sort((a, b) => a.registradaEn.compareTo(b.registradaEn));
  DateTime _fecha = DateTime.now();
  int? _zonaId;
  List<PuntoEntrega> _puntos = const [];
  bool _cargando = true;
  bool _mapaListo = false;
  String? _error;

  /// Guía del pin elegido: crece y late mientras su ficha está abierta.
  String? _elegida;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final puntos = await _servicio.puntos(_fecha, zonaId: _zonaId);
      if (!mounted) return;
      setState(() => _puntos = puntos);
      _encuadrar();
    } on ErrorApi catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  /// Acomoda el mapa para que se vean todos los marcadores.
  void _encuadrar() {
    if (!_mapaListo || _puntos.isEmpty) return;
    if (_puntos.length == 1) {
      _mapa.move(LatLng(_puntos.first.latitud, _puntos.first.longitud), 16);
      return;
    }
    _mapa.fitCamera(
      CameraFit.coordinates(
        coordinates: [for (final p in _puntos) LatLng(p.latitud, p.longitud)],
        padding: const EdgeInsets.all(48),
        maxZoom: 16,
      ),
    );
  }

  Future<void> _elegirFecha() async {
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2026),
      lastDate: DateTime.now(),
      helpText: 'Día de las entregas',
    );
    if (elegida == null) return;
    _fecha = elegida;
    await _cargar();
  }

  Future<void> _verDetalle(PuntoEntrega punto, int? numero) async {
    setState(() => _elegida = punto.guia);
    final centrar = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) =>
          _DetallePunto(punto, numero: numero, total: _puntos.length),
    );
    if (!mounted) return;
    setState(() => _elegida = null);
    if (centrar == true) {
      _mapa.move(LatLng(punto.latitud, punto.longitud), 17);
    }
  }

  void _zoom(double cambio) {
    final camara = _mapa.camera;
    _mapa.move(camara.center, (camara.zoom + cambio).clamp(10, 18));
  }

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final enOrden = _enOrden;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          MaterialBanner(
            key: const Key('error_mapa'),
            leading: const Icon(Icons.wifi_off_rounded),
            content: Text(_error!),
            actions: [
              TextButton(onPressed: _cargar, child: const Text('Reintentar')),
            ],
          ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: MarcaTour(
                  MarcasTour.mapaMarcadores,
                  child: FlutterMap(
                    mapController: _mapa,
                    options: MapOptions(
                      initialCenter: centroAguascalientes,
                      initialZoom: 12,
                      minZoom: 10,
                      maxZoom: 18,
                      backgroundColor: oscuro
                          ? PaletaZonalia.fondoOscuro
                          : PaletaZonalia.fondo,
                      onMapReady: () {
                        _mapaListo = true;
                        _encuadrar();
                      },
                    ),
                    children: [
                      if (PantallaMapa.mostrarMosaicos)
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'mx.edu.uaa.zonalia',
                          tileBuilder: oscuro
                              ? darkModeTileBuilder
                              : mosaicoTenue,
                        ),
                      if (_conRecorrido && _puntos.length > 1)
                        _RutaQueSeDibuja(
                          key: ValueKey(enOrden.map((p) => p.guia).join()),
                          puntos: [
                            for (final p in enOrden)
                              LatLng(p.latitud, p.longitud),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          for (final (i, punto) in enOrden.indexed)
                            Marker(
                              point: LatLng(punto.latitud, punto.longitud),
                              width: PinMapa.ancho,
                              height: PinMapa.alto,
                              alignment: Alignment.topCenter,
                              // Cada pin cae desde arriba, uno tras otro.
                              child: Aparecer(
                                key: ValueKey(
                                  'cae_${punto.guia}_$_fecha$_zonaId',
                                ),
                                indice: i,
                                desde: const Offset(0, -0.9),
                                child: _Marcador(
                                  punto: punto,
                                  numero: _conRecorrido ? i + 1 : null,
                                  primero: _conRecorrido && i == 0,
                                  ultimo:
                                      _conRecorrido &&
                                      i == enOrden.length - 1 &&
                                      i > 0,
                                  elegido: _elegida == punto.guia,
                                  onTap: () => _verDetalle(
                                    punto,
                                    _conRecorrido ? i + 1 : null,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (PantallaMapa.mostrarMosaicos)
                        SimpleAttributionLayer.singleLink(
                          text: '© colaboradores de OpenStreetMap',
                        ),
                    ],
                  ),
                ),
              ),
              if (_cargando)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(minHeight: 3),
                ),
              Positioned(
                top: Espacio.m,
                left: Espacio.m,
                right: Espacio.m,
                child: _Filtros(
                  fecha: _fecha,
                  zonaId: _zonaId,
                  filtrarPorZona: widget.filtrarPorZona,
                  total: _cargando ? null : _puntos.length,
                  onFecha: _elegirFecha,
                  onZona: (zona) {
                    _zonaId = zona;
                    _cargar();
                  },
                ),
              ),
              if (_puntos.isNotEmpty)
                Positioned(
                  left: Espacio.m,
                  bottom: Espacio.xl,
                  child: _Leyenda(
                    entregadas: _puntos
                        .where((p) => p.resultado == 'entregado')
                        .length,
                    fallidas: _puntos
                        .where((p) => p.resultado != 'entregado')
                        .length,
                    conRecorrido: _conRecorrido,
                  ),
                ),
              Positioned(
                right: Espacio.m,
                bottom: Espacio.xl,
                child: _Controles(
                  onAcercar: () => _zoom(1),
                  onAlejar: () => _zoom(-1),
                  onEncuadrar: _puntos.isEmpty ? null : _encuadrar,
                ),
              ),
              if (!_cargando && _error == null && _puntos.isEmpty)
                const _SinPuntos(),
            ],
          ),
        ),
      ],
    );
  }
}

/// Mosaico de OpenStreetMap con menos color y un poco más claro: así los pines de
/// estado son lo primero que se ve. Solo cambia cómo se pinta, no de dónde viene.
Widget mosaicoTenue(BuildContext context, Widget tile, TileImage imagen) =>
    ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        0.62, 0.30, 0.08, 0, 14, //
        0.17, 0.75, 0.08, 0, 14, //
        0.17, 0.30, 0.53, 0, 14, //
        0, 0, 0, 1, 0, //
      ]),
      child: tile,
    );

/// Los puntos del recorrido hasta la fracción [t] (0 a 1), cortando el último tramo
/// a la mitad del camino si hace falta: así la línea "avanza" de entrega en entrega.
List<LatLng> recorridoHasta(List<LatLng> puntos, double t) {
  if (t >= 1 || puntos.length < 2) return puntos;
  final avance = t.clamp(0, 1) * (puntos.length - 1);
  final completos = avance.floor();
  final resto = avance - completos;
  final a = puntos[completos];
  final b = puntos[completos + 1];
  return [
    ...puntos.take(completos + 1),
    LatLng(
      a.latitude + (b.latitude - a.latitude) * resto,
      a.longitude + (b.longitude - a.longitude) * resto,
    ),
  ];
}

/// Línea del recorrido del repartidor que se dibuja de la primera entrega a la última.
class _RutaQueSeDibuja extends StatelessWidget {
  const _RutaQueSeDibuja({super.key, required this.puntos});

  final List<LatLng> puntos;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Movimiento.duracion(
        context,
        Duration(milliseconds: (300 * (puntos.length - 1)).clamp(600, 2400)),
      ),
      curve: Curves.easeInOut,
      builder: (context, t, _) => PolylineLayer(
        polylines: [
          Polyline(
            points: recorridoHasta(puntos, t),
            strokeWidth: 5,
            color: PaletaZonalia.azulBrillante.withValues(alpha: 0.9),
            borderStrokeWidth: 3,
            borderColor: Colors.white,
            strokeCap: StrokeCap.round,
            strokeJoin: StrokeJoin.round,
          ),
        ],
      ),
    );
  }
}

/// Tarjeta flotante con los filtros del mapa.
class _Filtros extends StatelessWidget {
  const _Filtros({
    required this.fecha,
    required this.zonaId,
    required this.filtrarPorZona,
    required this.total,
    required this.onFecha,
    required this.onZona,
  });

  final DateTime fecha;
  final int? zonaId;
  final bool filtrarPorZona;
  final int? total;
  final VoidCallback onFecha;
  final ValueChanged<int?> onZona;

  @override
  Widget build(BuildContext context) {
    final dia =
        '${fecha.day.toString().padLeft(2, '0')}/'
        '${fecha.month.toString().padLeft(2, '0')}/${fecha.year}';
    final esquema = Theme.of(context).colorScheme;
    return _Flotante(
      padding: const EdgeInsets.symmetric(
        horizontal: Espacio.m,
        vertical: Espacio.s,
      ),
      child: Wrap(
        spacing: Espacio.s,
        runSpacing: Espacio.s,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          MarcaTour(
            MarcasTour.mapaCalendario,
            child: ActionChip(
              key: const Key('filtro_fecha'),
              avatar: const Icon(Icons.calendar_month_rounded, size: 18),
              label: Text(dia),
              tooltip: 'Cambiar el día',
              onPressed: onFecha,
            ),
          ),
          if (filtrarPorZona)
            MarcaTour(
              MarcasTour.mapaZona,
              child: Container(
                padding: const EdgeInsets.only(left: Espacio.m),
                decoration: BoxDecoration(
                  border: Border.all(color: esquema.outlineVariant),
                  borderRadius: BorderRadius.circular(Radios.s),
                ),
                child: DropdownButton<int?>(
                  key: const Key('filtro_zona'),
                  value: zonaId,
                  underline: const SizedBox.shrink(),
                  borderRadius: BorderRadius.circular(Radios.m),
                  icon: const Icon(Icons.expand_more_rounded),
                  items: [
                    const DropdownMenuItem(child: Text('Todas las zonas')),
                    for (final zona in zonas.entries)
                      DropdownMenuItem(
                        value: zona.key,
                        child: Text(zona.value),
                      ),
                  ],
                  onChanged: onZona,
                ),
              ),
            ),
          if (total != null)
            Chip(
              key: const Key('total_puntos'),
              avatar: Icon(
                Icons.location_on_rounded,
                size: 18,
                color: esquema.primary,
              ),
              label: Text(total == 1 ? '1 entrega' : '$total entregas'),
            ),
        ],
      ),
    );
  }
}

/// Fondo de las piezas que flotan sobre el mapa: superficie casi opaca, borde fino
/// y sombra suave, igual que las tarjetas del resto de la app.
class _Flotante extends StatelessWidget {
  const _Flotante({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: padding ?? const EdgeInsets.all(Espacio.s),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(Radios.l),
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: Sombra.suave(tema.brightness),
      ),
      child: child,
    );
  }
}

/// Leyenda flotante con cuántas entregas hay de cada resultado.
class _Leyenda extends StatelessWidget {
  const _Leyenda({
    required this.entregadas,
    required this.fallidas,
    required this.conRecorrido,
  });

  final int entregadas;
  final int fallidas;
  final bool conRecorrido;

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    Widget fila(String estado, String nombre, int cuantas) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 18,
            height: 22,
            child: CustomPaint(
              painter: _PintorGota(PaletaZonalia.deEstado(estado)),
            ),
          ),
          const SizedBox(width: Espacio.s),
          Text(nombre, style: texto.bodySmall),
          const SizedBox(width: Espacio.s),
          Text(
            '$cuantas',
            style: texto.bodySmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
    return MarcaTour(
      MarcasTour.mapaLeyenda,
      child: _Flotante(
        key: const Key('leyenda_mapa'),
        padding: const EdgeInsets.fromLTRB(
          Espacio.m,
          Espacio.s,
          Espacio.m,
          Espacio.s,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            fila('entregado', 'Entregadas', entregadas),
            fila('fallido', 'No entregadas', fallidas),
            if (conRecorrido)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 18,
                      height: 4,
                      decoration: BoxDecoration(
                        color: PaletaZonalia.azulBrillante,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: Espacio.s),
                    Text('Tu recorrido', style: texto.bodySmall),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Acercar, alejar y ver todas las entregas.
class _Controles extends StatelessWidget {
  const _Controles({
    required this.onAcercar,
    required this.onAlejar,
    required this.onEncuadrar,
  });

  final VoidCallback onAcercar;
  final VoidCallback onAlejar;
  final VoidCallback? onEncuadrar;

  @override
  Widget build(BuildContext context) {
    Widget boton(Key key, IconData icono, String ayuda, VoidCallback? accion) =>
        IconButton(
          key: key,
          icon: Icon(icono),
          tooltip: ayuda,
          onPressed: accion,
        );
    return MarcaTour(
      MarcasTour.mapaControles,
      child: _Flotante(
        padding: const EdgeInsets.all(Espacio.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            boton(
              const Key('mapa_acercar'),
              Icons.add_rounded,
              'Acercar',
              onAcercar,
            ),
            boton(
              const Key('mapa_alejar'),
              Icons.remove_rounded,
              'Alejar',
              onAlejar,
            ),
            const Divider(height: 1, indent: 8, endIndent: 8),
            boton(
              const Key('mapa_encuadrar'),
              Icons.fit_screen_rounded,
              'Ver todas las entregas',
              onEncuadrar,
            ),
          ],
        ),
      ),
    );
  }
}

/// Medidas del pin (la punta de la gota es el lugar exacto de la entrega).
abstract final class PinMapa {
  static const double ancho = 48;
  static const double alto = 60;
}

/// Gota del pin: círculo arriba y punta abajo, con borde blanco y sombra.
class _PintorGota extends CustomPainter {
  const _PintorGota(this.color, {this.conSombraPiso = false});

  final Color color;
  final bool conSombraPiso;

  @override
  void paint(Canvas canvas, Size size) {
    final ancho = size.width;
    // Deja abajo un poco de aire para la sombra del piso.
    final alto = conSombraPiso ? size.height - 4 : size.height;
    final radio = ancho / 2 - 2;
    final centro = Offset(ancho / 2, radio + 2);
    final punta = Offset(ancho / 2, alto - 1);

    if (conSombraPiso) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(ancho / 2, size.height - 3),
          width: ancho * 0.36,
          height: 6,
        ),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
    }

    final gota = ui.Path.combine(
      PathOperation.union,
      ui.Path()..addOval(Rect.fromCircle(center: centro, radius: radio)),
      ui.Path()
        ..moveTo(centro.dx - radio * 0.72, centro.dy + radio * 0.69)
        ..quadraticBezierTo(ancho / 2, alto * 0.86, punta.dx, punta.dy)
        ..quadraticBezierTo(
          ancho / 2,
          alto * 0.86,
          centro.dx + radio * 0.72,
          centro.dy + radio * 0.69,
        )
        ..close(),
    );
    canvas.drawShadow(gota, Colors.black, 3, false);
    canvas.drawPath(gota, Paint()..color = color);
    canvas.drawPath(
      gota,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = ancho > 30 ? 2.5 : 1.5,
    );
  }

  @override
  bool shouldRepaint(_PintorGota anterior) =>
      anterior.color != color || anterior.conSombraPiso != conSombraPiso;
}

/// Pin de una entrega: gota con el color del resultado y, adentro, la palomita o el
/// tache; en el recorrido del repartidor, el número de orden. El primero y el último
/// llevan bandera. El elegido crece y late mientras su ficha está abierta.
class _Marcador extends StatelessWidget {
  const _Marcador({
    required this.punto,
    required this.onTap,
    this.numero,
    this.primero = false,
    this.ultimo = false,
    this.elegido = false,
  });

  final PuntoEntrega punto;
  final VoidCallback onTap;

  /// Orden de la entrega en el recorrido del repartidor; null = pin con ícono.
  final int? numero;
  final bool primero;
  final bool ultimo;
  final bool elegido;

  @override
  Widget build(BuildContext context) {
    final color = PaletaZonalia.deEstado(punto.resultado);
    final sobre = PaletaZonalia.textoSobre(color);
    final entregada = punto.resultado == 'entregado';
    const circulo = PinMapa.ancho - 4;
    final contenido = numero == null
        ? Icon(
            entregada ? Icons.check_rounded : Icons.close_rounded,
            color: sobre,
            size: 22,
          )
        : Text(
            '$numero',
            key: Key('numero_$numero'),
            style: TextStyle(
              color: sobre,
              fontWeight: FontWeight.w800,
              fontSize: numero! > 99 ? 12 : 15,
            ),
          );
    final pin = SizedBox(
      width: PinMapa.ancho,
      height: PinMapa.alto,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _PintorGota(color, conSombraPiso: true),
            ),
          ),
          Positioned(
            top: 2,
            left: 2,
            width: circulo,
            height: circulo,
            child: Center(child: contenido),
          ),
          if (primero || ultimo)
            Positioned(
              top: -4,
              right: -4,
              child: Container(
                key: Key(primero ? 'pin_inicio' : 'pin_fin'),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: Sombra.suave(Brightness.light),
                ),
                child: Icon(
                  primero ? Icons.flag_rounded : Icons.sports_score_rounded,
                  size: 14,
                  color: PaletaZonalia.azul,
                ),
              ),
            ),
        ],
      ),
    );
    return Semantics(
      button: true,
      label: numero == null
          ? 'Entrega ${punto.guia}, ${entregada ? 'entregada' : 'no entregada'}'
          : 'Entrega $numero, guía ${punto.guia}',
      child: GestureDetector(
        key: Key('marcador_${punto.guia}'),
        onTap: onTap,
        child: AnimatedScale(
          scale: elegido ? 1.2 : 1,
          duration: Movimiento.duracion(context, Duracion.media),
          curve: Curves.easeOutBack,
          alignment: Alignment.bottomCenter,
          child: Pulso(activo: elegido, child: pin),
        ),
      ),
    );
  }
}

/// Ficha de una entrega: guía, resultado, zona, hora y lugar, sin datos del
/// destinatario. "Centrar en el mapa" acerca el mapa a ese pin.
class _DetallePunto extends StatelessWidget {
  const _DetallePunto(this.punto, {this.numero, required this.total});

  final PuntoEntrega punto;
  final int? numero;
  final int total;

  @override
  Widget build(BuildContext context) {
    final hora =
        '${punto.registradaEn.hour.toString().padLeft(2, '0')}:'
        '${punto.registradaEn.minute.toString().padLeft(2, '0')}';
    final tema = Theme.of(context);
    final texto = tema.textTheme;
    final color = PaletaZonalia.deEstado(punto.resultado);
    final entregada = punto.resultado == 'entregado';
    Widget dato(IconData icono, String valor) => Padding(
      padding: const EdgeInsets.only(bottom: Espacio.s),
      child: Row(
        children: [
          Icon(icono, size: 20, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(width: Espacio.m),
          Expanded(child: Text(valor)),
        ],
      ),
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Espacio.xl,
          0,
          Espacio.xl,
          Espacio.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    PaletaZonalia.iconoDeEstado(punto.resultado),
                    color: color,
                  ),
                ),
                const SizedBox(width: Espacio.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Guía ${punto.guia}', style: texto.titleLarge),
                      if (numero != null)
                        Text(
                          'Entrega $numero de $total de tu recorrido',
                          style: texto.bodySmall,
                        ),
                    ],
                  ),
                ),
                ChipEstado(
                  estado: punto.resultado,
                  texto: entregada ? 'Entregado' : 'Fallido',
                ),
              ],
            ),
            const SizedBox(height: Espacio.l),
            dato(Icons.map_rounded, 'Zona ${punto.zona}'),
            dato(
              Icons.schedule_rounded,
              '${entregada ? 'Entregado' : 'Registrado como fallido'} a las '
              '$hora',
            ),
            dato(
              Icons.my_location_rounded,
              '${punto.latitud.toStringAsFixed(5)}, '
              '${punto.longitud.toStringAsFixed(5)}',
            ),
            const SizedBox(height: Espacio.s),
            OutlinedButton.icon(
              key: const Key('centrar_punto'),
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.center_focus_strong_rounded),
              label: const Text('Centrar en el mapa'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SinPuntos extends StatelessWidget {
  const _SinPuntos();

  @override
  Widget build(BuildContext context) {
    return Align(
      child: Padding(
        padding: const EdgeInsets.all(Espacio.xl),
        child: Aparecer(
          child: TarjetaZonalia(
            key: const Key('sin_puntos'),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.wrong_location_rounded,
                  size: 40,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: Espacio.m),
                const Text(
                  'Ese día no hay entregas con ubicación. Prueba con otro '
                  'día en el calendario.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
