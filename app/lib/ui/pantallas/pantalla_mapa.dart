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
/// Versión 1.2: los marcadores caen uno tras otro y la línea del recorrido se dibuja
/// en el orden de las entregas.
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

  void _verDetalle(PuntoEntrega punto) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => _DetallePunto(punto),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Filtros(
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
        if (_cargando) const LinearProgressIndicator(minHeight: 2),
        if (_error != null)
          MaterialBanner(
            key: const Key('error_mapa'),
            leading: const Icon(Icons.wifi_off),
            content: Text(_error!),
            actions: [
              TextButton(onPressed: _cargar, child: const Text('Reintentar')),
            ],
          ),
        Expanded(
          child: MarcaTour(
            MarcasTour.mapaMarcadores,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapa,
                  options: MapOptions(
                    initialCenter: centroAguascalientes,
                    initialZoom: 12,
                    minZoom: 10,
                    maxZoom: 18,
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
                      ),
                    if (_conRecorrido && _puntos.length > 1)
                      _RutaQueSeDibuja(
                        key: ValueKey(_enOrden.map((p) => p.guia).join()),
                        puntos: [
                          for (final p in _enOrden)
                            LatLng(p.latitud, p.longitud),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        for (final (i, punto) in _enOrden.indexed)
                          Marker(
                            point: LatLng(punto.latitud, punto.longitud),
                            width: 40,
                            height: 40,
                            alignment: _conRecorrido
                                ? Alignment.center
                                : Alignment.topCenter,
                            // Cada marcador cae desde arriba, uno tras otro.
                            child: Aparecer(
                              key: ValueKey(
                                'cae_${punto.guia}_$_fecha$_zonaId',
                              ),
                              indice: i,
                              desde: const Offset(0, -0.9),
                              child: _Marcador(
                                punto: punto,
                                numero: _conRecorrido ? i + 1 : null,
                                onTap: () => _verDetalle(punto),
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
                if (!_cargando && _error == null && _puntos.isEmpty)
                  const _SinPuntos(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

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
            color: PaletaZonalia.azulBrillante.withValues(alpha: 0.85),
            borderStrokeWidth: 2,
            borderColor: Colors.white,
          ),
        ],
      ),
    );
  }
}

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
    return Material(
      color: Theme.of(context).colorScheme.surface,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MarcaTour(
              MarcasTour.mapaCalendario,
              child: ActionChip(
                key: const Key('filtro_fecha'),
                avatar: const Icon(Icons.calendar_month_rounded, size: 18),
                label: Text(dia),
                onPressed: onFecha,
              ),
            ),
            if (filtrarPorZona)
              MarcaTour(
                MarcasTour.mapaZona,
                child: DropdownButton<int?>(
                  key: const Key('filtro_zona'),
                  value: zonaId,
                  underline: const SizedBox.shrink(),
                  borderRadius: BorderRadius.circular(12),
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
            if (total != null)
              Chip(
                key: const Key('total_puntos'),
                avatar: const Icon(Icons.place_rounded, size: 18),
                label: Text(total == 1 ? '1 entrega' : '$total entregas'),
              ),
            const _Leyenda(),
          ],
        ),
      ),
    );
  }
}

class _Leyenda extends StatelessWidget {
  const _Leyenda();

  @override
  Widget build(BuildContext context) {
    Widget item(Color color, String texto) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.place_rounded, color: color, size: 18),
        const SizedBox(width: 2),
        Text(texto, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
    return Wrap(
      spacing: 12,
      children: [
        item(PaletaZonalia.entregado, 'Entregado'),
        item(PaletaZonalia.fallido, 'Fallido'),
      ],
    );
  }
}

class _Marcador extends StatelessWidget {
  const _Marcador({required this.punto, required this.onTap, this.numero});

  final PuntoEntrega punto;
  final VoidCallback onTap;

  /// Orden de la entrega en el recorrido del repartidor; null = marcador de pin.
  final int? numero;

  @override
  Widget build(BuildContext context) {
    final color = PaletaZonalia.deEstado(punto.resultado);
    return Semantics(
      button: true,
      label: numero == null
          ? 'Entrega ${punto.guia}'
          : 'Entrega $numero, guía ${punto.guia}',
      child: GestureDetector(
        key: Key('marcador_${punto.guia}'),
        onTap: onTap,
        child: numero == null
            ? Icon(
                Icons.place_rounded,
                size: 40,
                color: color,
                shadows: const [Shadow(blurRadius: 4, color: Colors.black38)],
              )
            : Container(
                key: Key('numero_$numero'),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(blurRadius: 4, color: Colors.black38),
                  ],
                ),
                child: Text(
                  '$numero',
                  style: TextStyle(
                    color: PaletaZonalia.textoSobre(color),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
      ),
    );
  }
}

class _DetallePunto extends StatelessWidget {
  const _DetallePunto(this.punto);

  final PuntoEntrega punto;

  @override
  Widget build(BuildContext context) {
    final hora =
        '${punto.registradaEn.hour.toString().padLeft(2, '0')}:'
        '${punto.registradaEn.minute.toString().padLeft(2, '0')}';
    final texto = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Guía ${punto.guia}', style: texto.titleLarge),
              ),
              ChipEstado(
                estado: punto.resultado,
                texto: punto.resultado == 'entregado' ? 'Entregado' : 'Fallido',
              ),
            ],
          ),
          const SizedBox(height: Espacio.s),
          Text('Zona ${punto.zona} · ${punto.resultado} a las $hora'),
          const SizedBox(height: Espacio.xs),
          Text(
            '${punto.latitud.toStringAsFixed(5)}, '
            '${punto.longitud.toStringAsFixed(5)}',
            style: texto.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _SinPuntos extends StatelessWidget {
  const _SinPuntos();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.all(Espacio.l),
        child: Aparecer(
          child: TarjetaZonalia(
            key: const Key('sin_puntos'),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.wrong_location_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: Espacio.m),
                const Flexible(
                  child: Text(
                    'Ese día no hay entregas con ubicación. Prueba con otro '
                    'día en el calendario.',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
