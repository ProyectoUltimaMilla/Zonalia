import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:zonalia/app.dart';
import 'package:zonalia/core/api/cliente_api.dart';
import 'package:zonalia/estado/sesion.dart';
import 'package:zonalia/ui/pantallas/formulario_usuario.dart';

import 'apoyo_app.dart';

http.Response _json(Object datos, int codigo) => http.Response.bytes(
  utf8.encode(jsonEncode(datos)),
  codigo,
  headers: {'content-type': 'application/json'},
);

/// API falsa de /usuarios y /zonas que se comporta como la del #28.
class ApiUsuarios {
  final List<Map<String, dynamic>> usuarios = [
    {
      'usuario_id': 1,
      'nombre_usuario': 'admin',
      'nombre_completo': 'Administración Zonalia',
      'rol': 'admin',
      'activo': true,
      'zona_id': null,
      'capacidad_diaria': null,
    },
    {
      'usuario_id': 5,
      'nombre_usuario': 'rep01',
      'nombre_completo': 'Beatriz Loera',
      'rol': 'repartidor',
      'activo': true,
      'zona_id': 1,
      'capacidad_diaria': 60,
    },
  ];
  final List<Map<String, dynamic>> zonas = [
    {'zona_id': 1, 'nombre': 'Centro', 'paquetes_por_asignar': 3},
    {'zona_id': 2, 'nombre': 'Norte', 'paquetes_por_asignar': 0},
  ];
  final List<http.Request> escrituras = [];
  Completer<http.Response>? respuestaPatch;

  Future<http.Response> responder(http.Request p) async {
    final panel = respuestaPanel(p); // la pantalla de Inicio (#43)
    if (panel != null) return panel;
    if (p.url.path == '/zonas') {
      return _json(zonas, 200);
    }
    if (p.url.path == '/usuarios' && p.method == 'GET') {
      return _json(usuarios, 200);
    }
    escrituras.add(p);
    final cuerpo = jsonDecode(p.body) as Map<String, dynamic>;
    if (p.method == 'POST') {
      if (usuarios.any(
        (u) => u['nombre_usuario'] == cuerpo['nombre_usuario'],
      )) {
        return _json({'detail': 'El usuario ya existe'}, 409);
      }
      final nuevo = {
        'usuario_id': 10,
        'activo': true,
        'zona_id': null,
        'capacidad_diaria': null,
        ...cuerpo,
      }..remove('contrasena');
      usuarios.add(nuevo);
      return _json(nuevo, 201);
    }
    final pendiente = respuestaPatch;
    if (p.method == 'PATCH' && pendiente != null) return pendiente.future;
    final id = int.parse(p.url.pathSegments.last);
    final usuario = usuarios.firstWhere((u) => u['usuario_id'] == id);
    usuario.addAll(cuerpo..remove('contrasena'));
    return _json(usuario, 200);
  }
}

Future<void> iniciarAppAdmin(
  WidgetTester tester,
  ApiUsuarios api, {
  double ancho = 1000,
  double alto = 900,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final sesion = Sesion()..iniciar('token-admin', 'admin');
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
}

Future<ApiUsuarios> abrirUsuarios(
  WidgetTester tester, {
  double ancho = 1000,
  ApiUsuarios? api,
}) async {
  final apiUsuarios = api ?? ApiUsuarios();
  await iniciarAppAdmin(tester, apiUsuarios, ancho: ancho);
  // En el teléfono (1.2), Usuarios está dentro de "Más".
  if (find.text('Usuarios').evaluate().isEmpty) {
    await tester.tap(find.text('Más'));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text('Usuarios').first);
  await tester.pumpAndSettle();
  return apiUsuarios;
}

Future<void> confirmarDialogo(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('boton_confirmar_dialogo')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('El supervisor no ve la sección de usuarios', (tester) async {
    await tester.pumpWidget(
      appDePrueba(Sesion()..iniciar('t', 'supervisor'), soloPanel),
    );
    expect(find.text('Usuarios'), findsNothing);
  });

  testWidgets('Lista, busca y filtra por rol', (tester) async {
    await abrirUsuarios(tester);
    expect(find.text('Beatriz Loera'), findsOneWidget);
    expect(find.textContaining('Centro · 60 paquetes al día'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('campo_busqueda')), 'admin');
    await tester.pump();
    expect(find.text('Beatriz Loera'), findsNothing);

    await tester.enterText(find.byKey(const Key('campo_busqueda')), '');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Repartidor'));
    await tester.pump();
    expect(find.text('Administración Zonalia'), findsNothing);
    expect(find.text('Beatriz Loera'), findsOneWidget);
  });

  testWidgets('Alta de repartidor: valida, confirma y manda los datos', (
    tester,
  ) async {
    final api = await abrirUsuarios(tester);
    await tester.tap(find.byKey(const Key('boton_nuevo_usuario')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('boton_guardar_usuario')));
    await tester.pumpAndSettle();
    expect(
      find.text('De 3 a 30: minúsculas, números, punto o guion bajo'),
      findsOneWidget,
    );
    expect(find.text('Escribe una contraseña'), findsOneWidget);
    expect(find.text('Elige la zona'), findsOneWidget);
    expect(api.escrituras, isEmpty);

    await tester.enterText(
      find.byKey(const Key('campo_nombre_usuario')),
      'rep99',
    );
    await tester.enterText(
      find.byKey(const Key('campo_nombre_completo')),
      'Luis Prueba',
    );
    await tester.enterText(
      find.byKey(const Key('campo_contrasena_nueva')),
      'ClaveLarga2026',
    );
    await tester.tap(find.byKey(const Key('campo_zona')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Norte').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_guardar_usuario')));
    await tester.pumpAndSettle();
    expect(find.text('¿Dar de alta a rep99?'), findsOneWidget);
    await confirmarDialogo(tester);

    final enviado = jsonDecode(api.escrituras.single.body);
    expect(enviado, {
      'nombre_usuario': 'rep99',
      'nombre_completo': 'Luis Prueba',
      'contrasena': 'ClaveLarga2026',
      'rol': 'repartidor',
      'zona_id': 2,
      'capacidad_diaria': 60,
    });
    expect(find.text('Se dio de alta a rep99.'), findsOneWidget);
    expect(find.text('Luis Prueba'), findsOneWidget);
  });

  testWidgets('Un usuario repetido muestra el error de la API', (tester) async {
    await abrirUsuarios(tester);
    await tester.tap(find.byKey(const Key('boton_nuevo_usuario')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('campo_nombre_usuario')),
      'rep01',
    );
    await tester.enterText(
      find.byKey(const Key('campo_nombre_completo')),
      'Otra Persona',
    );
    await tester.enterText(
      find.byKey(const Key('campo_contrasena_nueva')),
      'ClaveLarga2026',
    );
    await tester.tap(find.byKey(const Key('campo_rol')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supervisor').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('boton_guardar_usuario')));
    await tester.pumpAndSettle();
    await confirmarDialogo(tester);
    expect(find.text('El usuario ya existe'), findsOneWidget);
  });

  testWidgets('Dar de baja pide confirmación y manda solo activo=false', (
    tester,
  ) async {
    final api = await abrirUsuarios(tester);
    await tester.tap(find.byKey(const Key('usuario_5')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('interruptor_activo')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('boton_guardar_usuario')));
    await tester.pumpAndSettle();
    expect(find.text('¿Dar de baja a rep01?'), findsOneWidget);

    // Cancelar no manda nada.
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(api.escrituras, isEmpty);

    await tester.tap(find.byKey(const Key('boton_guardar_usuario')));
    await tester.pumpAndSettle();
    await confirmarDialogo(tester);
    expect(api.escrituras.single.method, 'PATCH');
    expect(api.escrituras.single.url.path, '/usuarios/5');
    expect(jsonDecode(api.escrituras.single.body), {'activo': false});
    expect(find.text('Baja'), findsOneWidget);
  });

  testWidgets('En teléfono también se llega a usuarios', (tester) async {
    await abrirUsuarios(tester, ancho: 400);
    expect(find.text('Beatriz Loera'), findsOneWidget);
  });

  test('Validaciones iguales a las de la API', () {
    expect(validarNombreUsuario('Ab'), isNotNull);
    expect(validarNombreUsuario('rep_01.b'), isNull);
    expect(validarContrasenaNueva('', obligatoria: false), isNull);
    expect(validarContrasenaNueva('corta', obligatoria: false), isNotNull);
    expect(validarCapacidad('0'), isNotNull);
    expect(validarCapacidad('201'), isNotNull);
    expect(validarCapacidad('60'), isNull);
  });

  group('Regresión #38', () {
    testWidgets('PATCH conserva un nombre original con espacios', (
      tester,
    ) async {
      final api = ApiUsuarios();
      const nombreOriginal = '  Beatriz Loera  ';
      api.usuarios.last['nombre_completo'] = nombreOriginal;
      await abrirUsuarios(tester, api: api);
      await tester.tap(find.byKey(const Key('usuario_5')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('campo_capacidad')), '75');
      await tester.tap(find.byKey(const Key('boton_guardar_usuario')));
      await tester.pumpAndSettle();

      final peticion = api.escrituras.single;
      expect(peticion.method, 'PATCH');
      expect(peticion.url.path, '/usuarios/5');
      expect(jsonDecode(peticion.body), {'capacidad_diaria': 75});
      expect(api.usuarios.last['nombre_completo'], nombreOriginal);
    });

    testWidgets('Guardar sin cambios omite PATCH', (tester) async {
      final api = ApiUsuarios();
      api.usuarios.last['nombre_completo'] = '  Beatriz Loera  ';
      await abrirUsuarios(tester, api: api);
      await tester.tap(find.byKey(const Key('usuario_5')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('boton_guardar_usuario')));
      await tester.pumpAndSettle();

      expect(api.escrituras, isEmpty);
      expect(find.byType(FormularioUsuario), findsNothing);
    });

    testWidgets('Editar conserva la zona actual inactiva', (tester) async {
      final api = ApiUsuarios();
      api.zonas.removeWhere((zona) => zona['zona_id'] == 1);
      await abrirUsuarios(tester, api: api);
      await tester.tap(find.byKey(const Key('usuario_5')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final zona = find.byKey(const Key('campo_zona'));
      expect(tester.state<FormFieldState<int>>(zona).value, 1);

      await tester.enterText(
        find.byKey(const Key('campo_nombre_completo')),
        'Beatriz Loera García',
      );
      await tester.tap(find.byKey(const Key('boton_guardar_usuario')));
      await tester.pumpAndSettle();

      expect(jsonDecode(api.escrituras.single.body), {
        'nombre_completo': 'Beatriz Loera García',
      });
      expect(api.usuarios.last['zona_id'], 1);
    });

    testWidgets('Cerrar durante PATCH maneja un error tardío', (tester) async {
      final respuesta = Completer<http.Response>();
      final api = ApiUsuarios()..respuestaPatch = respuesta;
      await abrirUsuarios(tester, api: api);
      await tester.tap(find.byKey(const Key('usuario_5')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('campo_capacidad')), '75');
      await tester.tap(find.byKey(const Key('boton_guardar_usuario')));
      await tester.pumpAndSettle();
      expect(api.escrituras.single.method, 'PATCH');

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(FormularioUsuario), findsNothing);
      respuesta.complete(_json({'detail': 'Error de prueba'}, 500));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Beatriz Loera'), findsOneWidget);
    });

    test('Las longitudes siguen los límites Unicode de la API', () {
      const caracter = '\u{1F680}';
      expect(validarNombreCompleto(caracter * 2), isNotNull);
      expect(validarNombreCompleto(caracter * 3), isNull);
      expect(validarNombreCompleto(caracter * 120), isNull);
      expect(validarNombreCompleto(caracter * 121), isNotNull);
      expect(validarNombreCompleto(' A '), isNull);
      expect(validarNombreCompleto('${'a' * 120} '), isNotNull);
      expect(
        validarContrasenaNueva(caracter * 9, obligatoria: true),
        isNotNull,
      );
      expect(validarContrasenaNueva(caracter * 10, obligatoria: true), isNull);
      expect(validarContrasenaNueva(caracter * 128, obligatoria: true), isNull);
      expect(
        validarContrasenaNueva(caracter * 129, obligatoria: true),
        isNotNull,
      );
      expect(validarNombreUsuario('ab'), isNotNull);
      expect(validarNombreUsuario('abc'), isNull);
      expect(validarNombreUsuario('a' * 30), isNull);
      expect(validarNombreUsuario('a' * 31), isNotNull);
    });

    testWidgets('El administrador navega en una ventana ancha y baja', (
      tester,
    ) async {
      await iniciarAppAdmin(tester, ApiUsuarios(), ancho: 700, alto: 360);

      expect(tester.takeException(), isNull);
      final usuarios = find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Usuarios'),
      );
      await tester.ensureVisible(usuarios);
      await tester.pumpAndSettle();
      await tester.tap(usuarios);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Beatriz Loera'), findsOneWidget);
    });
  });
}
