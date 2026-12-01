import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/api/cliente_api.dart';
import 'core/dispositivo/foto.dart';
import 'core/dispositivo/ubicacion.dart';
import 'core/local/almacen.dart';
import 'estado/sesion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Persistencia local (#41): sqflite en Android y Windows, shared_preferences en web.
  final almacen = await crearAlmacen();
  final sesion = Sesion(almacen);
  await sesion.restaurar(); // cerrar y abrir la app no pide entrar otra vez
  runApp(
    MultiProvider(
      providers: [
        Provider<AlmacenLocal>.value(value: almacen),
        ChangeNotifierProvider.value(value: sesion),
        // Un solo cliente para toda la app; toma el token de la sesión (#35).
        Provider(create: (_) => ClienteApi(obtenerToken: () => sesion.token)),
        Provider<ServicioFoto>(create: (_) => ServicioFotoDispositivo()),
        Provider<ServicioUbicacion>(
          create: (_) => ServicioUbicacionDispositivo(),
        ),
      ],
      child: const ZonaliaApp(),
    ),
  );
}
