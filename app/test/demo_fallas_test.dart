import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zonalia/estado/sesion.dart';

import 'apoyo_app.dart';

/// Demostración de fallas (#140): solo admin, solo escritorio, apagada por omisión.
const escenarios = [
  {
    'nodo': 'N3',
    'titulo': 'Partición entre N2 y N3',
    'acciones': ['pausar', 'reanudar'],
    'efecto': 'N2 no confirma escrituras.',
    'estado': 'running',
  },
  {
    'nodo': 'N2',
    'titulo': 'Caída de N2 (base primaria)',
    'acciones': ['detener'],
    'efecto': 'El vigilante promueve N3.',
    'estado': 'running',
  },
];

Future<List<String>> abrirDemo(
  WidgetTester tester, {
  bool activa = true,
  double ancho = 1200,
  String rol = 'admin',
}) async {
  final ordenes = <String>[];
  tester.view.physicalSize = Size(ancho, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    appDePrueba(Sesion()..iniciar('t', rol), (http.Request p) async {
      if (p.url.path == '/demo/nodos') {
        return activa
            ? jsonFalso(escenarios, 200)
            : jsonFalso({'detail': 'Not Found'}, 404);
      }
      if (p.url.path.startsWith('/demo/nodos/')) {
        ordenes.add(p.url.path);
        return jsonFalso({
          'nodo': 'N3',
          'accion': 'pausar',
          'estado': 'paused',
        }, 200);
      }
      return respuestaPanel(p) ?? jsonFalso({'detail': 'No existe'}, 404);
    }),
  );
  await tester.pumpAndSettle();
  return ordenes;
}

void main() {
  testWidgets('El admin pausa N3 después de confirmar', (tester) async {
    final ordenes = await abrirDemo(tester);
    await tester.tap(find.text('Demo de fallas').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('escenario_N3')), findsOneWidget);
    expect(find.byKey(const Key('demo_N2_arrancar')), findsNothing);

    await tester.tap(find.byKey(const Key('demo_N3_pausar')));
    await tester.pumpAndSettle();
    expect(ordenes, isEmpty); // todavía no: falta confirmar
    await tester.tap(find.byKey(const Key('confirmar_demo')));
    await tester.pumpAndSettle();
    expect(ordenes, ['/demo/nodos/N3/pausar']);
    expect(find.text('N3: Pausado (sin red)'), findsOneWidget);
  });

  testWidgets('Con la demo apagada lo explica', (tester) async {
    await abrirDemo(tester, activa: false);
    await tester.tap(find.text('Demo de fallas').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('demo_apagada')), findsOneWidget);
  });

  testWidgets('No sale en el teléfono ni para el supervisor', (tester) async {
    await abrirDemo(tester, ancho: 400);
    expect(find.text('Demo de fallas'), findsNothing);
  });

  testWidgets('El supervisor no la tiene', (tester) async {
    await abrirDemo(tester, rol: 'supervisor');
    expect(find.text('Demo de fallas'), findsNothing);
  });
}
