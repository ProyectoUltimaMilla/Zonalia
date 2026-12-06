import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_auth.dart';
import '../../estado/sesion.dart';
import '../animacion/animacion.dart';
import '../componentes/componentes.dart';
import '../marca/logo_zonalia.dart';
import '../tema/tema_zonalia.dart';
import '../tour/marcas_tour.dart';

/// Pantalla de inicio de sesión (#23). Valida, muestra la carga y los errores,
/// y al entrar guarda el token y el rol en la Sesion; app.dart decide qué abrir.
///
/// Versión 1.2: el logo y el formulario entran animados, el botón Entrar muestra
/// puntos mientras carga, el panel de marca de escritorio usa el degradado que se
/// mueve y hay ayuda "¿Problemas para entrar?".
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

  /// El último error fue del servidor (la base no responde): se ofrece Reintentar.
  bool _errorDelServidor = false;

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
      _errorDelServidor = false;
    });
    try {
      final credenciales = await _servicio.iniciarSesion(
        _usuario.text.trim(),
        _contrasena.text,
      );
      if (!mounted) return;
      context.read<Sesion>().iniciar(credenciales.token, credenciales.rol);
    } on ErrorApi catch (error) {
      // Un 500 o 503 al entrar casi siempre es que la base de datos no responde.
      _errorDelServidor = error.codigo >= 500;
      _error = switch (error.codigo) {
        401 => 'Usuario o contraseña incorrectos.',
        >= 500 => mensajeBaseCaida,
        _ => error.mensaje,
      };
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  /// Frase de la marca: en el login de teléfono y en el panel azul de escritorio.
  static const frase = 'Cada paquete, en su zona.';

  /// Mensaje cuando el servidor falla al entrar (solo cambia el texto; la API no).
  static const mensajeBaseCaida =
      'La base de datos no responde. Avisa al administrador.';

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
                        child: Aparecer(
                          desde: const Offset(0.04, 0),
                          child: Card(
                            key: const Key('tarjeta_login'),
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.all(Espacio.xxl),
                              child: _campos(context, conLogo: false),
                            ),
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
            const _LogoQueEntra(
              child: SizedBox(height: 180, child: LogoZonalia(alto: 180)),
            ),
            const SizedBox(height: Espacio.s),
            Aparecer(
              indice: 2,
              child: Text(
                frase,
                key: const Key('frase_login'),
                textAlign: TextAlign.center,
                style: tema.textTheme.titleMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: Espacio.xxl),
          ] else ...[
            Text('Iniciar sesión', style: tema.textTheme.headlineSmall),
            const SizedBox(height: Espacio.xs),
            Text(
              'Entra con el usuario que te dio el administrador.',
              style: tema.textTheme.bodyMedium?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: Espacio.xl),
          ],
          Aparecer(
            indice: 3,
            child: TextFormField(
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
          ),
          const SizedBox(height: Espacio.l),
          Aparecer(
            indice: 4,
            child: TextFormField(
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
                  icon: Icon(
                    _ocultar ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () => setState(() => _ocultar = !_ocultar),
                ),
              ),
              validator: validarContrasena,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: Espacio.l),
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(Espacio.m),
                decoration: BoxDecoration(
                  color: tema.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(Radios.m),
                ),
                child: Row(
                  children: [
                    Icon(
                      _errorDelServidor
                          ? Icons.storage_rounded
                          : Icons.error_outline_rounded,
                      color: tema.colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: Espacio.m),
                    Expanded(
                      child: Text(
                        _error!,
                        key: const Key('mensaje_error'),
                        style: TextStyle(
                          color: tema.colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                    if (_errorDelServidor)
                      TextButton(
                        key: const Key('reintentar_login'),
                        onPressed: _cargando ? null : _entrar,
                        child: const Text('Reintentar'),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: Espacio.xl),
          Aparecer(
            indice: 5,
            child: BotonPrincipal(
              key: const Key('boton_entrar'),
              texto: 'Entrar',
              icono: Icons.arrow_forward_rounded,
              cargando: _cargando,
              onPressed: _entrar,
            ),
          ),
          const SizedBox(height: Espacio.s),
          Aparecer(
            indice: 6,
            child: Center(
              child: MarcaTour(
                MarcasTour.loginAyuda,
                child: TextButton.icon(
                  key: const Key('login_ayuda'),
                  icon: const Icon(Icons.help_outline_rounded, size: 18),
                  label: const Text('¿Problemas para entrar?'),
                  onPressed: () => mostrarAyudaLogin(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ayuda del login: qué revisar cuando no se puede entrar.
Future<void> mostrarAyudaLogin(
  BuildContext context,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (contexto) {
    final tema = Theme.of(contexto);
    Widget consejo(IconData icono, String titulo, String texto) => ListTile(
      leading: CircleAvatar(
        backgroundColor: tema.colorScheme.primaryContainer,
        child: Icon(icono, color: tema.colorScheme.onPrimaryContainer),
      ),
      title: Text(titulo),
      subtitle: Text(texto),
    );
    return SafeArea(
      child: Padding(
        key: const Key('ayuda_login'),
        padding: const EdgeInsets.fromLTRB(Espacio.s, 0, Espacio.s, Espacio.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Espacio.l),
              child: Text(
                '¿Problemas para entrar?',
                style: tema.textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: Espacio.s),
            consejo(
              Icons.badge_rounded,
              'Usuario y contraseña',
              'Te los da el administrador. Si los olvidaste, pídele que te '
                  'asigne una contraseña nueva.',
            ),
            consejo(
              Icons.vpn_lock_rounded,
              'Tailscale',
              'Abre Tailscale y revisa que diga Connected; sin eso la app no '
                  'llega a los servidores.',
            ),
            consejo(
              Icons.wifi_rounded,
              'Conexión',
              'Revisa tus datos móviles o el wifi y vuelve a intentar.',
            ),
          ],
        ),
      ),
    );
  },
);

/// El logo entra creciendo un poco y apareciendo.
class _LogoQueEntra extends StatelessWidget {
  const _LogoQueEntra({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Movimiento.duracion(context, const Duration(milliseconds: 600)),
    curve: Curves.easeOutBack,
    child: child,
    builder: (context, t, hijo) => Opacity(
      opacity: t.clamp(0, 1),
      child: Transform.scale(scale: 0.85 + 0.15 * t, child: hijo),
    ),
  );
}

/// Panel azul de escritorio: logo completo en blanco y la frase de la marca.
class _PanelMarca extends StatelessWidget {
  const _PanelMarca();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return DegradadoVivo(
      key: const Key('panel_marca'),
      child: Padding(
        padding: const EdgeInsets.all(Espacio.xxxl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const _LogoQueEntra(
              child: SizedBox(
                height: 240,
                child: LogoZonalia(alto: 240, sobreColor: true),
              ),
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
