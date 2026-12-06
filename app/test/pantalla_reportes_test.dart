import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:zonalia/core/api/cliente_api.dart';
import 'package:zonalia/core/api/servicio_reportes.dart';
import 'package:zonalia/ui/componentes/componentes.dart';
import 'package:zonalia/ui/pantallas/pantalla_reportes.dart';

import 'apoyo_app.dart';

/// PNG de 1 x 1 pixel: basta para que Image.memory lo pinte.
final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

Future<void> abrir(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) responder, {
  double ancho = 1000,
}) async {
  tester.view.physicalSize = Size(ancho, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Provider(
      create: (_) => ClienteApi(
        cliente: MockClient(responder),
        base: 'http://api',
        obtenerToken: () => 't',
      ),
      child: const MaterialApp(home: Scaffold(body: PantallaReportes())),
    ),
  );
}

void main() {
  testWidgets('Pide las 4 gráficas y muestra cada una con su título', (
    tester,
  ) async {
    final rutas = <String>[];
    await abrir(tester, (p) async {
      rutas.add(p.url.path);
      return http.Response.bytes(png, 200);
    });
    await tester.pumpAndSettle();

    expect(rutas.toSet(), {
      for (final i in indicadores) '/reportes/${i.clave}',
    });
    expect(find.byType(Image), findsNWidgets(4));
    for (final i in indicadores) {
      expect(find.text(i.titulo), findsOneWidget);
      expect(find.text(descripcionReporte[i.clave]!.$2), findsOneWidget);
    }
  });

  testWidgets('Mientras llegan, cada gráfica muestra su esqueleto (1.2)', (
    tester,
  ) async {
    final pendiente = Completer<http.Response>();
    await abrir(tester, (_) => pendiente.future);
    await tester.pump();

    expect(find.byType(Brillo), findsNWidgets(4));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    pendiente.complete(http.Response.bytes(png, 200));
    await tester.pumpAndSettle();
    expect(find.byType(Brillo), findsNothing);
  });

  testWidgets('Si una falla, las demás se ven y esa se puede reintentar', (
    tester,
  ) async {
    var fallar = true;
    await abrir(tester, (p) async {
      if (p.url.path.endsWith('fallas-por-colonia') && fallar) {
        return jsonFalso({'detail': 'La base analítica no responde'}, 503);
      }
      return http.Response.bytes(png, 200);
    });
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsNWidgets(3));
    expect(find.textContaining('El servidor tuvo un problema'), findsOneWidget);

    fallar = false;
    await tester.tap(find.byKey(const Key('reintentar_fallas-por-colonia')));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNWidgets(4));
  });

  testWidgets('En teléfono van una debajo de otra', (tester) async {
    await abrir(tester, (_) async => http.Response.bytes(png, 200), ancho: 400);
    await tester.pumpAndSettle();

    final primera = tester.getTopLeft(
      find.byKey(const Key('reporte_paquetes-por-dia')),
    );
    final segunda = tester.getTopLeft(
      find.byKey(const Key('reporte_primer-intento')),
    );
    expect(segunda.dx, primera.dx);
    expect(segunda.dy, greaterThan(primera.dy));
  });
}
