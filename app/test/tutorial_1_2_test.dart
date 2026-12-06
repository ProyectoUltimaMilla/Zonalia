import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zonalia/ui/pantallas/pantalla_asignacion.dart'
    show AvatarIniciales;
import 'package:zonalia/ui/seccion.dart';
import 'package:zonalia/ui/tour/ayuda_pantalla.dart';
import 'package:zonalia/ui/tour/coach_marks.dart';
import 'package:zonalia/ui/tour/marcas_tour.dart';
import 'package:zonalia/ui/tour/primera_vez.dart';
import 'package:zonalia/ui/tour/tour_guiado.dart';

import 'apoyo_ruta.dart';

/// Tutorial de la versión 1.2: coach marks sobre los botones reales, ayuda por
/// pantalla y tutorial automático la primera vez.
Future<void> tocarAyuda(
  WidgetTester tester, {
  String llave = 'boton_tutorial',
}) async {
  await tester.tap(find.byKey(Key(llave)));
  await tester.pumpAndSettle();
  // El ? abre el Centro de ayuda; "Muéstramelo" señala los botones.
  await tester.tap(find.byKey(const Key('ayuda_mostrar')));
  await tester.pumpAndSettle();
}

void main() {
  group('Coach marks', () {
    testWidgets('Señala el botón real: oscurece y lo rodea con un aro', (
      tester,
    ) async {
      await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'en_ruta')]));
      await tocarAyuda(tester);
      expect(find.byKey(const Key('tour')), findsOneWidget);
      expect(find.text('Tus paradas'), findsOneWidget);
      expect(find.byKey(const Key('tour_fondo')), findsOneWidget);
      expect(find.byKey(const Key('tour_aro')), findsOneWidget);
    });

    testWidgets('Si el botón no está en pantalla, la burbuja sale sin aro', (
      tester,
    ) async {
      // Sin paradas en ruta no hay "Confirmar entrega" que señalar.
      await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'asignado')]));
      mostrarCoach(tester.element(find.byKey(const Key('boton_tutorial'))), [
        const PasoTour(
          Icons.check,
          'Confirmar',
          'Texto',
          marcas: [MarcasTour.repConfirmar],
        ),
      ]);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tour')), findsOneWidget);
      expect(find.byKey(const Key('tour_aro')), findsNothing);
    });

    testWidgets('Se maneja con teclado: flechas, Enter y Esc', (tester) async {
      await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'en_ruta')]));
      await tocarAyuda(tester);
      final total = ayudaDe(AyudaPantalla.misEntregas).length;
      expect(find.text('Paso 1 de $total'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('Paso 2 de $total'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(find.text('Paso 1 de $total'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Paso 2 de $total'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tour')), findsNothing);
    });

    testWidgets('Saltar cierra el tutorial', (tester) async {
      await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'en_ruta')]));
      await tocarAyuda(tester);
      await tester.tap(find.byKey(const Key('tour_saltar')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tour')), findsNothing);
    });
  });

  group('Ayuda por pantalla', () {
    testWidgets(
      'El ? de Mis entregas termina ofreciendo el tutorial completo',
      (tester) async {
        await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'en_ruta')]));
        await tocarAyuda(tester);
        final total = ayudaDe(AyudaPantalla.misEntregas).length;
        for (var i = 1; i < total; i++) {
          await tester.tap(find.byKey(const Key('tour_siguiente')));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.byKey(const Key('tour_completo')));
        await tester.pumpAndSettle();
        expect(find.text('Bienvenido a Zonalia'), findsOneWidget);
        expect(
          find.text('Paso 1 de ${pasosPara('repartidor').length}'),
          findsOneWidget,
        );
      },
    );

    testWidgets('Detalle, Confirmar y No se pudo tienen su propia ayuda', (
      tester,
    ) async {
      await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'en_ruta')]));
      await tester.tap(find.byKey(const Key('parada_1')));
      await tester.pumpAndSettle();
      await tocarAyuda(tester, llave: 'boton_ayuda');
      expect(find.text('Datos de la entrega'), findsOneWidget);
      expect(find.byKey(const Key('tour_aro')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('boton_entregado')));
      await tester.pumpAndSettle();
      await tocarAyuda(tester, llave: 'boton_ayuda');
      expect(find.text('Foto de evidencia'), findsWidgets);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('boton_fallido')));
      await tester.pumpAndSettle();
      await tocarAyuda(tester, llave: 'boton_ayuda');
      expect(find.text('Motivo'), findsWidgets);
    });

    test('Cada sección del menú tiene su ayuda y cada paso señala algo', () {
      for (final rol in ['admin', 'supervisor']) {
        for (final s in seccionesPara(rol)) {
          final pasos = ayudaDe(s.titulo, rol: rol);
          expect(pasos, isNotEmpty, reason: '$rol: ${s.titulo}');
          for (final p in pasos) {
            expect(p.marcas, isNotEmpty, reason: '${s.titulo}: ${p.titulo}');
            expect(p.seccion, s.titulo, reason: p.titulo);
          }
        }
      }
    });

    test('El tutorial completo dice qué sección abrir para cada paso', () {
      for (final paso in pasosPara('admin')) {
        if (paso.seccion != null) {
          expect(
            seccionesPara('admin').map((s) => s.titulo),
            contains(paso.seccion),
          );
        }
      }
      // Demo de fallas solo en escritorio.
      expect(
        pasosPara('admin', escritorio: false).map((p) => p.titulo),
        isNot(contains('Demo de fallas')),
      );
    });
  });

  group('Primera vez', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      MarcasTour.primeraVezAutomatica = true;
    });
    tearDown(() => MarcasTour.primeraVezAutomatica = false);

    testWidgets('Sale solo la primera vez y no la segunda', (tester) async {
      await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'en_ruta')]));
      await tester.pumpAndSettle();
      expect(find.text('Bienvenido a Zonalia'), findsOneWidget);
      await tester.tap(find.byKey(const Key('tour_saltar')));
      await tester.pumpAndSettle();

      // Cerrar y abrir la app con el mismo usuario: ya no sale.
      await tester.pumpWidget(const SizedBox());
      await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'en_ruta')]));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tour')), findsNothing);
    });

    test('Se guarda por usuario y por rol', () async {
      expect(await PrimeraVez.pendiente('supervisor', '7'), isTrue);
      await PrimeraVez.marcar('supervisor', '7');
      expect(await PrimeraVez.pendiente('supervisor', '7'), isFalse);
      expect(await PrimeraVez.pendiente('supervisor', '8'), isTrue);
      expect(await PrimeraVez.pendiente('admin', '7'), isTrue);
    });

    test('El usuario se lee del token (campo sub)', () {
      final datos = base64Url.encode(utf8.encode('{"sub":"7","rol":"admin"}'));
      expect(usuarioDelToken('a.$datos.c'), '7');
      expect(usuarioDelToken('no-es-jwt'), 'sin_usuario');
      expect(usuarioDelToken(null), 'sin_usuario');
    });
  });

  test('Iniciales de los avatares', () {
    expect(AvatarIniciales.iniciales('Beatriz Loera'), 'BL');
    expect(AvatarIniciales.iniciales('  ana  '), 'A');
  });
}
