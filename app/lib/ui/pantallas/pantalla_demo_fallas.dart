import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_demo.dart';

/// Demostración de fallas (#140): un botón por escenario para la presentación.
/// Solo el administrador la ve, y solo funciona si la API tiene DEMO_FALLAS=activado.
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
      return const Center(child: CircularProgressIndicator());
    }
    if (_apagada) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'La demostración de fallas está apagada. Se enciende solo el día de '
            'la presentación, con DEMO_FALLAS=activado en el .env de N1.',
            key: Key('demo_apagada'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Cada botón le pide al agente de la máquina del nodo que detenga, '
            'pause o levante su contenedor. Mira el efecto en Inicio, en la app '
            'del repartidor y en la bitácora.',
            style: tema.textTheme.bodyMedium,
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: tema.colorScheme.error)),
          ],
          const SizedBox(height: 12),
          for (final e in _escenarios)
            Card(
              key: Key('escenario_${e.nodo}'),
              margin: const EdgeInsets.symmetric(vertical: 6),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            e.titulo,
                            style: tema.textTheme.titleMedium,
                          ),
                        ),
                        Chip(label: Text(textoEstadoNodo(e.estado))),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(e.efecto),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        for (final accion in e.acciones)
                          FilledButton.tonal(
                            key: Key('demo_${e.nodo}_$accion'),
                            onPressed: _enCurso == null
                                ? () => _ejecutar(e, accion)
                                : null,
                            child: _enCurso == '${e.nodo}-$accion'
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(_textoAccion[accion] ?? accion),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
