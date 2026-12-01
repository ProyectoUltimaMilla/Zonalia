import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:zonalia/core/api/cliente_api.dart';
import 'package:zonalia/ui/pantallas/pantalla_importar.dart';

import 'apoyo_app.dart';

/// Pantalla de importar manifiesto (#42) con una API falsa.
Future<List<http.Request>> abrir(
  WidgetTester tester,
  http.Response Function(http.Request) responder, {
  ArchivoElegido? archivo = (nombre: 'dia.csv', bytes: const [1, 2, 3]),
}) async {
  final peticiones = <http.Request>[];
  await tester.pumpWidget(
    Provider(
      create: (_) => ClienteApi(
        cliente: MockClient((p) async {
          peticiones.add(p);
          return responder(p);
        }),
        base: 'http://api',
        obtenerToken: () => 't',
      ),
      child: MaterialApp(
        home: Scaffold(body: PantallaImportar(elegir: () async => archivo)),
      ),
    ),
  );
  return peticiones;
}

Future<void> elegir(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('boton_elegir_manifiesto')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Muestra los guardados y los rechazados con su motivo', (
    tester,
  ) async {
    final peticiones = await abrir(
      tester,
      (_) => jsonFalso({
        'manifiesto_id': 7,
        'guardados': 698,
        'duplicados_en_archivo': 1,
        'rechazados': [
          {'guia': 'JT0001', 'motivo': 'Falta colonia'},
          {'guia': 'JT0002', 'motivo': 'La guía ya estaba registrada'},
        ],
      }, 201),
    );
    await elegir(tester);

    expect(peticiones.single.url.path, '/manifiestos');
    expect(peticiones.single.method, 'POST');
    expect(
      peticiones.single.headers['content-type'],
      startsWith('multipart/form-data'),
    );
    expect(find.text('Archivo: dia.csv'), findsOneWidget);
    expect(find.text('Se guardaron 698 paquetes.'), findsOneWidget);
    expect(find.textContaining('1 guías venían repetidas'), findsOneWidget);
    expect(find.textContaining('Rechazados (2)'), findsOneWidget);
    expect(find.text('JT0001'), findsOneWidget);
    expect(find.text('Falta colonia'), findsOneWidget);
  });

  testWidgets('Si no se guardó nada, muestra el mensaje y los rechazados', (
    tester,
  ) async {
    await abrir(
      tester,
      (_) => jsonFalso({
        'detail': {
          'mensaje': 'Ninguna fila se pudo importar',
          'rechazados': [
            {'guia': 'JT0009', 'motivo': 'Peso inválido'},
          ],
        },
      }, 422),
    );
    await elegir(tester);

    expect(find.byKey(const Key('error_manifiesto')), findsOneWidget);
    expect(find.text('Ninguna fila se pudo importar'), findsOneWidget);
    expect(find.text('Peso inválido'), findsOneWidget);
  });

  testWidgets('Un archivo que no es .csv ni .json muestra el error de la API', (
    tester,
  ) async {
    await abrir(
      tester,
      (_) => jsonFalso({'detail': 'Sube un archivo .csv o .json'}, 415),
    );
    await elegir(tester);

    expect(find.text('Sube un archivo .csv o .json'), findsOneWidget);
    expect(find.byKey(const Key('resumen_manifiesto')), findsNothing);
  });

  testWidgets('Si la persona cancela, no se sube nada', (tester) async {
    final peticiones = await abrir(
      tester,
      (_) => jsonFalso({}, 201),
      archivo: null,
    );
    await elegir(tester);

    expect(peticiones, isEmpty);
    expect(find.textContaining('Archivo:'), findsNothing);
  });
}
