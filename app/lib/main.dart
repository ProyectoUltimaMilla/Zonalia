import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/api/cliente_api.dart';
import 'core/dispositivo/foto.dart';
import 'core/dispositivo/ubicacion.dart';
import 'core/local/almacen.dart';
import 'core/local/almacen_seguro.dart';
import 'estado/sesion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Persistencia local (#41): sqflite en Android y Windows, shared_preferences en web.
  // El token y el rol van cifrados en el almacén seguro del sistema (R02).
  final almacen = AlmacenSeguro(await crearAlmacen());
  final sesion = Sesion(almacen);
  await sesion.restaurar(); // cerrar y abrir la app no pide entrar otra vez
  runApp(
    MultiProvider(
      providers: [
        Provider<AlmacenLocal>.value(value: almacen),
        ChangeNotifierProvider.value(value: sesion),
        // Un solo cliente para toda la app; toma el token de la sesión (#35).
        // Si la API responde 401 con una sesión abierta, el token caducó: se cierra la
        // sesión y se avisa en el login.
        Provider(
          create: (_) => ClienteApi(
            obtenerToken: () => sesion.token,
            alExpirar: sesion.expirar,
          ),
        ),
        Provider<ServicioFoto>(create: (_) => ServicioFotoDispositivo()),
        Provider<ServicioUbicacion>(
          create: (_) => ServicioUbicacionDispositivo(),
        ),
      ],
      child: const ZonaliaApp(),
    ),
  );
}
