import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/api/cliente_api.dart';
import 'core/dispositivo/foto.dart';
import 'core/dispositivo/ubicacion.dart';
import 'estado/sesion.dart';

void main() {
  final sesion = Sesion();
  runApp(
    MultiProvider(
      providers: [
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
