import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_auth.dart';
import '../../estado/sesion.dart';
import '../marca/logo_zonalia.dart';
import '../tema/tema_zonalia.dart';

/// Pantalla de inicio de sesión (#23). Valida, muestra la carga y los errores,
/// y al entrar guarda el token y el rol en la Sesion; app.dart decide qué abrir.
class PantallaLogin extends StatefulWidget {
  const PantallaLogin({super.key, this.servicio});

  /// Las pruebas pasan un servicio con un cliente falso.
  final ServicioAuth? servicio;

  @override
  State<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends State<PantallaLogin> {
  final _formulario = GlobalKey<FormState>();
  final _usuario = TextEditingController();
  final _contrasena = TextEditingController();
  late final ServicioAuth _servicio =
      widget.servicio ?? ServicioAuth(context.read<ClienteApi>());
  bool _cargando = false;
  bool _ocultar = true;
  String? _error;

  @override
  void dispose() {
    _usuario.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final credenciales = await _servicio.iniciarSesion(
        _usuario.text.trim(),
        _contrasena.text,
      );
      if (!mounted) return;
      context.read<Sesion>().iniciar(credenciales.token, credenciales.rol);
    } on ErrorApi catch (error) {
      _error = error.codigo == 401
          ? 'Usuario o contraseña incorrectos.'
          : error.mensaje;
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  /// Frase de la marca: en el login de teléfono y en el panel azul de escritorio.
  static const frase = 'Cada paquete, en su zona.';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, espacio) {
          // Escritorio y web anchos: panel de marca a la izquierda y la tarjeta del
          // formulario centrada a la derecha. Teléfono: todo en una columna.
          if (espacio.maxWidth >= 900) {
            return Row(
              children: [
                const Expanded(child: _PanelMarca()),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(32),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Card(
                          key: const Key('tarjeta_login'),
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: _campos(context, conLogo: false),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: _campos(context, conLogo: true),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _campos(BuildContext context, {required bool conLogo}) {
    final tema = Theme.of(context);
    return Form(
      key: _formulario,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (conLogo) ...[
            // Espacio amplio: el logo dinámico pone el logo completo.
            const SizedBox(height: 180, child: LogoZonalia(alto: 180)),
            const SizedBox(height: 8),
            Text(
              frase,
              key: const Key('frase_login'),
              textAlign: TextAlign.center,
              style: tema.textTheme.titleMedium?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 32),
          ] else ...[
            Text('Iniciar sesión', style: tema.textTheme.headlineSmall),
            const SizedBox(height: 24),
          ],
          TextFormField(
            key: const Key('campo_usuario'),
            controller: _usuario,
            enabled: !_cargando,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username],
            decoration: const InputDecoration(
              labelText: 'Usuario',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: validarUsuario,
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: const Key('campo_contrasena'),
            controller: _contrasena,
            enabled: !_cargando,
            obscureText: _ocultar,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _entrar(),
            decoration: InputDecoration(
              labelText: 'Contraseña',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _ocultar ? 'Mostrar' : 'Ocultar',
                icon: Icon(_ocultar ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _ocultar = !_ocultar),
              ),
            ),
            validator: validarContrasena,
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(
              _error!,
              key: const Key('mensaje_error'),
              style: TextStyle(color: tema.colorScheme.error),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('boton_entrar'),
            onPressed: _cargando ? null : _entrar,
            child: _cargando
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Entrar'),
          ),
        ],
      ),
    );
  }
}

/// Panel azul de escritorio: logo completo en blanco y la frase de la marca.
class _PanelMarca extends StatelessWidget {
  const _PanelMarca();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      key: const Key('panel_marca'),
      color: PaletaZonalia.azul,
      padding: const EdgeInsets.all(48),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            height: 240,
            child: LogoZonalia(alto: 240, sobreColor: true),
          ),
          const SizedBox(height: 24),
          Text(
            _PantallaLoginState.frase,
            textAlign: TextAlign.center,
            style: tema.textTheme.headlineSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Reparto de última milla en Aguascalientes',
            textAlign: TextAlign.center,
            style: tema.textTheme.titleMedium?.copyWith(
              color: PaletaZonalia.azulClaro,
            ),
          ),
        ],
      ),
    );
  }
}

/// El usuario es el nombre de usuario de la API (#13), por ejemplo supervisor1 o rep01.
String? validarUsuario(String? valor) {
  final texto = valor?.trim() ?? '';
  if (texto.isEmpty) return 'Escribe tu usuario';
  if (texto.contains(' ')) return 'El usuario no lleva espacios';
  return null;
}

String? validarContrasena(String? valor) {
  if (valor == null || valor.isEmpty) return 'Escribe tu contraseña';
  if (valor.length < 6) return 'La contraseña tiene al menos 6 caracteres';
  return null;
}
