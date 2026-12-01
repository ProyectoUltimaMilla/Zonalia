import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:zonalia/app.dart';
import 'package:zonalia/core/api/cliente_api.dart';
import 'package:zonalia/estado/sesion.dart';

http.Response _json(Object datos, int codigo) => http.Response.bytes(
  utf8.encode(jsonEncode(datos)),
  codigo,
  headers: {'content-type': 'application/json'},
);

/// API falsa de /zonas, /paquetes, /repartidores y /asignaciones que se comporta como
/// la del #21: cada POST suma uno a la carga y, si el repartidor ya está lleno, da 409
/// con el mensaje del procedimiento asignar_paquete.
class ApiAsignacion {
  ApiAsignacion({this.capacidad = 60, this.carga = 0});

  final int capacidad;
  int carga;
  final List<Map<String, dynamic>> paquetes = [
    for (var i = 1; i <= 3; i++)
      {
        'paquete_id': 100 + i,
        'zona_id': 1,
        'guia': 'JT00000$i',
        'estado': 'recibido',
        'colonia': 'Zona Centro',
        'codigo_postal': '20000',
        'recibido_en': '2026-11-30T09:00:00-06:00',
      },
  ];
  final List<int> asignados = [];

  Future<http.Response> responder(http.Request p) async {
    switch (p.url.path) {
      case '/zonas':
        return _json([
          {
            'zona_id': 1,
            'nombre': 'Centro',
            'paquetes_por_asignar': paquetes.length,
          },
          {'zona_id': 2, 'nombre': 'Norte', 'paquetes_por_asignar': 0},
        ], 200);
      case '/paquetes':
        final zona = int.parse(p.url.queryParameters['zona_id']!);
        return _json(paquetes.where((x) => x['zona_id'] == zona).toList(), 200);
      case '/repartidores':
        final zona = int.parse(p.url.queryParameters['zona_id']!);
        return _json([
          if (zona == 1)
            {
              'usuario_id': 7,
              'nombre_completo': 'Beatriz Loera',
              'zona_id': 1,
              'capacidad_diaria': capacidad,
              'carga_del_dia': carga,
            },
        ], 200);
      case '/asignaciones':
        final cuerpo = jsonDecode(p.body) as Map<String, dynamic>;
        if (carga >= capacidad) {
          return _json({
            'detail':
                'El repartidor 7 ya tiene $carga paquetes, su capacidad del día',
          }, 409);
        }
        carga++;
        asignados.add(cuerpo['paquete_id'] as int);
        paquetes.removeWhere((x) => x['paquete_id'] == cuerpo['paquete_id']);
        return _json({
          ...cuerpo,
          'fecha': '2026-11-30',
          'carga_del_dia': carga,
        }, 201);
    }
    return _json({'detail': 'No existe'}, 404);
  }
}

Future<void> abrirAsignacion(
  WidgetTester tester,
  ApiAsignacion api, {
  double ancho = 1000,
}) async {
  tester.view.physicalSize = Size(ancho, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final sesion = Sesion()..iniciar('token-super', 'supervisor');
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: sesion),
        Provider(
          create: (_) => ClienteApi(
            cliente: MockClient(api.responder),
            base: 'http://api',
            obtenerToken: () => sesion.token,
          ),
        ),
      ],
      child: const ZonaliaApp(),
    ),
  );
  await tester.tap(find.text('Paquetes').first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Muestra la zona con sus paquetes y la carga del repartidor', (
    tester,
  ) async {
    await abrirAsignacion(tester, ApiAsignacion(capacidad: 60, carga: 12));
    expect(find.text('Centro (3)'), findsOneWidget);
    expect(find.text('JT000001'), findsOneWidget);
    expect(find.text('12 de 60 hoy · 48 libres'), findsOneWidget);
    // Sin paquetes ni repartidor elegido no se puede asignar.
    final boton = tester.widget<FilledButton>(
      find.byKey(const Key('boton_asignar')),
    );
    expect(boton.onPressed, isNull);
  });

  testWidgets('Asigna varios paquetes a la vez', (tester) async {
    final api = ApiAsignacion();
    await abrirAsignacion(tester, api, ancho: 400);
    await tester.tap(find.byKey(const Key('marcar_todos')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('repartidor_7')));
    await tester.pump();
    expect(find.text('Asignar 3 paquetes'), findsOneWidget);
    await tester.tap(find.byKey(const Key('boton_asignar')));
    await tester.pumpAndSettle();
    expect(api.asignados, [101, 102, 103]);
    expect(find.text('Se asignaron 3 paquetes'), findsOneWidget);
    expect(find.text('No hay paquetes por asignar'), findsOneWidget);
    expect(find.text('Centro (0)'), findsOneWidget);
  });

  testWidgets('Muestra el error de repartidor saturado', (tester) async {
    // Le cabe uno: el primero se asigna y el segundo da 409.
    final api = ApiAsignacion(capacidad: 2, carga: 1);
    await abrirAsignacion(tester, api);
    await tester.tap(find.byKey(const Key('paquete_101')));
    await tester.tap(find.byKey(const Key('paquete_102')));
    await tester.tap(find.byKey(const Key('repartidor_7')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('boton_asignar')));
    await tester.pumpAndSettle();
    expect(api.asignados, [101]);
    expect(find.byKey(const Key('error_asignacion')), findsOneWidget);
    expect(
      find.text('El repartidor 7 ya tiene 2 paquetes, su capacidad del día'),
      findsOneWidget,
    );
    expect(find.text('Se asignó 1 paquete'), findsOneWidget);
    // El que no se pudo asignar sigue en la lista y marcado, para elegir a otro.
    expect(find.text('JT000002'), findsOneWidget);
    expect(find.text('2 de 2 hoy · 0 libres'), findsOneWidget);
  });
}
