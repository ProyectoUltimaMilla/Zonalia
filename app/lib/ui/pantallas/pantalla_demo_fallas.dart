import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_demo.dart';
import '../animacion/animacion.dart';
import '../componentes/componentes.dart';
import '../tema/tema_zonalia.dart';
import '../tour/marcas_tour.dart';

/// Demostración de fallas (#140): un botón por escenario para la presentación.
/// Solo el administrador la ve, y solo funciona si la API tiene DEMO_FALLAS=activado.
///
/// Versión 1.2: tablero tipo "control de misión" con una luz por nodo (verde arriba,
/// ámbar sin red, rojo caído) y botones grandes por acción.
class PantallaDemoFallas extends StatefulWidget {
  const PantallaDemoFallas({super.key});

  @override
  State<PantallaDemoFallas> createState() => _PantallaDemoFallasState();
}

/// Texto del botón de cada acción.
const _textoAccion = {
  'pausar': 'Cortar (pausar N3)',
  'reanudar': 'Reconectar (reanudar N3)',
  'detener': 'Tirar el nodo',
  'arrancar': 'Levantar el nodo',
};

/// Texto del estado del contenedor que manda el agente.
String textoEstadoNodo(String estado) => switch (estado) {
  'running' => 'Arriba',
  'paused' => 'Pausado (sin red)',
  'exited' => 'Caído',
  'sin_respuesta' => 'El agente no responde',
  _ => estado,
};

/// Color de la luz de cada estado del contenedor.
Color colorEstadoNodo(String estado) => switch (estado) {
  'running' => PaletaZonalia.entregado,
  'paused' => PaletaZonalia.enRuta,
  'exited' || 'sin_respuesta' => PaletaZonalia.fallido,
  _ => PaletaZonalia.pendiente,
};

/// Ícono de cada acción.
IconData iconoAccion(String accion) => switch (accion) {
  'pausar' => Icons.link_off_rounded,
  'reanudar' => Icons.link_rounded,
  'detener' => Icons.power_settings_new_rounded,
  'arrancar' => Icons.play_arrow_rounded,
  _ => Icons.bolt_rounded,
};

class _PantallaDemoFallasState extends State<PantallaDemoFallas> {
  late final ServicioDemo _servicio = ServicioDemo(context.read<ClienteApi>());
  List<EscenarioDemo> _escenarios = const [];
  bool _cargando = true;
  bool _apagada = false;
  String? _error;
  String? _enCurso;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    try {
      final escenarios = await _servicio.escenarios();
      if (!mounted) return;
      setState(() {
        _escenarios = escenarios;
        _apagada = false;
        _error = null;
      });
    } on ErrorApi catch (e) {
      if (!mounted) return;
      setState(() {
        _apagada = e.codigo == 404;
        _error = e.codigo == 404 ? null : e.mensaje;
      });
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _ejecutar(EscenarioDemo escenario, String accion) async {
    final seguro = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: Text('${_textoAccion[accion]} · ${escenario.nodo}'),
        content: Text(escenario.efecto),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirmar_demo'),
            onPressed: () => Navigator.of(contexto).pop(true),
            child: const Text('Hacerlo'),
          ),
        ],
      ),
    );
    if (seguro != true || !mounted) return;
    setState(() => _enCurso = '${escenario.nodo}-$accion');
    final mensajero = ScaffoldMessenger.of(context);
    try {
      final estado = await _servicio.ejecutar(escenario.nodo, accion);
      mensajero.showSnackBar(
        SnackBar(
          content: Text('${escenario.nodo}: ${textoEstadoNodo(estado)}'),
        ),
      );
    } on ErrorApi catch (e) {
      mensajero.showSnackBar(SnackBar(content: Text(e.mensaje)));
    } finally {
      if (mounted) setState(() => _enCurso = null);
    }
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    if (_cargando && _escenarios.isEmpty) {
      return const ListaEsqueleto(filas: 3, altoFila: 120);
    }
    if (_apagada) {
      return const EstadoVacio(
        icono: Icons.power_off_rounded,
        titulo: 'Demostración apagada',
        texto:
            'La demostración de fallas está apagada. Se enciende solo el día de '
            'la presentación, con DEMO_FALLAS=activado en el .env de N1.',
        accion: SizedBox(key: Key('demo_apagada')),
      );
    }
    final arriba = _escenarios.where((e) => e.estado == 'running').length;
    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView(
        padding: const EdgeInsets.all(Espacio.l),
        children: [
          Aparecer(
            child: DegradadoVivo(
              borderRadius: BorderRadius.circular(Radios.xl),
              child: Padding(
                padding: const EdgeInsets.all(Espacio.xl),
                child: Row(
                  children: [
                    const Icon(
                      Icons.satellite_alt_rounded,
                      color: Colors.white,
                      size: 40,
                    ),
                    const SizedBox(width: Espacio.l),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Control de misión',
                            style: tema.textTheme.headlineSmall?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: Espacio.xs),
                          Text(
                            'Cada botón le pide al agente de la máquina del nodo '
                            'que detenga, pause o levante su contenedor. Mira el '
                            'efecto en Inicio, en la app del repartidor y en la '
                            'bitácora.',
                            style: tema.textTheme.bodyMedium?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Espacio.l),
                    Column(
                      children: [
                        Text(
                          '$arriba/${_escenarios.length}',
                          style: tema.textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'arriba',
                          style: tema.textTheme.labelMedium?.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: Espacio.m),
            AvisoError(_error!, onReintentar: _cargar),
          ],
          const SizedBox(height: Espacio.l),
          MarcaTour(
            MarcasTour.demoEscenarios,
            child: Wrap(
              spacing: Espacio.l,
              runSpacing: Espacio.l,
              children: [
                for (final (i, e) in _escenarios.indexed)
                  SizedBox(
                    width: 380,
                    child: Aparecer(
                      indice: i + 1,
                      child: _TarjetaEscenario(
                        escenario: e,
                        enCurso: _enCurso,
                        onAccion: (accion) => _ejecutar(e, accion),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta de un nodo en el tablero: luz de estado, qué pasa y sus botones.
class _TarjetaEscenario extends StatelessWidget {
  const _TarjetaEscenario({
    required this.escenario,
    required this.enCurso,
    required this.onAccion,
  });

  final EscenarioDemo escenario;
  final String? enCurso;
  final ValueChanged<String> onAccion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = escenario;
    final color = colorEstadoNodo(e.estado);
    return TarjetaZonalia(
      key: Key('escenario_${e.nodo}'),
      colorBorde: e.estado == 'running' ? null : color,
      padding: const EdgeInsets.all(Espacio.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Pulso(
                activo: e.estado != 'running',
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.5),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: Espacio.m),
              Expanded(
                child: Text(e.titulo, style: tema.textTheme.titleMedium),
              ),
              ChipEstado(
                estado: switch (e.estado) {
                  'running' => 'entregado',
                  'paused' => 'en_ruta',
                  _ => 'fallido',
                },
                texto: textoEstadoNodo(e.estado),
              ),
            ],
          ),
          const SizedBox(height: Espacio.s),
          Text(
            e.efecto,
            style: tema.textTheme.bodyMedium?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Espacio.l),
          Wrap(
            spacing: Espacio.m,
            runSpacing: Espacio.s,
            children: [
              for (final accion in e.acciones)
                FilledButton.tonalIcon(
                  key: Key('demo_${e.nodo}_$accion'),
                  onPressed: enCurso == null ? () => onAccion(accion) : null,
                  icon: enCurso == '${e.nodo}-$accion'
                      ? const SizedBox(width: 28, child: PuntosDeCarga())
                      : Icon(iconoAccion(accion)),
                  label: Text(_textoAccion[accion] ?? accion),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
