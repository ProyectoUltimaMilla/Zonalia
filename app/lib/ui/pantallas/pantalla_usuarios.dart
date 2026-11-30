import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_usuarios.dart';
import '../../core/modelos/usuario.dart';
import 'formulario_usuario.dart';

/// Usuarios y repartidores (#38): lista con búsqueda, alta, edición y baja.
class PantallaUsuarios extends StatefulWidget {
  const PantallaUsuarios({super.key});

  @override
  State<PantallaUsuarios> createState() => _PantallaUsuariosState();
}

class _PantallaUsuariosState extends State<PantallaUsuarios> {
  late final ServicioUsuarios _servicio = ServicioUsuarios(
    context.read<ClienteApi>(),
  );
  List<Usuario> _usuarios = const [];
  List<Zona> _zonas = const [];
  String _busqueda = '';
  String? _rol;
  bool _cargando = true;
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
      final resultados = await Future.wait([
        _servicio.listar(),
        _servicio.zonas(),
      ]);
      _usuarios = resultados[0] as List<Usuario>;
      _zonas = resultados[1] as List<Zona>;
    } on ErrorApi catch (e) {
      _error = e.mensaje;
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  List<Usuario> get _filtrados {
    final texto = _busqueda.trim().toLowerCase();
    return [
      for (final u in _usuarios)
        if ((_rol == null || u.rol == _rol) &&
            (texto.isEmpty ||
                u.nombreCompleto.toLowerCase().contains(texto) ||
                u.nombreUsuario.contains(texto)))
          u,
    ];
  }

  String _nombreZona(int? id) =>
      _zonas.where((z) => z.zonaId == id).map((z) => z.nombre).firstOrNull ??
      'Zona $id';

  Future<void> _abrirFormulario([Usuario? usuario]) async {
    final guardado = await Navigator.of(context).push<Usuario>(
      MaterialPageRoute(
        builder: (_) => FormularioUsuario(
          servicio: _servicio,
          zonas: _zonas,
          usuario: usuario,
        ),
      ),
    );
    if (guardado == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          usuario == null
              ? 'Se dio de alta a ${guardado.nombreUsuario}.'
              : 'Se guardaron los cambios de ${guardado.nombreUsuario}.',
        ),
      ),
    );
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('boton_nuevo_usuario'),
        onPressed: _cargando ? null : _abrirFormulario,
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Nuevo usuario'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              key: const Key('campo_busqueda'),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Buscar por nombre o usuario',
                border: OutlineInputBorder(),
              ),
              onChanged: (valor) => setState(() => _busqueda = valor),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final entrada in {null: 'Todos', ...roles}.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entrada.value),
                      selected: _rol == entrada.key,
                      onSelected: (_) => setState(() => _rol = entrada.key),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(child: _lista()),
        ],
      ),
    );
  }

  Widget _lista() {
    if (_cargando) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _cargar, child: const Text('Reintentar')),
          ],
        ),
      );
    }
    final usuarios = _filtrados;
    if (usuarios.isEmpty) {
      return const Center(child: Text('No hay usuarios con ese filtro.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: usuarios.length,
      itemBuilder: (context, i) {
        final u = usuarios[i];
        final detalle = [
          '@${u.nombreUsuario}',
          roles[u.rol] ?? u.rol,
          if (u.esRepartidor) _nombreZona(u.zonaId),
          if (u.esRepartidor) '${u.capacidadDiaria} paquetes al día',
        ].join(' · ');
        return ListTile(
          key: Key('usuario_${u.usuarioId}'),
          enabled: true,
          leading: CircleAvatar(
            child: Icon(u.activo ? Icons.person : Icons.person_off_outlined),
          ),
          title: Text(
            u.nombreCompleto,
            style: u.activo
                ? null
                : const TextStyle(decoration: TextDecoration.lineThrough),
          ),
          subtitle: Text(detalle),
          trailing: u.activo ? null : const Chip(label: Text('Baja')),
          onTap: () => _abrirFormulario(u),
        );
      },
    );
  }
}
