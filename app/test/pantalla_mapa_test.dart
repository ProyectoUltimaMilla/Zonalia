import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:zonalia/estado/sesion.dart';
import 'package:zonalia/ui/pantallas/pantalla_mapa.dart';

import 'apoyo_app.dart';

/// Mapa de entregas (#54): marcadores, filtros por zona, sin puntos y error de conexión.
const puntos = [
  {
    'guia': 'JT0001',
    'zona_id': 2,
    'zona': 'Norte',
    'resultado': 'entregado',
    'latitud': '21.910000',
    'longitud': '-102.290000',
    'registrada_en': '2026-12-04T17:30:00Z',
  },
  {
    'guia': 'JT0002',
    'zona_id': 2,
    'zona': 'Norte',
    'resultado': 'fallido',
    'latitud': '21.920000',
    'longitud': '-102.280000',
    'registrada_en': '2026-12-04T18:00:00Z',
  },
];

Future<List<Uri>> abrirMapa(
  WidgetTester tester,
  Object respuesta, {
  int codigo = 200,
  String rol = 'supervisor',
}) async {
  final pedidas = <Uri>[];
  tester.view.physicalSize = const Size(1000, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    appDePrueba(Sesion()..iniciar('t', rol), (http.Request p) async {
      if (p.url.path == '/mapa/entregas') {
        pedidas.add(p.url);
        return jsonFalso(respuesta, codigo);
      }
      return respuestaPanel(p) ?? jsonFalso({'detail': 'No existe'}, 404);
    }),
  );
  await tester.pumpAndSettle();
  if (rol != 'repartidor') {
    await tester.tap(find.text('Mapa').last);
    await tester.pumpAndSettle();
  }
  return pedidas;
}

void main() {
  testWidgets('Pone un marcador por entrega y cuenta el total', (tester) async {
    final pedidas = await abrirMapa(tester, puntos);
    expect(pedidas.single.queryParameters.containsKey('fecha'), isTrue);
    expect(find.byKey(const Key('marcador_JT0001')), findsOneWidget);
    expect(find.byKey(const Key('marcador_JT0002')), findsOneWidget);
    expect(find.text('2 entregas'), findsOneWidget);
  });

  testWidgets('Tocar un marcador muestra la guía, sin datos del destinatario', (
    tester,
  ) async {
    await abrirMapa(tester, puntos);
    await tester.tap(find.byKey(const Key('marcador_JT0001')));
    await tester.pumpAndSettle();
    expect(find.text('Guía JT0001'), findsOneWidget);
    expect(find.textContaining('Zona Norte'), findsOneWidget);
  });

  testWidgets('Filtrar por zona vuelve a pedir con zona_id', (tester) async {
    final pedidas = await abrirMapa(tester, puntos);
    await tester.tap(find.byKey(const Key('filtro_zona')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oriente').last);
    await tester.pumpAndSettle();
    expect(pedidas.last.queryParameters['zona_id'], '3');
  });

  testWidgets('Sin entregas con ubicación lo dice', (tester) async {
    await abrirMapa(tester, <Object>[]);
    expect(find.byKey(const Key('sin_puntos')), findsOneWidget);
    expect(find.text('0 entregas'), findsOneWidget);
  });

  testWidgets('Si la API falla, muestra el error y deja reintentar', (
    tester,
  ) async {
    await abrirMapa(tester, {'detail': 'Error interno'}, codigo: 500);
    expect(find.byKey(const Key('error_mapa')), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('El repartidor abre el mapa de sus entregas sin filtro de zona', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      appDePrueba(Sesion()..iniciar('t', 'repartidor'), (p) async {
        return switch (p.url.path) {
          '/mi-ruta' => jsonFalso(<Object>[], 200),
          '/mapa/entregas' => jsonFalso(puntos.take(1).toList(), 200),
          _ => jsonFalso({'detail': 'No existe'}, 404),
        };
      }),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_mapa')));
    await tester.pumpAndSettle();
    expect(find.text('Mapa de mis entregas'), findsOneWidget);
    expect(find.byKey(const Key('filtro_zona')), findsNothing);
    expect(find.byKey(const Key('marcador_JT0001')), findsOneWidget);
  });

  test('La línea del recorrido avanza de entrega en entrega (1.2)', () {
    const puntos = [LatLng(0, 0), LatLng(0, 10), LatLng(10, 10)];
    expect(recorridoHasta(puntos, 0), [const LatLng(0, 0), const LatLng(0, 0)]);
    expect(recorridoHasta(puntos, 0.25).last, const LatLng(0, 5));
    expect(recorridoHasta(puntos, 0.75).length, 3);
    expect(recorridoHasta(puntos, 1), puntos);
  });
}
