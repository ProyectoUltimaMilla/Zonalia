import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zonalia/core/local/almacen_local.dart';
import 'package:zonalia/core/local/almacen_memoria.dart';
import 'package:zonalia/core/local/almacen_preferencias.dart';
import 'package:zonalia/core/local/almacen_sqlite.dart';
import 'package:zonalia/estado/sesion.dart';

import 'apoyo_ruta.dart';

Pendiente _pendiente(String clave, int minuto, {Uint8List? foto}) => Pendiente(
  clave: clave,
  zonaId: 1,
  paqueteId: minuto,
  resultado: 'entregado',
  creadaEn: DateTime(2026, 11, 30, 10, minuto),
  latitud: 21.88,
  longitud: -102.29,
  foto: foto,
);

/// Las mismas pruebas para cada almacén: lo que importa es la interfaz (ADR-006).
void probarAlmacen(String nombre, Future<AlmacenLocal> Function() crear) {
  group(nombre, () {
    test('guarda y borra la sesión, pero la cola sobrevive', () async {
      final a = await crear();
      await a.guardarSesion('tok', 'repartidor');
      await a.guardarRuta([paradaJson(1, 'en_ruta')]);
      await a.encolar(_pendiente('c1', 1));
      final s = await a.leerSesion();
      expect(s?.token, 'tok');
      expect(s?.rol, 'repartidor');
      await a.borrarSesion();
      expect(await a.leerSesion(), isNull);
      expect(await a.leerRuta(), isEmpty);
      expect((await a.pendientes()).single.clave, 'c1');
    });

    test(
      'la cola sale en orden, con su foto, y no duplica una clave',
      () async {
        final a = await crear();
        final foto = Uint8List.fromList([0xff, 0xd8, 1, 2, 3]);
        await a.encolar(_pendiente('nueva', 9));
        await a.encolar(_pendiente('vieja', 2, foto: foto));
        await a.encolar(
          _pendiente('vieja', 2, foto: foto),
        ); // tocó Enviar dos veces
        final cola = await a.pendientes();
        expect(cola.map((p) => p.clave), ['vieja', 'nueva']);
        expect(cola.first.foto, foto);
        expect(cola.first.latitud, 21.88);
        await a.quitar('vieja');
        expect((await a.pendientes()).map((p) => p.clave), ['nueva']);
      },
    );

    test('la ruta guardada regresa igual', () async {
      final a = await crear();
      await a.guardarRuta([
        paradaJson(1, 'en_ruta'),
        paradaJson(2, 'asignado'),
      ]);
      final ruta = await a.leerRuta();
      expect(ruta.map((p) => p['paquete_id']), [1, 2]);
      expect(ruta.first['destinatario'], 'Ana López 1');
    });
  });
}

void main() {
  sqfliteFfiInit();
  probarAlmacen('sqflite (Android y Windows)', () async {
    // Cada prueba empieza con una base vacía en memoria.
    await databaseFactoryFfiNoIsolate.deleteDatabase(inMemoryDatabasePath);
    return AlmacenSqlite.abrir(
      fabrica: databaseFactoryFfiNoIsolate,
      ruta: inMemoryDatabasePath,
    );
  });
  probarAlmacen('shared_preferences (web)', () async {
    SharedPreferences.setMockInitialValues({});
    return AlmacenPreferencias.abrir();
  });
  probarAlmacen('memoria (pruebas)', () async => AlmacenMemoria());

  test('Cerrar y abrir la app conserva la sesión', () async {
    final almacen = AlmacenMemoria();
    Sesion(almacen).iniciar('token-rep', 'repartidor');
    final otraVez = Sesion(almacen);
    await otraVez.restaurar();
    expect(otraVez.iniciada, isTrue);
    expect(otraVez.rol, 'repartidor');
    otraVez.cerrar();
    final tercera = Sesion(almacen);
    await tercera.restaurar();
    expect(tercera.iniciada, isFalse);
  });

  testWidgets('Cerrar y abrir la app sin señal muestra la ruta guardada', (
    tester,
  ) async {
    final almacen = AlmacenMemoria();
    final api = ApiFalsa([paradaJson(1, 'en_ruta'), paradaJson(2, 'en_ruta')]);
    await abrirRepartidor(tester, api, almacen: almacen);
    expect(find.text('Ana López 2'), findsOneWidget);

    // Se cierra la app y se abre otra vez, ya sin datos móviles.
    await tester.pumpWidget(const SizedBox());
    api.sinRed = true;
    await abrirRepartidor(tester, api, almacen: almacen);
    expect(find.text('Ana López 1'), findsOneWidget);
    expect(find.text('Ana López 2'), findsOneWidget);
    expect(find.textContaining('ves la ruta guardada'), findsOneWidget);
  });

  testWidgets('Lo que quedó en cola se manda solo al abrir la app con señal', (
    tester,
  ) async {
    final almacen = AlmacenMemoria();
    await almacen.encolar(_pendiente('clave-de-ayer', 1));
    final api = ApiFalsa([paradaJson(1, 'en_ruta')]);
    await abrirRepartidor(tester, api, almacen: almacen);
    expect(api.claves, {'clave-de-ayer'});
    expect(await almacen.pendientes(), isEmpty);
    expect(find.byKey(const Key('aviso_cola')), findsNothing);
  });
}
