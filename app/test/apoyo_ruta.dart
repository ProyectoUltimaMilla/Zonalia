import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:zonalia/core/api/cliente_api.dart';
import 'package:zonalia/core/dispositivo/foto.dart';
import 'package:zonalia/core/dispositivo/ubicacion.dart';
import 'package:zonalia/core/local/almacen_local.dart';
import 'package:zonalia/core/local/almacen_memoria.dart';
import 'package:zonalia/estado/sesion.dart';
import 'package:zonalia/ui/pantallas/pantalla_repartidor.dart';

Map<String, dynamic> paradaJson(int paquete, String estado, {int orden = 1}) =>
    {
      'orden': orden,
      'zona_id': 1,
      'paquete_id': paquete,
      'guia': 'JT$paquete',
      'estado': estado,
      'colonia': 'Zona Centro',
      'codigo_postal': '20000',
      'destinatario': 'Ana López $paquete',
      'telefono': '4491234567',
      'direccion': 'Madero $paquete',
      'referencias': null,
    };

/// Respuesta JSON en UTF-8, como la de FastAPI (con acentos).
http.Response _json(Object datos, int codigo) => http.Response.bytes(
  utf8.encode(jsonEncode(datos)),
  codigo,
  headers: {'content-type': 'application/json'},
);

/// API falsa del repartidor: guarda lo que recibe y responde como la real (#27).
class ApiFalsa {
  ApiFalsa(this.paradas);

  List<Map<String, dynamic>> paradas;
  final List<http.Request> peticiones = [];
  final Set<String> claves = {};
  bool sinRed = false;

  http.Request? get ultimaEntrega =>
      peticiones.lastWhere((p) => p.url.path == '/entregas');

  Future<http.Response> responder(http.Request peticion) async {
    peticiones.add(peticion);
    if (sinRed) throw http.ClientException('sin red');
    final ruta = peticion.url.path;
    if (ruta == '/mi-ruta') {
      return _json(paradas, 200);
    }
    if (ruta == '/mi-ruta/iniciar') {
      final cuantos = paradas.where((p) => p['estado'] == 'asignado').length;
      paradas = [
        for (final p in paradas)
          p['estado'] == 'asignado' ? {...p, 'estado': 'en_ruta'} : p,
      ];
      return _json({'paquetes_en_ruta': cuantos}, 200);
    }
    if (ruta == '/entregas') {
      final cuerpo = latin1.decode(peticion.bodyBytes);
      final clave = RegExp(r'name="clave_idempotencia"\r\n\r\n([^\r]+)')
          .firstMatch(cuerpo)!
          .group(1)!;
      final repetida = !claves.add(clave);
      return _json({
        'entrega_id': 99,
        'paquete_id': 1,
        'resultado': 'entregado',
        'repetida': repetida,
        'foto_sha256': null,
        'evento_registrado': true,
      }, repetida ? 200 : 201);
    }
    return http.Response('{"detail":"No existe"}', 404);
  }
}

class FotoFalsa implements ServicioFoto {
  int veces = 0;

  @override
  Future<FotoTomada?> tomar() async {
    veces++;
    return const FotoTomada([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3], 'f.jpg');
  }
}

class UbicacionFalsa implements ServicioUbicacion {
  UbicacionFalsa({this.denegada = false});

  final bool denegada;

  @override
  Future<Ubicacion> obtener() async {
    if (denegada) {
      throw const ErrorUbicacion('No diste permiso de ubicación.');
    }
    return const Ubicacion(21.8818, -102.2916);
  }
}

Future<void> abrirRepartidor(
  WidgetTester tester,
  ApiFalsa api, {
  ServicioFoto? foto,
  ServicioUbicacion? ubicacion,
  AlmacenLocal? almacen,
}) async {
  final sesion = Sesion()..iniciar('token-rep', 'repartidor');
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        // El mismo almacén en dos aperturas simula cerrar y abrir la app (#41).
        Provider<AlmacenLocal>.value(value: almacen ?? AlmacenMemoria()),
        ChangeNotifierProvider.value(value: sesion),
        Provider(
          create: (_) => ClienteApi(
            cliente: MockClient(api.responder),
            base: 'http://api',
            obtenerToken: () => sesion.token,
          ),
        ),
        Provider<ServicioFoto>.value(value: foto ?? FotoFalsa()),
        Provider<ServicioUbicacion>.value(value: ubicacion ?? UbicacionFalsa()),
      ],
      child: const MaterialApp(home: PantallaRepartidor()),
    ),
  );
  await tester.pumpAndSettle();
}
