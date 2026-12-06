import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'estado/sesion.dart';
import 'ui/marco_adaptable.dart';
import 'ui/pantallas/pantalla_login.dart';
import 'ui/animacion/movimiento.dart';
import 'ui/pantallas/pantalla_repartidor.dart';
import 'ui/tema/tema_zonalia.dart';

class ZonaliaApp extends StatefulWidget {
  const ZonaliaApp({super.key});

  @override
  State<ZonaliaApp> createState() => _ZonaliaAppState();
}

class _ZonaliaAppState extends State<ZonaliaApp> {
  /// Para mostrar avisos (como "tu sesión expiró") sin importar qué pantalla esté abierta.
  final _avisos = GlobalKey<ScaffoldMessengerState>();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zonalia',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _avisos,
      // Paleta del logo (identidad visual): la misma en Android, Windows y web.
      theme: TemaZonalia.claro,
      darkTheme: TemaZonalia.oscuro,
      home: Inicio(avisos: _avisos),
    );
  }
}

/// Decide qué abrir según la sesión (#23): sin sesión, el login; con sesión, según el rol.
class Inicio extends StatelessWidget {
  const Inicio({super.key, this.avisos});

  final GlobalKey<ScaffoldMessengerState>? avisos;

  @override
  Widget build(BuildContext context) {
    final sesion = context.watch<Sesion>();
    if (!sesion.iniciada) {
      final aviso = sesion.tomarAviso();
      if (aviso != null) {
        // Se muestra después de dibujar el login, una sola vez.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          avisos?.currentState?.showSnackBar(
            SnackBar(
              key: const Key('aviso_sesion'),
              content: Text(aviso),
              duration: const Duration(seconds: 8),
            ),
          );
        });
      }
    }
    // Entrar y salir no es un salto: la pantalla nueva aparece suave (1.2).
    return AnimatedSwitcher(
      duration: Movimiento.duracion(context, const Duration(milliseconds: 400)),
      child: switch ((sesion.iniciada, sesion.rol)) {
        (false, _) => const PantallaLogin(key: ValueKey('login')),
        (true, 'repartidor') => const PantallaRepartidor(
          key: ValueKey('repartidor'),
        ),
        _ => const MarcoAdaptable(key: ValueKey('marco')),
      },
    );
  }
}
