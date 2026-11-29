import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zonalia/core/api/cliente_api.dart';
import 'package:zonalia/core/clave.dart';

void main() {
  test('La clave es un UUID versión 4 y no se repite', () {
    final formato = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    final claves = {for (var i = 0; i < 500; i++) nuevaClave(Random(i))};
    expect(claves.length, 500);
    expect(claves.every(formato.hasMatch), isTrue);
  });

  test('getLista regresa la lista y toma el token de la sesión', () async {
    String? token = 'uno';
    late http.Request recibida;
    final api = ClienteApi(
      cliente: MockClient((p) async {
        recibida = p;
        return http.Response(
          jsonEncode([
            {'a': 1},
            {'a': 2},
          ]),
          200,
        );
      }),
      base: 'http://api',
      obtenerToken: () => token,
    );
    expect((await api.getLista('/zonas')).length, 2);
    expect(recibida.headers['Authorization'], 'Bearer uno');
    token = null;
    await api.getLista('/zonas');
    expect(recibida.headers.containsKey('Authorization'), isFalse);
  });

  test('Una foto muy grande da un mensaje claro', () async {
    final api = ClienteApi(
      cliente: MockClient((_) async => http.Response('{}', 413)),
      base: 'http://api',
    );
    await expectLater(
      api.postFormulario('/entregas', {'a': 'b'}),
      throwsA(
        isA<ErrorApi>().having((e) => e.mensaje, 'mensaje', contains('5 MB')),
      ),
    );
  });
}
