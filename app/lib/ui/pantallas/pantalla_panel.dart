import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_panel.dart';
import '../../core/modelos/panel.dart';
import '../../estado/sesion.dart';
import '../animacion/animacion.dart';
import '../componentes/componentes.dart';
import '../tema/tema_zonalia.dart';
import '../tour/marcas_tour.dart';
import 'pantalla_importar.dart';

/// Panel de inicio (#43): cómo va el día en cada zona y, para el administrador, el
/// estado de los 4 nodos (#32). Se actualiza solo cada [intervalo].
///
/// Versión 1.2: encabezado de marca con degradado que se mueve, saludo y fecha,
/// nodos en tarjetas con texto amigable, 4 números que cuentan hasta su valor y
/// avance por zona con una barra partida por estado.
class PantallaPanel extends StatefulWidget {
  const PantallaPanel({
    super.key,
    this.intervalo = const Duration(seconds: 30),
  });

  /// El monitoreo mide cada minuto (#32); cada 30 s alcanza para ver un cambio pronto.
  final Duration intervalo;

  @override
  State<PantallaPanel> createState() => _PantallaPanelState();
}

class _PantallaPanelState extends State<PantallaPanel> {
  late final ServicioPanel _servicio = ServicioPanel(
    context.read<ClienteApi>(),
  );
  late final bool _esAdmin = context.read<Sesion>().rol == 'admin';
  Timer? _reloj;
  List<ResumenZona> _zonas = const [];
  List<EstadoNodo> _nodos = const [];
  DateTime? _actualizado;
  String? _error;
  String? _errorNodos;

  @override
  void initState() {
    super.initState();
    _cargar();
    _reloj = Timer.periodic(widget.intervalo, (_) => _cargar());
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  Future<void> _cargar() async {
    // Las dos consultas son independientes: si MongoDB (N4) no responde, las zonas
    // se siguen viendo, y al revés.
    await Future.wait([_cargarZonas(), if (_esAdmin) _cargarNodos()]);
  }

  Future<void> _cargarZonas() async {
    try {
      final zonas = await _servicio.resumen();
      if (!mounted) return;
      setState(() {
        _zonas = zonas;
        _error = null;
        _actualizado = DateTime.now();
      });
    } on ErrorApi catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    }
  }

  Future<void> _cargarNodos() async {
    try {
      final nodos = await _servicio.nodos();
      if (mounted) {
        setState(() {
          _nodos = nodos;
          _errorNodos = null;
        });
      }
    } on ErrorApi catch (e) {
      if (mounted) setState(() => _errorNodos = e.mensaje);
    }
  }

  /// Ya cargó y hoy no hay ningún paquete en ninguna zona.
  bool get _sinDatos => _zonas.every(
    (z) => z.porAsignar + z.asignados + z.entregados + z.fallidos == 0,
  );

  @override
  Widget build(BuildContext context) {
    final hora = _actualizado == null
        ? 'Cargando…'
        : 'Actualizado a las ${_hhmm(_actualizado!)} · se actualiza solo';
    final cargandoPrimeraVez = _actualizado == null && _error == null;
    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          Espacio.l,
          Espacio.l,
          Espacio.l,
          Espacio.xxl,
        ),
        children: [
          _Encabezado(hora: hora, nodos: _esAdmin ? _nodos : const []),
          if (_esAdmin) ...[
            const EncabezadoSeccion(
              'Nodos',
              icono: Icons.dns_rounded,
              subtitulo: 'Las 4 máquinas del sistema',
            ),
            MarcaTour(
              MarcasTour.inicioNodos,
              child: _errorNodos != null
                  ? AvisoError(_errorNodos!, onReintentar: _cargarNodos)
                  : Wrap(
                      spacing: Espacio.m,
                      runSpacing: Espacio.m,
                      children: [
                        for (final (i, n) in _nodos.indexed)
                          Aparecer(indice: i, child: _TarjetaNodo(n)),
                      ],
                    ),
            ),
          ],
          const SizedBox(height: Espacio.l),
          if (_error != null) ...[
            AvisoError(_error!, onReintentar: _cargarZonas),
            const SizedBox(height: Espacio.l),
          ],
          if (cargandoPrimeraVez)
            const _EsqueletoPanel()
          else if (_actualizado != null && _sinDatos)
            const _SinDatosHoy()
          else ...[
            MarcaTour(MarcasTour.inicioNumeros, child: _NumerosDelDia(_zonas)),
            const EncabezadoSeccion(
              'Avance por zona',
              icono: Icons.stacked_bar_chart_rounded,
              subtitulo: 'Entregas de hoy en cada una de las 5 zonas',
            ),
            MarcaTour(
              MarcasTour.inicioZonas,
              child: Column(
                children: [
                  for (final (i, z) in _zonas.indexed)
                    Aparecer(indice: i + 4, child: _FilaZona(z)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

const _dias = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];
const _meses = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

/// "Hoy, sábado 5 dic".
String fechaDeHoy(DateTime t) =>
    'Hoy, ${_dias[t.weekday - 1]} ${t.day} ${_meses[t.month - 1]}';

/// "Buenos días", "Buenas tardes" o "Buenas noches" según la hora.
String saludo(DateTime t) => t.hour < 12
    ? 'Buenos días'
    : t.hour < 19
    ? 'Buenas tardes'
    : 'Buenas noches';

/// Encabezado azul de marca con el degradado que se mueve (color shift).
class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.hora, required this.nodos});

  final String hora;
  final List<EstadoNodo> nodos;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final ahora = DateTime.now();
    final arriba = nodos.where((n) => n.estado == 'arriba').length;
    return Aparecer(
      child: DegradadoVivo(
        key: const Key('panel_encabezado'),
        borderRadius: BorderRadius.circular(Radios.xl),
        child: Padding(
          padding: const EdgeInsets.all(Espacio.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fechaDeHoy(ahora),
                style: textos.labelLarge?.copyWith(
                  color: PaletaZonalia.azulClaro,
                ),
              ),
              const SizedBox(height: Espacio.xs),
              Text(
                saludo(ahora),
                style: textos.headlineMedium?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: Espacio.s),
              Text(
                hora,
                key: const Key('panel_actualizado'),
                style: textos.bodySmall?.copyWith(color: Colors.white70),
              ),
              if (nodos.isNotEmpty) ...[
                const SizedBox(height: Espacio.l),
                Wrap(
                  spacing: Espacio.s,
                  runSpacing: Espacio.s,
                  children: [
                    _ChipBlanco(
                      icono: arriba == nodos.length
                          ? Icons.verified_rounded
                          : Icons.error_rounded,
                      texto: '$arriba de ${nodos.length} nodos arriba',
                    ),
                    for (final n in nodos)
                      _ChipBlanco(
                        icono: switch (n.estado) {
                          'arriba' => Icons.circle,
                          'caido' => Icons.cancel_rounded,
                          _ => Icons.help_rounded,
                        },
                        texto: n.nodo,
                        color: switch (n.estado) {
                          'arriba' => const Color(0xFF7CE08A),
                          'caido' => const Color(0xFFFF8A80),
                          _ => Colors.white54,
                        },
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ChipBlanco extends StatelessWidget {
  const _ChipBlanco({required this.icono, required this.texto, this.color});

  final IconData icono;
  final String texto;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Espacio.m, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(Radios.xl),
      border: Border.all(color: Colors.white24),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 14, color: color ?? Colors.white),
        const SizedBox(width: 6),
        Text(
          texto,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: Colors.white),
        ),
      ],
    ),
  );
}

/// Motivo técnico de la caída en palabras normales.
String motivoAmigable(String? motivo) {
  final m = (motivo ?? '').toLowerCase();
  if (m.contains('timeout')) return 'Tardó demasiado en contestar';
  if (m.contains('refused') || m.contains('operational')) {
    return 'No acepta conexiones';
  }
  if (m.contains('auth') || m.contains('password')) {
    return 'Rechazó la contraseña';
  }
  return 'No contesta';
}

/// Estado de un nodo en palabras: "Funcionando", "No responde desde 15:40"...
String textoNodo(EstadoNodo nodo) => switch (nodo.estado) {
  'arriba' => 'Funcionando',
  'caido' =>
    nodo.medidoEn == null
        ? 'No responde'
        : 'No responde desde ${_hhmm(nodo.medidoEn!)}',
  _ => 'Sin datos todavía',
};

class _TarjetaNodo extends StatelessWidget {
  const _TarjetaNodo(this.nodo);

  final EstadoNodo nodo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final (icono, color) = switch (nodo.estado) {
      'arriba' => (Icons.check_circle_rounded, PaletaZonalia.entregado),
      'caido' => (Icons.error_rounded, PaletaZonalia.fallido),
      _ => (Icons.help_rounded, PaletaZonalia.pendiente),
    };
    return SizedBox(
      width: 264,
      child: TarjetaZonalia(
        key: Key('nodo_${nodo.nodo}'),
        colorBorde: nodo.estado == 'caido' ? color : null,
        padding: const EdgeInsets.all(Espacio.m),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icono, color: color),
            ),
            const SizedBox(width: Espacio.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nombresNodo[nodo.nodo] ?? nodo.nodo,
                    style: tema.textTheme.titleSmall,
                  ),
                  Text(
                    textoNodo(nodo),
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: nodo.estado == 'caido' ? color : null,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (nodo.estado == 'caido')
                    Text(
                      motivoAmigable(nodo.detalle),
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Los 4 números grandes del día, con el color fijo de cada estado.
class _NumerosDelDia extends StatelessWidget {
  const _NumerosDelDia(this.zonas);

  final List<ResumenZona> zonas;

  int _suma(int Function(ResumenZona) campo) =>
      zonas.fold(0, (total, z) => total + campo(z));

  @override
  Widget build(BuildContext context) {
    final entregados = _suma((z) => z.entregados);
    final asignados = _suma((z) => z.asignados);
    final porcentaje = asignados == 0
        ? 0
        : (entregados * 100 / asignados).round();
    final numeros = [
      (
        'entregados',
        'Entregados',
        entregados,
        PaletaZonalia.entregado,
        Icons.check_circle_rounded,
        '$porcentaje % de lo asignado hoy',
      ),
      (
        'en_ruta',
        'En ruta',
        _suma((z) => z.enRuta),
        PaletaZonalia.enRuta,
        Icons.local_shipping_rounded,
        'En camino con su repartidor',
      ),
      (
        'fallidos',
        'Fallidos',
        _suma((z) => z.fallidos),
        PaletaZonalia.fallido,
        Icons.cancel_rounded,
        'Cada uno con su motivo',
      ),
      (
        'por_asignar',
        'Por asignar',
        _suma((z) => z.porAsignar),
        PaletaZonalia.pendiente,
        Icons.inventory_2_rounded,
        'Esperan repartidor',
      ),
    ];
    return LayoutBuilder(
      builder: (context, espacio) {
        // 4 en fila en escritorio; 2 y 2 en el teléfono.
        final porFila = espacio.maxWidth >= 640 ? 4 : 2;
        final ancho = (espacio.maxWidth - Espacio.m * (porFila - 1)) / porFila;
        return Wrap(
          spacing: Espacio.m,
          runSpacing: Espacio.m,
          children: [
            for (final (i, (clave, texto, valor, color, icono, contexto))
                in numeros.indexed)
              SizedBox(
                width: ancho,
                child: Aparecer(
                  indice: i + 1,
                  child: _Numero(
                    clave: clave,
                    texto: texto,
                    valor: valor,
                    color: color,
                    icono: icono,
                    contexto: contexto,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Numero extends StatelessWidget {
  const _Numero({
    required this.clave,
    required this.texto,
    required this.valor,
    required this.color,
    required this.icono,
    required this.contexto,
  });

  final String clave;
  final String texto;
  final int valor;
  final Color color;
  final IconData icono;
  final String contexto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return TarjetaZonalia(
      key: Key('numero_$clave'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(Radios.m),
                ),
                child: Icon(icono, color: color, size: 20),
              ),
              const SizedBox(width: Espacio.s),
              Flexible(child: Text(texto, style: tema.textTheme.titleSmall)),
            ],
          ),
          const SizedBox(height: Espacio.m),
          NumeroAnimado(
            valor,
            style: tema.textTheme.displaySmall?.copyWith(
              color: color == PaletaZonalia.enRuta
                  ? const Color(0xFFB87800)
                  : color,
            ),
          ),
          const SizedBox(height: Espacio.xs),
          Text(
            contexto,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: tema.textTheme.bodySmall?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Lo que se ve cuando hoy todavía no hay paquetes: qué hacer y un botón para hacerlo.
class _SinDatosHoy extends StatelessWidget {
  const _SinDatosHoy();

  @override
  Widget build(BuildContext context) {
    return TarjetaZonalia(
      key: const Key('panel_sin_datos'),
      child: EstadoVacio(
        icono: Icons.inbox_rounded,
        titulo: 'Todavía no hay paquetes hoy',
        texto:
            'Importa el manifiesto de J&T del día y los paquetes se reparten '
            'solos en las 5 zonas.',
        accion: MarcaTour(
          MarcasTour.inicioImportar,
          child: FilledButton.icon(
            key: const Key('boton_importar_manifiesto'),
            icon: const Icon(Icons.upload_file_rounded),
            label: const Text('Importar manifiesto'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('Manifiesto')),
                  body: const PantallaImportar(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilaZona extends StatelessWidget {
  const _FilaZona(this.zona);

  final ResumenZona zona;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final asignadosSinSalir =
        (zona.asignados - zona.entregados - zona.fallidos - zona.enRuta).clamp(
          0,
          zona.asignados,
        );
    return TarjetaZonalia(
      key: Key('zona_panel_${zona.zonaId}'),
      margin: const EdgeInsets.only(bottom: Espacio.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(zona.nombre, style: tema.textTheme.titleSmall),
              ),
              Text(
                '${(zona.avance * 100).round()} %',
                style: tema.textTheme.titleSmall?.copyWith(
                  color: PaletaZonalia.entregado,
                ),
              ),
            ],
          ),
          const SizedBox(height: Espacio.s),
          BarraSegmentada(
            partes: [
              (zona.entregados, PaletaZonalia.entregado),
              (zona.fallidos, PaletaZonalia.fallido),
              (zona.enRuta, PaletaZonalia.enRuta),
              (asignadosSinSalir, PaletaZonalia.pendiente),
              (
                zona.porAsignar,
                PaletaZonalia.pendiente.withValues(alpha: 0.35),
              ),
            ],
          ),
          const SizedBox(height: Espacio.s),
          Text(
            '${zona.entregados} entregados · ${zona.fallidos} fallidos · '
            '${zona.enRuta} en ruta · ${zona.porAsignar} por asignar',
            style: tema.textTheme.bodySmall?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Esqueleto de Inicio mientras llega el primer resumen.
class _EsqueletoPanel extends StatelessWidget {
  const _EsqueletoPanel();

  @override
  Widget build(BuildContext context) => Brillo(
    key: const Key('panel_cargando'),
    child: Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 2; i++) ...[
              if (i > 0) const SizedBox(width: Espacio.m),
              const Expanded(child: Esqueleto(alto: 120, radio: Radios.l)),
            ],
          ],
        ),
        const SizedBox(height: Espacio.xl),
        for (var i = 0; i < 3; i++) ...[
          const Esqueleto(alto: 72, radio: Radios.l),
          const SizedBox(height: Espacio.m),
        ],
      ],
    ),
  );
}
