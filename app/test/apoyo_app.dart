import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:zonalia/app.dart';
import 'package:zonalia/core/api/cliente_api.dart';
import 'package:zonalia/estado/sesion.dart';
import 'package:zonalia/ui/pantallas/pantalla_mapa.dart';

http.Response jsonFalso(Object datos, int codigo) => http.Response.bytes(
  utf8.encode(jsonEncode(datos)),
  codigo,
  headers: {'content-type': 'application/json'},
);

/// El panel de Inicio (#43) pide estas dos rutas en cuanto se abre la app. Las API
/// falsas de cada prueba las contestan con esto (listas vacías) si no les importan.
http.Response? respuestaPanel(http.Request p) => switch (p.url.path) {
  '/resumen-del-dia' || '/monitoreo' => jsonFalso(<Object>[], 200),
  _ => null,
};

/// La app completa con una sesión y una API falsa.
Widget appDePrueba(
  Sesion sesion,
  Future<http.Response> Function(http.Request) responder,
) {
  // Sin internet en las pruebas: el mapa (#54) no baja los mosaicos de OpenStreetMap.
  PantallaMapa.mostrarMosaicos = false;
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: sesion),
      Provider(
        create: (_) => ClienteApi(
          cliente: MockClient(responder),
          base: 'http://api',
          obtenerToken: () => sesion.token,
        ),
      ),
    ],
    child: const ZonaliaApp(),
  );
}

/// API falsa que solo contesta el panel; lo demás es 404.
Future<http.Response> soloPanel(http.Request p) async =>
    respuestaPanel(p) ?? jsonFalso({'detail': 'No existe'}, 404);
