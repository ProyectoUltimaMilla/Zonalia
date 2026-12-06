import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_asignacion.dart';
import '../../core/modelos/asignacion.dart';
import '../animacion/animacion.dart';
import '../componentes/componentes.dart';
import '../tema/tema_zonalia.dart';
import '../tour/marcas_tour.dart';

/// Asignación por zona (#40): el supervisor elige una zona, marca paquetes, elige un
/// repartidor de esa zona y los asigna. Cada paquete es un POST /asignaciones; la base
/// revisa la capacidad (procedimiento asignar_paquete, #11) y, si el repartidor se llena,
/// la API responde 409 y la pantalla lo muestra sin perder lo que ya se asignó.
class PantallaAsignacion extends StatefulWidget {
  const PantallaAsignacion({super.key});

  @override
  State<PantallaAsignacion> createState() => _PantallaAsignacionState();
}

class _PantallaAsignacionState extends State<PantallaAsignacion> {
  late final ServicioAsignacion _servicio = ServicioAsignacion(
    context.read<ClienteApi>(),
  );

  List<ZonaPorAsignar> _zonas = const [];
  List<PaquetePorAsignar> _paquetes = const [];
  List<RepartidorConCarga> _repartidores = const [];
  int? _zonaId;
  int? _repartidorId;
  final Set<int> _marcados = {};
  bool _cargando = true;
  bool _asignando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarZonas();
  }

  Future<void> _cargarZonas() async {
    try {
      final zonas = await _servicio.zonas();
      if (!mounted) return;
      setState(() => _zonas = zonas);
      if (zonas.isNotEmpty) await _elegirZona(zonas.first.zonaId);
    } on ErrorApi catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  /// Lee los paquetes y los repartidores de la zona. No borra el error a propósito:
  /// después de un 409 se recarga y el aviso debe seguir a la vista.
  Future<void> _cargarZona(int zonaId) async {
    final resultados = await Future.wait([
      _servicio.paquetes(zonaId),
      _servicio.repartidores(zonaId),
    ]);
    if (!mounted) return;
    setState(() {
      _paquetes = resultados[0] as List<PaquetePorAsignar>;
      _repartidores = resultados[1] as List<RepartidorConCarga>;
      _marcados.removeWhere((id) => !_paquetes.any((p) => p.paqueteId == id));
      if (!_repartidores.any((r) => r.usuarioId == _repartidorId)) {
        _repartidorId = null;
      }
    });
  }

  Future<void> _elegirZona(int zonaId) async {
    setState(() {
      _zonaId = zonaId;
      _marcados.clear();
      _repartidorId = null;
      _error = null;
      _cargando = true;
    });
    try {
      await _cargarZona(zonaId);
    } on ErrorApi catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _asignar() async {
    final zonaId = _zonaId;
    final repartidorId = _repartidorId;
    if (zonaId == null || repartidorId == null || _marcados.isEmpty) return;
    setState(() {
      _asignando = true;
      _error = null;
    });
    final mensajero = ScaffoldMessenger.of(context);
    var asignados = 0;
    String? error;
    // En el orden de la lista, uno por uno: si el repartidor se llena a la mitad,
    // los anteriores ya quedaron asignados y se avisa cuántos.
    for (final paquete in _paquetes.where(
      (p) => _marcados.contains(p.paqueteId),
    )) {
      try {
        await _servicio.asignar(zonaId, paquete.paqueteId, repartidorId);
        asignados++;
      } on ErrorApi catch (e) {
        error = e.mensaje;
        break;
      }
    }
    try {
      await _cargarZona(zonaId);
      final zonas = await _servicio
          .zonas(); // los números de cada zona cambiaron
      if (mounted) setState(() => _zonas = zonas);
    } on ErrorApi catch (e) {
      error ??= e.mensaje;
    }
    if (!mounted) return;
    setState(() {
      _asignando = false;
      _error = error;
    });
    if (asignados > 0) {
      mensajero.showSnackBar(
        SnackBar(
          content: Text(
            asignados == 1
                ? 'Se asignó 1 paquete'
                : 'Se asignaron $asignados paquetes',
          ),
        ),
      );
    }
  }

  void _marcarTodos(bool marcar) {
    setState(() {
      _marcados.clear();
      if (marcar) _marcados.addAll(_paquetes.map((p) => p.paqueteId));
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando && _zonas.isEmpty) {
      return const ListaEsqueleto();
    }
    final ancho = MediaQuery.sizeOf(context).width;
    final paquetes = _ListaPaquetes(
      paquetes: _paquetes,
      marcados: _marcados,
      alMarcar: (id, marcado) =>
          setState(() => marcado ? _marcados.add(id) : _marcados.remove(id)),
      alMarcarTodos: _marcarTodos,
    );
    final repartidores = _ListaRepartidores(
      repartidores: _repartidores,
      elegido: _repartidorId,
      alElegir: (id) => setState(() => _repartidorId = id),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: MarcaTour(
            MarcasTour.paquetesZonas,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, z) in _zonas.indexed)
                  Aparecer(
                    indice: i,
                    child: ChoiceChip(
                      key: Key('zona_${z.zonaId}'),
                      avatar: z.zonaId == _zonaId
                          ? null
                          : const Icon(Icons.place_rounded, size: 18),
                      label: Text('${z.nombre} (${z.porAsignar})'),
                      selected: z.zonaId == _zonaId,
                      onSelected: _asignando
                          ? null
                          : (_) => _elegirZona(z.zonaId),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AvisoError(
              _error!,
              key: const Key('error_asignacion'),
              icono: Icons.error_outline_rounded,
            ),
          ),
        if (_cargando) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: ancho >= 800
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: MarcaTour(
                        MarcasTour.paquetesLista,
                        child: paquetes,
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      flex: 2,
                      child: MarcaTour(
                        MarcasTour.paquetesRepartidor,
                        child: repartidores,
                      ),
                    ),
                  ],
                )
              : ListView(
                  children: [
                    SizedBox(
                      height: 360,
                      child: MarcaTour(
                        MarcasTour.paquetesLista,
                        child: paquetes,
                      ),
                    ),
                    const Divider(height: 1),
                    SizedBox(
                      height: 280,
                      child: MarcaTour(
                        MarcasTour.paquetesRepartidor,
                        child: repartidores,
                      ),
                    ),
                  ],
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: MarcaTour(
            MarcasTour.paquetesAsignar,
            child: FilledButton.icon(
              key: const Key('boton_asignar'),
              onPressed:
                  _asignando || _marcados.isEmpty || _repartidorId == null
                  ? null
                  : _asignar,
              icon: _asignando
                  ? const SizedBox(width: 36, child: PuntosDeCarga())
                  : const Icon(Icons.assignment_ind_rounded),
              label: Text(
                _marcados.length == 1
                    ? 'Asignar 1 paquete'
                    : 'Asignar ${_marcados.length} paquetes',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ListaPaquetes extends StatelessWidget {
  const _ListaPaquetes({
    required this.paquetes,
    required this.marcados,
    required this.alMarcar,
    required this.alMarcarTodos,
  });

  final List<PaquetePorAsignar> paquetes;
  final Set<int> marcados;
  final void Function(int id, bool marcado) alMarcar;
  final void Function(bool marcar) alMarcarTodos;

  @override
  Widget build(BuildContext context) {
    if (paquetes.isEmpty) {
      return const SingleChildScrollView(
        child: EstadoVacio(
          icono: Icons.task_alt_rounded,
          titulo: 'No hay paquetes por asignar',
          texto: 'Todo lo de esta zona ya tiene repartidor. Elige otra zona.',
        ),
      );
    }
    final todos = marcados.length == paquetes.length;
    return Column(
      children: [
        CheckboxListTile(
          key: const Key('marcar_todos'),
          title: Text('Paquetes por asignar (${paquetes.length})'),
          subtitle: Text('${marcados.length} seleccionados'),
          value: todos,
          onChanged: (v) => alMarcarTodos(v ?? false),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            itemCount: paquetes.length,
            itemBuilder: (context, i) {
              final p = paquetes[i];
              return CheckboxListTile(
                key: Key('paquete_${p.paqueteId}'),
                dense: true,
                value: marcados.contains(p.paqueteId),
                onChanged: (v) => alMarcar(p.paqueteId, v ?? false),
                secondary: const Icon(Icons.inventory_2_rounded),
                title: Text(p.guia),
                subtitle: Text('${p.colonia} · CP ${p.codigoPostal}'),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ListaRepartidores extends StatelessWidget {
  const _ListaRepartidores({
    required this.repartidores,
    required this.elegido,
    required this.alElegir,
  });

  final List<RepartidorConCarga> repartidores;
  final int? elegido;
  final void Function(int id) alElegir;

  @override
  Widget build(BuildContext context) {
    if (repartidores.isEmpty) {
      return const SingleChildScrollView(
        child: EstadoVacio(
          icono: Icons.person_off_rounded,
          titulo: 'No hay repartidores activos en la zona',
          texto: 'Da de alta o activa un repartidor de esta zona en Usuarios.',
        ),
      );
    }
    final tema = Theme.of(context);
    return RadioGroup<int>(
      groupValue: elegido,
      onChanged: (id) {
        if (id != null) alElegir(id);
      },
      child: ListView(
        children: [
          ListTile(
            title: Text('Repartidores', style: tema.textTheme.titleSmall),
          ),
          for (final r in repartidores)
            RadioListTile<int>(
              key: Key('repartidor_${r.usuarioId}'),
              value: r.usuarioId,
              secondary: AvatarIniciales(r.nombreCompleto),
              title: Text(r.nombreCompleto),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${r.cargaDelDia} de ${r.capacidadDiaria} hoy · '
                    '${r.libres} libres',
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(Radios.s),
                    child: LinearProgressIndicator(
                      minHeight: 6,
                      value: r.capacidadDiaria == 0
                          ? 1
                          : r.cargaDelDia / r.capacidadDiaria,
                      color: r.libres <= 0
                          ? PaletaZonalia.fallido
                          : PaletaZonalia.azulBrillante,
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

/// Círculo con las iniciales de una persona (lista de repartidores y de usuarios).
class AvatarIniciales extends StatelessWidget {
  const AvatarIniciales(this.nombre, {super.key, this.color});

  final String nombre;
  final Color? color;

  /// "Beatriz Loera" -> "BL"; "rep01" -> "R".
  static String iniciales(String nombre) {
    final partes = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty);
    return partes.take(2).map((p) => p.characters.first.toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final fondo = color ?? Theme.of(context).colorScheme.primaryContainer;
    return CircleAvatar(
      backgroundColor: fondo,
      foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
      child: Text(
        iniciales(nombre),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}
