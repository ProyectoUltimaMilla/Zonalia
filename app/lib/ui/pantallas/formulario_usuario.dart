import 'package:flutter/material.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_usuarios.dart';
import '../../core/modelos/usuario.dart';
import '../tema/tema_zonalia.dart';
import '../tour/ayuda_pantalla.dart';
import '../tour/marcas_tour.dart';
import '../tour/tour_guiado.dart';

/// Alta (sin [usuario]) o edición (con [usuario]) de un usuario (#38).
/// Las reglas son las mismas que valida la API (#28), para avisar antes de enviar.
class FormularioUsuario extends StatefulWidget {
  const FormularioUsuario({
    super.key,
    required this.servicio,
    required this.zonas,
    this.usuario,
  });

  final ServicioUsuarios servicio;
  final List<Zona> zonas;
  final Usuario? usuario;

  @override
  State<FormularioUsuario> createState() => _FormularioUsuarioState();
}

class _FormularioUsuarioState extends State<FormularioUsuario> {
  final _formulario = GlobalKey<FormState>();
  late final _nombreUsuario = TextEditingController(
    text: widget.usuario?.nombreUsuario,
  );
  late final _nombreCompleto = TextEditingController(
    text: widget.usuario?.nombreCompleto,
  );
  final _contrasena = TextEditingController();
  late final _capacidad = TextEditingController(
    text: '${widget.usuario?.capacidadDiaria ?? 60}',
  );
  late String _rol = widget.usuario?.rol ?? 'repartidor';
  late int? _zonaId = widget.usuario?.zonaId;
  late bool _activo = widget.usuario?.activo ?? true;
  bool _guardando = false;
  String? _error;

  bool get _esAlta => widget.usuario == null;

  @override
  void dispose() {
    for (final c in [
      _nombreUsuario,
      _nombreCompleto,
      _contrasena,
      _capacidad,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<bool> _confirmar(String titulo, String texto, String accion) async {
    final respuesta = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexto, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('boton_confirmar_dialogo'),
            onPressed: () => Navigator.pop(contexto, true),
            child: Text(accion),
          ),
        ],
      ),
    );
    return respuesta ?? false;
  }

  Map<String, dynamic> _datos() {
    final repartidor = _rol == 'repartidor';
    final nombreCompleto = _nombreCompleto.text;
    if (_esAlta) {
      return {
        'nombre_usuario': _nombreUsuario.text.trim(),
        'nombre_completo': nombreCompleto,
        'contrasena': _contrasena.text,
        'rol': _rol,
        if (repartidor) 'zona_id': _zonaId,
        if (repartidor) 'capacidad_diaria': int.parse(_capacidad.text),
      };
    }
    final original = widget.usuario!;
    return {
      if (nombreCompleto != original.nombreCompleto)
        'nombre_completo': nombreCompleto,
      if (_contrasena.text.isNotEmpty) 'contrasena': _contrasena.text,
      if (_activo != original.activo) 'activo': _activo,
      if (repartidor && _zonaId != original.zonaId) 'zona_id': _zonaId,
      if (repartidor && int.parse(_capacidad.text) != original.capacidadDiaria)
        'capacidad_diaria': int.parse(_capacidad.text),
    };
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    final datos = _datos();
    if (!_esAlta && datos.isEmpty) {
      Navigator.pop(context);
      return;
    }
    if (datos['activo'] == false &&
        !await _confirmar(
          '¿Dar de baja a ${widget.usuario!.nombreUsuario}?',
          'Ya no podrá iniciar sesión. Sus entregas y su historial se '
              'conservan, y puedes reactivarlo después.',
          'Dar de baja',
        )) {
      return;
    }
    if (_esAlta &&
        !await _confirmar(
          '¿Dar de alta a ${datos['nombre_usuario']}?',
          'Rol: ${roles[_rol]}. Entrégale su contraseña en persona, nunca por '
              'mensaje.',
          'Dar de alta',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final usuario = _esAlta
          ? await widget.servicio.crear(datos)
          : await widget.servicio.actualizar(widget.usuario!.usuarioId, datos);
      if (mounted) Navigator.pop(context, usuario);
    } on ErrorApi catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repartidor = _rol == 'repartidor';
    final zonaOriginal = widget.usuario?.zonaId;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _esAlta ? 'Nuevo usuario' : 'Editar ${widget.usuario!.nombreUsuario}',
        ),
        actions: const [BotonAyuda(pantalla: AyudaPantalla.formularioUsuario)],
      ),
      body: Form(
        key: _formulario,
        child: ListView(
          padding: const EdgeInsets.all(Espacio.l),
          children: [
            MarcaTour(
              MarcasInternas.usuarioDatos,
              child: Column(
                children: [
                  TextFormField(
                    key: const Key('campo_nombre_usuario'),
                    controller: _nombreUsuario,
                    enabled: _esAlta,
                    decoration: const InputDecoration(
                      labelText: 'Usuario',
                      prefixIcon: Icon(Icons.alternate_email_rounded),
                      helperText:
                          'Minúsculas, números, punto o guion bajo (3 a 30)',
                      border: OutlineInputBorder(),
                    ),
                    validator: _esAlta ? validarNombreUsuario : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('campo_nombre_completo'),
                    controller: _nombreCompleto,
                    decoration: const InputDecoration(
                      labelText: 'Nombre completo',
                      prefixIcon: Icon(Icons.badge_rounded),
                      border: OutlineInputBorder(),
                    ),
                    validator: validarNombreCompleto,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('campo_contrasena_nueva'),
                    controller: _contrasena,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: _esAlta ? 'Contraseña' : 'Nueva contraseña',
                      prefixIcon: const Icon(Icons.lock_rounded),
                      helperText: _esAlta
                          ? '10 caracteres o más'
                          : 'Déjala vacía para no cambiarla',
                      border: const OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        validarContrasenaNueva(v, obligatoria: _esAlta),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            MarcaTour(
              MarcasInternas.usuarioRol,
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    key: const Key('campo_rol'),
                    initialValue: _rol,
                    decoration: const InputDecoration(
                      labelText: 'Rol',
                      prefixIcon: Icon(Icons.admin_panel_settings_rounded),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final r in roles.entries)
                        DropdownMenuItem(value: r.key, child: Text(r.value)),
                    ],
                    // El rol no se cambia después: la API (#28) no lo permite.
                    onChanged: _esAlta
                        ? (v) => setState(() => _rol = v!)
                        : null,
                  ),
                  if (repartidor) ...[
                    const SizedBox(height: 16),
                    DropdownButtonFormField<int>(
                      key: const Key('campo_zona'),
                      initialValue: _zonaId,
                      decoration: const InputDecoration(
                        labelText: 'Zona',
                        prefixIcon: Icon(Icons.place_rounded),
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        if (zonaOriginal != null &&
                            !widget.zonas.any((z) => z.zonaId == zonaOriginal))
                          DropdownMenuItem(
                            value: zonaOriginal,
                            enabled: false,
                            child: Text('Zona $zonaOriginal (inactiva)'),
                          ),
                        for (final z in widget.zonas)
                          DropdownMenuItem(
                            value: z.zonaId,
                            child: Text(z.nombre),
                          ),
                      ],
                      onChanged: (v) => setState(() => _zonaId = v),
                      validator: (v) => v == null ? 'Elige la zona' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('campo_capacidad'),
                      controller: _capacidad,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Paquetes por día',
                        prefixIcon: Icon(Icons.inventory_2_rounded),
                        border: OutlineInputBorder(),
                      ),
                      validator: validarCapacidad,
                    ),
                  ],
                ],
              ),
            ),
            if (!_esAlta) ...[
              const SizedBox(height: 8),
              MarcaTour(
                MarcasInternas.usuarioActivo,
                child: SwitchListTile(
                  key: const Key('interruptor_activo'),
                  title: const Text('Activo'),
                  subtitle: Text(
                    _activo ? 'Puede iniciar sesión' : 'Dado de baja',
                  ),
                  value: _activo,
                  onChanged: (v) => setState(() => _activo = v),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(
                _error!,
                key: const Key('error_usuario'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            MarcaTour(
              MarcasInternas.usuarioGuardar,
              child: FilledButton.icon(
                key: const Key('boton_guardar_usuario'),
                onPressed: _guardando ? null : _guardar,
                icon: Icon(
                  _esAlta ? Icons.person_add_alt_1_rounded : Icons.save_rounded,
                ),
                label: Text(_esAlta ? 'Dar de alta' : 'Guardar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String? validarNombreUsuario(String? valor) {
  final texto = valor?.trim() ?? '';
  if (!RegExp(r'^[a-z0-9_.]{3,30}$').hasMatch(texto)) {
    return 'De 3 a 30: minúsculas, números, punto o guion bajo';
  }
  return null;
}

String? validarNombreCompleto(String? valor) {
  final largo = valor?.runes.length ?? 0;
  if (largo < 3) return 'Escribe el nombre completo';
  if (largo > 120) return 'Máximo 120 caracteres';
  return null;
}

String? validarContrasenaNueva(String? valor, {required bool obligatoria}) {
  final texto = valor ?? '';
  if (texto.isEmpty) return obligatoria ? 'Escribe una contraseña' : null;
  final largo = texto.runes.length;
  if (largo < 10) return 'Mínimo 10 caracteres';
  if (largo > 128) return 'Máximo 128 caracteres';
  return null;
}

String? validarCapacidad(String? valor) {
  final numero = int.tryParse(valor ?? '');
  if (numero == null || numero < 1 || numero > 200) return 'Entre 1 y 200';
  return null;
}
