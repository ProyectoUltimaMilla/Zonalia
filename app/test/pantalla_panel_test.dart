import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zonalia/estado/sesion.dart';
import 'package:zonalia/ui/pantallas/pantalla_panel.dart';

import 'apoyo_app.dart';

/// API falsa del panel (#43): resumen por zona y monitoreo de nodos.
class ApiPanel {
  String estadoN3 = 'caido';
  int codigoMonitoreo = 200;
  final List<String> rutas = [];

  Future<http.Response> responder(http.Request p) async {
    rutas.add(p.url.path);
    if (p.url.path == '/resumen-del-dia') {
      return jsonFalso([
        {
          'zona_id': 1,
          'nombre': 'Centro',
          'por_asignar': 17,
          'asignados': 74,
          'en_ruta': 3,
          'entregados': 66,
          'fallidos': 5,
        },
        {
          'zona_id': 3,
          'nombre': 'Oriente',
          'por_asignar': 35,
          'asignados': 0,
          'en_ruta': 0,
          'entregados': 0,
          'fallidos': 0,
        },
      ], 200);
    }
    if (p.url.path == '/monitoreo') {
      if (codigoMonitoreo != 200) {
        return jsonFalso({'detail': 'MongoDB (N4) no responde'}, 503);
      }
      final ahora = DateTime.now().toUtc().toIso8601String();
      return jsonFalso([
        {'nodo': 'N1', 'estado': 'arriba', 'medido_en': ahora},
        {'nodo': 'N2', 'estado': 'arriba', 'medido_en': ahora},
        {
          'nodo': 'N3',
          'estado': estadoN3,
          'medido_en': ahora,
          if (estadoN3 == 'caido') 'motivo': 'ConnectionTimeout',
        },
        {'nodo': 'N4', 'estado': 'sin_datos', 'medido_en': null},
      ], 200);
    }
    return jsonFalso({'detail': 'No existe'}, 404);
  }

  int veces(String ruta) => rutas.where((r) => r == ruta).length;
}

Future<void> abrirPanel(WidgetTester tester, ApiPanel api, String rol) async {
  tester.view.physicalSize = const Size(1000, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    appDePrueba(Sesion()..iniciar('token', rol), api.responder),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('El administrador ve los 4 nodos y las entregas por zona', (
    tester,
  ) async {
    final api = ApiPanel();
    await abrirPanel(tester, api, 'admin');
    expect(find.text('N3 · Réplica'), findsOneWidget);
    // Texto amigable (1.2): ni "ConnectionTimeout" ni nombres técnicos.
    expect(find.textContaining('No responde desde'), findsOneWidget);
    expect(find.text('Tardó demasiado en contestar'), findsOneWidget);
    expect(find.textContaining('ConnectionTimeout'), findsNothing);
    expect(find.textContaining('Sin datos'), findsOneWidget);
    expect(
      find.text('66 entregados · 5 fallidos · 3 en ruta · 17 por asignar'),
      findsOneWidget,
    );
  });

  testWidgets('El supervisor ve las zonas pero no los nodos', (tester) async {
    final api = ApiPanel();
    await abrirPanel(tester, api, 'supervisor');
    expect(find.byKey(const Key('zona_panel_1')), findsOneWidget);
    expect(find.text('Nodos'), findsNothing);
    expect(api.veces('/monitoreo'), 0);
  });

  testWidgets('El panel se actualiza solo', (tester) async {
    final api = ApiPanel();
    await abrirPanel(tester, api, 'admin');
    expect(api.veces('/resumen-del-dia'), 1);
    expect(find.textContaining('No responde'), findsOneWidget);

    api.estadoN3 = 'arriba'; // la réplica regresó
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(api.veces('/resumen-del-dia'), 2);
    expect(api.veces('/monitoreo'), 2);
    expect(find.textContaining('No responde'), findsNothing);
  });

  testWidgets('Si MongoDB no responde, las zonas se siguen viendo', (
    tester,
  ) async {
    final api = ApiPanel()..codigoMonitoreo = 503;
    await abrirPanel(tester, api, 'admin');
    expect(find.textContaining('servidor tuvo un problema'), findsOneWidget);
    expect(find.byKey(const Key('zona_panel_3')), findsOneWidget);
  });

  testWidgets('Las zonas aparecen aunque el monitoreo siga pendiente', (
    tester,
  ) async {
    final api = ApiPanel();
    final monitoreo = Completer<http.Response>();
    // Pantalla alta: Inicio crece (encabezado y números) y las zonas quedan abajo.
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      appDePrueba(Sesion()..iniciar('token', 'admin'), (request) {
        if (request.url.path == '/monitoreo') return monitoreo.future;
        return api.responder(request);
      }),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('zona_panel_1')), findsOneWidget);
    monitoreo.complete(jsonFalso(<Object>[], 200));
    await tester.pumpAndSettle();
  });

  testWidgets('Los nodos aparecen aunque el resumen siga pendiente', (
    tester,
  ) async {
    final api = ApiPanel();
    final resumen = Completer<http.Response>();
    await tester.pumpWidget(
      appDePrueba(Sesion()..iniciar('token', 'admin'), (request) {
        if (request.url.path == '/resumen-del-dia') return resumen.future;
        return api.responder(request);
      }),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('nodo_N3')), findsOneWidget);
    resumen.complete(jsonFalso(<Object>[], 200));
    await tester.pumpAndSettle();
  });

  test('Fecha, saludo y motivo en palabras normales (1.2)', () {
    expect(fechaDeHoy(DateTime(2026, 12, 5)), 'Hoy, sábado 5 dic');
    expect(saludo(DateTime(2026, 12, 5, 9)), 'Buenos días');
    expect(saludo(DateTime(2026, 12, 5, 15)), 'Buenas tardes');
    expect(saludo(DateTime(2026, 12, 5, 21)), 'Buenas noches');
    expect(motivoAmigable('ConnectionTimeout'), 'Tardó demasiado en contestar');
    expect(motivoAmigable('OperationalError'), 'No acepta conexiones');
  });

  testWidgets('Mientras llega el resumen se ve el esqueleto, no un círculo', (
    tester,
  ) async {
    final resumen = Completer<http.Response>();
    await tester.pumpWidget(
      appDePrueba(Sesion()..iniciar('token', 'supervisor'), (request) {
        if (request.url.path == '/resumen-del-dia') return resumen.future;
        return soloPanel(request);
      }),
    );
    await tester.pump();
    expect(find.byKey(const Key('panel_cargando')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    resumen.complete(jsonFalso(<Object>[], 200));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('panel_cargando')), findsNothing);
  });
}
