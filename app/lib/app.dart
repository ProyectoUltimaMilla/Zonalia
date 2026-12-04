import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'estado/sesion.dart';
import 'ui/marco_adaptable.dart';
import 'ui/pantallas/pantalla_login.dart';
import 'ui/pantallas/pantalla_repartidor.dart';
import 'ui/tema/tema_zonalia.dart';

class ZonaliaApp extends StatelessWidget {
  const ZonaliaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zonalia',
      debugShowCheckedModeBanner: false,
      // Paleta del logo (identidad visual): la misma en Android, Windows y web.
      theme: TemaZonalia.claro,
      darkTheme: TemaZonalia.oscuro,
      home: const Inicio(),
    );
  }
}

/// Decide qué abrir según la sesión (#23): sin sesión, el login; con sesión, según el rol.
class Inicio extends StatelessWidget {
  const Inicio({super.key});

  @override
  Widget build(BuildContext context) {
    final sesion = context.watch<Sesion>();
    if (!sesion.iniciada) return const PantallaLogin();
    if (sesion.rol == 'repartidor') return const PantallaRepartidor();
    return const MarcoAdaptable();
  }
}
