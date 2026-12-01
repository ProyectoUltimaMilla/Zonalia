import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo_ruta.dart';

Future<void> abrirParada(WidgetTester tester, int paquete) async {
  await tester.tap(find.byKey(Key('parada_$paquete')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Muestra la ruta de hoy con el token de la sesión', (
    tester,
  ) async {
    final api = ApiFalsa([
      paradaJson(1, 'en_ruta'),
      paradaJson(2, 'entregado', orden: 2),
    ]);
    await abrirRepartidor(tester, api);

    expect(find.text('Ana López 1'), findsOneWidget);
    expect(find.text('1 de 2 terminadas'), findsOneWidget);
    expect(api.peticiones.first.headers['Authorization'], 'Bearer token-rep');
  });

  testWidgets('Iniciar ruta pasa los paquetes a En ruta', (tester) async {
    final api = ApiFalsa([paradaJson(1, 'asignado')]);
    await abrirRepartidor(tester, api);
    expect(find.text('Por salir'), findsOneWidget);

    await tester.tap(find.byKey(const Key('boton_iniciar_ruta')));
    await tester.pumpAndSettle();

    expect(find.text('En ruta'), findsOneWidget);
    expect(find.byKey(const Key('boton_iniciar_ruta')), findsNothing);
  });

  testWidgets('Sin red muestra un mensaje claro y deja reintentar', (
    tester,
  ) async {
    final api = ApiFalsa([paradaJson(1, 'en_ruta')])..sinRed = true;
    await abrirRepartidor(tester, api);
    expect(find.textContaining('No hay conexión'), findsOneWidget);

    api.sinRed = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Ana López 1'), findsOneWidget);
  });

  testWidgets('Entrega con foto y ubicación manda todo y marca Entregado', (
    tester,
  ) async {
    final api = ApiFalsa([paradaJson(1, 'en_ruta')]);
    await abrirRepartidor(tester, api);
    await abrirParada(tester, 1);
    await tester.tap(find.byKey(const Key('boton_entregado')));
    await tester.pumpAndSettle();

    // Sin foto no se envía.
    await tester.tap(find.byKey(const Key('boton_enviar')));
    await tester.pumpAndSettle();
    expect(find.text('Falta la foto de evidencia.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('boton_foto')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_enviar')));
    await tester.pumpAndSettle();

    final cuerpo = String.fromCharCodes(api.ultimaEntrega!.bodyBytes);
    expect(cuerpo, contains('name="resultado"\r\n\r\nentregado'));
    expect(cuerpo, contains('name="latitud"\r\n\r\n21.881800'));
    expect(cuerpo, contains('filename="f.jpg"'));
    expect(find.text('Entrega confirmada.'), findsOneWidget);
    expect(find.text('Entregado'), findsOneWidget);
  });

  testWidgets('Sin red la confirmación queda en cola y llega una sola vez', (
    tester,
  ) async {
    final api = ApiFalsa([paradaJson(1, 'en_ruta')]);
    await abrirRepartidor(tester, api);
    await abrirParada(tester, 1);
    await tester.tap(find.byKey(const Key('boton_entregado')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_foto')));
    await tester.pumpAndSettle();

    api.sinRed = true; // modo avión
    await tester.tap(find.byKey(const Key('boton_enviar')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('quedó guardada en el teléfono'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('aviso_cola')), findsOneWidget);
    expect(find.text('Entregado'), findsOneWidget);

    api.sinRed = false; // vuelve la señal
    await tester.tap(find.byKey(const Key('boton_enviar_cola')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('aviso_cola')), findsNothing);
    // Otra vuelta de la cola ya no manda nada.
    await tester.tap(find.byTooltip('Actualizar'));
    await tester.pumpAndSettle();

    final envios = api.peticiones.where((p) => p.url.path == '/entregas');
    final claves = envios
        .map(
          (p) =>
              RegExp(r'name="clave_idempotencia"\r\n\r\n([^\r]+)')
                  .firstMatch(String.fromCharCodes(p.bodyBytes))!
                  .group(1),
        )
        .toSet();
    // Un intento sin red (no llegó) y uno que llegó, con la misma clave.
    expect(envios.length, 2);
    expect(claves.length, 1);
    expect(api.claves.length, 1);
  });

  testWidgets('Sin permiso de ubicación avisa y deja escribirla a mano', (
    tester,
  ) async {
    final api = ApiFalsa([paradaJson(1, 'en_ruta')]);
    await abrirRepartidor(
      tester,
      api,
      ubicacion: UbicacionFalsa(denegada: true),
    );
    await abrirParada(tester, 1);
    await tester.tap(find.byKey(const Key('boton_fallido')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('aviso_ubicacion')), findsOneWidget);

    // Fallido sin motivo no se envía.
    await tester.tap(find.byKey(const Key('boton_enviar')));
    await tester.pumpAndSettle();
    expect(find.text('Elige el motivo'), findsOneWidget);

    await tester.tap(find.byKey(const Key('campo_motivo')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nadie en casa').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('campo_latitud')), '95');
    await tester.tap(find.byKey(const Key('boton_enviar')));
    await tester.pumpAndSettle();
    expect(find.text('Fuera de rango'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('campo_latitud')), '21.88');
    await tester.enterText(find.byKey(const Key('campo_longitud')), '-102.29');
    await tester.tap(find.byKey(const Key('boton_enviar')));
    await tester.pumpAndSettle();
    final cuerpo = String.fromCharCodes(api.ultimaEntrega!.bodyBytes);
    expect(cuerpo, contains('name="motivo_fallo"\r\n\r\nNadie en casa'));
    expect(cuerpo, isNot(contains('filename=')));
    expect(find.text('No entregado'), findsOneWidget);
  });

  testWidgets('Un paquete que no está en ruta no se puede confirmar', (
    tester,
  ) async {
    final api = ApiFalsa([paradaJson(1, 'asignado')]);
    await abrirRepartidor(tester, api);
    await abrirParada(tester, 1);
    expect(find.byKey(const Key('boton_entregado')), findsNothing);
    expect(find.textContaining('Iniciar ruta'), findsOneWidget);
  });
}
