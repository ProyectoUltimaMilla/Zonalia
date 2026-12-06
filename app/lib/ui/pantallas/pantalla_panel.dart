import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_panel.dart';
import '../../core/modelos/panel.dart';
import '../../estado/sesion.dart';
import '../tema/tema_zonalia.dart';
import 'pantalla_importar.dart';

/// Panel de inicio (#43): cómo va el día en cada zona y, para el administrador, el
/// estado de los 4 nodos (#32). Se actualiza solo cada [intervalo].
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
    final tema = Theme.of(context);
    final hora = _actualizado == null
        ? 'Cargando…'
        : 'Actualizado a las ${_hhmm(_actualizado!)} · se actualiza solo';
    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            hora,
            key: const Key('panel_actualizado'),
            style: tema.textTheme.bodySmall,
          ),
          if (_esAdmin) ...[
            const SizedBox(height: 16),
            Text('Nodos', style: tema.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (_errorNodos != null)
              _Aviso(_errorNodos!)
            else
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [for (final n in _nodos) _TarjetaNodo(n)],
              ),
          ],
          const SizedBox(height: 16),
          if (_error != null) _Aviso(_error!),
          if (_actualizado != null && _sinDatos)
            const _SinDatosHoy()
          else ...[
            _NumerosDelDia(_zonas),
            const SizedBox(height: 24),
            Text('Entregas de hoy por zona', style: tema.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final z in _zonas) _FilaZona(z),
          ],
        ],
      ),
    );
  }
}

String _hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

class _TarjetaNodo extends StatelessWidget {
  const _TarjetaNodo(this.nodo);

  final EstadoNodo nodo;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final (icono, color, texto) = switch (nodo.estado) {
      'arriba' => (Icons.check_circle, PaletaZonalia.entregado, 'Arriba'),
      'caido' => (Icons.error, esquema.error, 'Caído'),
      _ => (Icons.help_outline, esquema.outline, 'Sin datos'),
    };
    return SizedBox(
      width: 220,
      child: Card(
        key: Key('nodo_${nodo.nodo}'),
        child: ListTile(
          leading: Icon(icono, color: color),
          title: Text(nombresNodo[nodo.nodo] ?? nodo.nodo),
          subtitle: Text(
            [
              texto,
              if (nodo.detalle != null) nodo.detalle!,
              if (nodo.medidoEn != null) _hhmm(nodo.medidoEn!),
            ].join(' · '),
          ),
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
    final numeros = [
      (
        'entregados',
        'Entregados',
        _suma((z) => z.entregados),
        PaletaZonalia.entregado,
        Icons.check_circle,
      ),
      (
        'en_ruta',
        'En ruta',
        _suma((z) => z.enRuta),
        PaletaZonalia.enRuta,
        Icons.local_shipping,
      ),
      (
        'fallidos',
        'Fallidos',
        _suma((z) => z.fallidos),
        PaletaZonalia.fallido,
        Icons.cancel,
      ),
      (
        'por_asignar',
        'Por asignar',
        _suma((z) => z.porAsignar),
        PaletaZonalia.pendiente,
        Icons.inventory_2,
      ),
    ];
    return LayoutBuilder(
      builder: (context, espacio) {
        // 4 en fila en escritorio; 2 y 2 en el teléfono.
        final porFila = espacio.maxWidth >= 640 ? 4 : 2;
        final ancho = (espacio.maxWidth - 12 * (porFila - 1)) / porFila;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (clave, texto, valor, color, icono) in numeros)
              SizedBox(
                width: ancho,
                child: _Numero(
                  clave: clave,
                  texto: texto,
                  valor: valor,
                  color: color,
                  icono: icono,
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
  });

  final String clave;
  final String texto;
  final int valor;
  final Color color;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      key: Key('numero_$clave'),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icono, color: color, size: 20),
                const SizedBox(width: 6),
                Flexible(child: Text(texto, style: tema.textTheme.titleSmall)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '$valor',
              style: tema.textTheme.displaySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lo que se ve cuando hoy todavía no hay paquetes: qué hacer y un botón para hacerlo.
class _SinDatosHoy extends StatelessWidget {
  const _SinDatosHoy();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      key: const Key('panel_sin_datos'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 56,
              color: tema.colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Todavía no hay paquetes hoy',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            const Text(
              'Importa el manifiesto de J&T del día y los paquetes se reparten '
              'solos en las 5 zonas.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('boton_importar_manifiesto'),
              icon: const Icon(Icons.upload_file_outlined),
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
          ],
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
    return Card(
      key: Key('zona_panel_${zona.zonaId}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(zona.nombre, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              '${zona.entregados} entregados · ${zona.fallidos} fallidos · '
              '${zona.enRuta} en ruta · ${zona.porAsignar} por asignar',
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: zona.avance,
              color: PaletaZonalia.entregado,
            ),
          ],
        ),
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.errorContainer,
    child: ListTile(
      leading: const Icon(Icons.warning_amber),
      title: Text(texto),
    ),
  );
}
