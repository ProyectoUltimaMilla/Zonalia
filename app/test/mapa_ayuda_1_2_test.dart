import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zonalia/ui/seccion.dart';
import 'package:zonalia/ui/tour/explicaciones.dart';

import 'apoyo_ruta.dart';
import 'marco_adaptable_test.dart' show abrirConAncho;
import 'pantalla_mapa_test.dart' show abrirMapa, puntos;

/// Versión 1.2 (A4): pines nuevos del mapa y Centro de ayuda del botón ?.
void main() {
  group('Mapa', () {
    testWidgets('Pines en gota con palomita o tache y leyenda con conteo', (
      tester,
    ) async {
      await abrirMapa(tester, puntos);
      expect(
        find.descendant(
          of: find.byKey(const Key('marcador_JT0001')),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('marcador_JT0002')),
          matching: find.byIcon(Icons.close_rounded),
        ),
        findsOneWidget,
      );
      final leyenda = find.byKey(const Key('leyenda_mapa'));
      expect(leyenda, findsOneWidget);
      expect(
        find.descendant(of: leyenda, matching: find.text('Entregadas')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: leyenda, matching: find.text('1')),
        findsNWidgets(2),
      );
    });

    testWidgets('El recorrido marca la primera y la última entrega', (
      tester,
    ) async {
      await abrirMapa(tester, puntos.reversed.toList(), rol: 'repartidor');
      await tester.tap(find.byKey(const Key('boton_mapa')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('marcador_JT0001')),
          matching: find.byKey(const Key('pin_inicio')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('marcador_JT0002')),
          matching: find.byKey(const Key('pin_fin')),
        ),
        findsOneWidget,
      );
      expect(find.text('Tu recorrido'), findsOneWidget);
    });

    testWidgets('Acercar, alejar, ver todas y centrar en un pin', (
      tester,
    ) async {
      await abrirMapa(tester, puntos);
      for (final llave in ['mapa_acercar', 'mapa_alejar', 'mapa_encuadrar']) {
        await tester.tap(find.byKey(Key(llave)));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const Key('marcador_JT0001')));
      await tester.pumpAndSettle();
      expect(find.text('Zona Norte'), findsOneWidget);
      await tester.tap(find.byKey(const Key('centrar_punto')));
      await tester.pumpAndSettle();
      expect(find.text('Guía JT0001'), findsNothing);
    });
  });

  group('Centro de ayuda', () {
    testWidgets('El ? explica cada botón de la pantalla, no solo la recorre', (
      tester,
    ) async {
      await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'en_ruta')]));
      await tester.tap(find.byKey(const Key('boton_tutorial')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('centro_ayuda')), findsOneWidget);
      expect(find.byKey(const Key('tour')), findsNothing);
      expect(find.text('Mis entregas'), findsWidgets);
      final botones = explicacionDe('Mis entregas', rol: 'repartidor')!.botones;
      for (final b in botones) {
        await tester.scrollUntilVisible(
          find.byKey(Key('ayuda_boton_${b.nombre}')),
          200,
          scrollable: find
              .descendant(
                of: find.byKey(const Key('ayuda_lista')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(find.text(b.queHace), findsOneWidget);
      }
    });

    testWidgets('Señálamelo resalta ese botón en la pantalla real', (
      tester,
    ) async {
      await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'en_ruta')]));
      await tester.tap(find.byKey(const Key('boton_tutorial')));
      await tester.pumpAndSettle();
      // Sin paquetes por salir no hay "Iniciar ruta": no ofrece señalarlo.
      expect(find.byKey(const Key('senalar_Iniciar ruta')), findsNothing);
      await tester.ensureVisible(
        find.byKey(const Key('senalar_Confirmar entrega')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('senalar_Confirmar entrega')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('centro_ayuda')), findsNothing);
      expect(find.byKey(const Key('tour_aro')), findsOneWidget);
    });

    testWidgets('El buscador encuentra botones de cualquier pantalla', (
      tester,
    ) async {
      await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'en_ruta')]));
      await tester.tap(find.byKey(const Key('boton_tutorial')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('ayuda_buscar')), 'foto');
      await tester.pumpAndSettle();
      expect(find.text('Resultados'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('resultado_Confirmar entrega_Tomar foto')),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('ayuda_lista')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Confirmar entrega'), findsWidgets);
      await tester.enterText(find.byKey(const Key('ayuda_buscar')), 'xyzw');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ayuda_sin_resultados')), findsOneWidget);
    });

    testWidgets('Desde la ayuda se abre el tutorial completo', (tester) async {
      await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'en_ruta')]));
      await tester.tap(find.byKey(const Key('boton_tutorial')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ayuda_tutorial')));
      await tester.pumpAndSettle();
      expect(find.text('Bienvenido a Zonalia'), findsOneWidget);
    });

    testWidgets(
      'En escritorio es un panel a la derecha con atajos de teclado',
      (tester) async {
        await abrirConAncho(tester, 1300);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('boton_tutorial')));
        await tester.pumpAndSettle();
        final panel = tester.getRect(find.byKey(const Key('centro_ayuda')));
        expect(panel.width, 440);
        expect(panel.right, greaterThan(1250));
        await tester.scrollUntilVisible(
          find.byKey(const Key('ayuda_atajos')),
          300,
          scrollable: find
              .descendant(
                of: find.byKey(const Key('ayuda_lista')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(find.text('Esc'), findsOneWidget);
        await tester.tap(find.byKey(const Key('ayuda_cerrar')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('centro_ayuda')), findsNothing);
      },
    );

    test('Cada pantalla de cada rol tiene su explicación completa', () {
      for (final rol in ['admin', 'supervisor', 'repartidor']) {
        for (final escritorio in [true, false]) {
          for (final p in pantallasDe(rol, escritorio: escritorio)) {
            final e = explicacionDe(p, rol: rol);
            expect(e, isNotNull, reason: '$p ($rol)');
            expect(e!.botones, isNotEmpty, reason: p);
            for (final b in e.botones) {
              expect(b.queHace.length, greaterThan(15), reason: b.nombre);
            }
          }
          if (rol != 'repartidor') {
            for (final s in seccionesPara(rol, escritorio: escritorio)) {
              expect(
                pantallasDe(rol, escritorio: escritorio),
                contains(s.titulo),
                reason: s.titulo,
              );
            }
          }
        }
      }
    });
  });
}
