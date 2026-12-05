import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:zonalia/app.dart';
import 'package:zonalia/core/api/cliente_api.dart';
import 'package:zonalia/core/local/almacen_memoria.dart';
import 'package:zonalia/core/local/almacen_seguro.dart';
import 'package:zonalia/estado/sesion.dart';
import 'package:zonalia/ui/pantallas/pantalla_mapa.dart';

/// Bóveda en memoria para las pruebas (en la app es flutter_secure_storage).
class BovedaMemoria implements Boveda {
  final Map<String, String> datos = {};

  @override
  Future<String?> leer(String llave) async => datos[llave];

  @override
  Future<void> escribir(String llave, String valor) async =>
      datos[llave] = valor;

  @override
  Future<void> borrar(String llave) async => datos.remove(llave);
}

void main() {
  group('Token en el almacén seguro (#11 del plan 1.1.0)', () {
    test(
      'El token y el rol van a la bóveda, no al almacén sin cifrar',
      () async {
        final resto = AlmacenMemoria();
        final boveda = BovedaMemoria();
        final almacen = AlmacenSeguro(resto, boveda);

        await almacen.guardarSesion('tok', 'repartidor');

        expect(boveda.datos.values, containsAll(['tok', 'repartidor']));
        expect(await resto.leerSesion(), isNull);
        final leida = await almacen.leerSesion();
        expect(leida?.token, 'tok');
        expect(leida?.rol, 'repartidor');
      },
    );

    test('Una sesión vieja sin cifrar se borra y se pide entrar', () async {
      final resto = AlmacenMemoria();
      await resto.guardarSesion('token-viejo', 'admin');
      final almacen = AlmacenSeguro(resto, BovedaMemoria());

      expect(await almacen.leerSesion(), isNull);
      expect(await resto.leerSesion(), isNull);
    });

    test('Cerrar sesión borra la bóveda y la ruta guardada', () async {
      final resto = AlmacenMemoria();
      final boveda = BovedaMemoria();
      final almacen = AlmacenSeguro(resto, boveda);
      await almacen.guardarSesion('tok', 'repartidor');
      await almacen.guardarRuta([
        {'guia': 'ZON-1'},
      ]);

      await almacen.borrarSesion();

      expect(boveda.datos, isEmpty);
      expect(await almacen.leerRuta(), isEmpty);
    });
  });

  group('Mensajes claros (#8 del plan 1.1.0)', () {
    test('Sin red: código 0 y mensaje de datos móviles', () async {
      final api = ClienteApi(
        cliente: MockClient((_) async => throw http.ClientException('x')),
        base: 'http://api',
      );
      await expectLater(
        api.get('/health'),
        throwsA(
          isA<ErrorApi>()
              .having((e) => e.codigo, 'codigo', 0)
              .having((e) => e.mensaje, 'mensaje', mensajeSinRed),
        ),
      );
    });

    test('Certificado no confiable: código 0 y mensaje propio', () async {
      final api = ClienteApi(
        cliente: MockClient(
          (_) async => throw const HandshakeException(
            'CERTIFICATE_VERIFY_FAILED: unable to get local issuer certificate',
          ),
        ),
        base: 'https://api',
      );
      await expectLater(
        api.get('/health'),
        throwsA(
          isA<ErrorApi>()
              .having((e) => e.codigo, 'codigo', 0)
              .having((e) => e.mensaje, 'mensaje', mensajeCertificado),
        ),
      );
    });

    test('401 con token: avisa que expiró y cierra la sesión', () async {
      var expiro = false;
      final api = ClienteApi(
        cliente: MockClient((_) async => http.Response('{"detail":"x"}', 401)),
        base: 'http://api',
        alExpirar: () => expiro = true,
      )..token = 'caducado';
      await expectLater(
        api.get('/mi-ruta'),
        throwsA(
          isA<ErrorApi>().having(
            (e) => e.mensaje,
            'mensaje',
            mensajeSesionExpirada,
          ),
        ),
      );
      expect(expiro, isTrue);
    });

    test('401 sin token (login): no es sesión expirada', () async {
      var expiro = false;
      final api = ClienteApi(
        cliente: MockClient((_) async => http.Response('{"detail":"x"}', 401)),
        base: 'http://api',
        alExpirar: () => expiro = true,
      );
      await expectLater(
        api.post('/auth/login', {}),
        throwsA(isA<ErrorApi>().having((e) => e.codigo, 'codigo', 401)),
      );
      expect(expiro, isFalse);
    });

    testWidgets('Al expirar, la app regresa al login y lo avisa', (
      tester,
    ) async {
      PantallaMapa.mostrarMosaicos = false;
      final sesion = Sesion()..iniciar('t', 'admin');
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: sesion),
            Provider(
              create: (_) => ClienteApi(
                cliente: MockClient(
                  (_) async => http.Response('{"detail":"x"}', 401),
                ),
                base: 'http://api',
                obtenerToken: () => sesion.token,
                alExpirar: sesion.expirar,
              ),
            ),
          ],
          child: const ZonaliaApp(),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(sesion.iniciada, isFalse);
      expect(find.byKey(const Key('aviso_sesion')), findsOneWidget);
      expect(find.text(mensajeSesionExpirada), findsOneWidget);
    });
  });
}
