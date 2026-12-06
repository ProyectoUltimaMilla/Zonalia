import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zonalia/estado/sesion.dart';
import 'package:zonalia/ui/etiqueta_estado.dart';
import 'package:zonalia/ui/seccion.dart';
import 'package:zonalia/ui/tema/tema_zonalia.dart';
import 'package:zonalia/ui/tour/tour_guiado.dart';

import 'apoyo_app.dart';
import 'apoyo_ruta.dart';
import 'pantalla_mapa_test.dart' show abrirMapa, puntos;
import 'pantalla_panel_test.dart' show ApiPanel, abrirPanel;

/// Abre el tutorial completo desde el botón ? (como "Tutorial completo").
Future<void> abrirTourCompleto(WidgetTester tester, String rol) async {
  mostrarTour(tester.element(find.byKey(const Key('boton_tutorial'))), rol);
  await tester.pumpAndSettle();
}

/// Diseño de la versión 1.1.0 (#141): tour, colores por estado, Inicio, Mis entregas,
/// login y ruta recorrida. En la 1.2 el tour señala los botones reales (coach marks).
void main() {
  group('Tour guiado', () {
    testWidgets('El tutorial completo avanza hasta terminar', (tester) async {
      await abrirPanel(tester, ApiPanel(), 'admin');
      await abrirTourCompleto(tester, 'admin');

      final total = pasosPara('admin').length;
      expect(find.text('Paso 1 de $total'), findsOneWidget);
      for (var i = 1; i < total; i++) {
        await tester.tap(find.byKey(const Key('tour_siguiente')));
        await tester.pumpAndSettle();
      }
      expect(find.text('Paso $total de $total'), findsOneWidget);
      await tester.tap(find.text('Terminar'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tour')), findsNothing);
    });

    test('Cada rol ve solo lo que puede usar', () {
      String titulos(String rol) =>
          pasosPara(rol).map((p) => p.titulo).join(',');
      expect(titulos('admin'), contains('Estado de los nodos'));
      expect(titulos('admin'), contains('Usuarios'));
      expect(titulos('supervisor'), isNot(contains('Estado de los nodos')));
      expect(titulos('supervisor'), isNot(contains('Usuarios')));
      expect(titulos('supervisor'), isNot(contains('Demo de fallas')));
      expect(titulos('repartidor'), contains('Confirma cada entrega'));
      expect(titulos('repartidor'), contains('Cuando no se puede entregar'));
      expect(titulos('repartidor'), isNot(contains('Manifiesto')));
    });

    test('El tour explica cada sección que el rol tiene en la navegación', () {
      for (final rol in ['admin', 'supervisor']) {
        final titulos = pasosPara(rol).map((p) => p.titulo).join(',');
        for (final s in seccionesPara(rol)) {
          expect(titulos, contains(s.titulo), reason: '$rol: ${s.titulo}');
        }
      }
    });

    test('Cada sección dice dónde está y trae sus subfunciones', () {
      for (final rol in ['admin', 'supervisor', 'repartidor']) {
        for (final paso in pasosPara(rol)) {
          expect(paso.detalles, isNotEmpty, reason: '$rol: ${paso.titulo}');
        }
      }
      final reportes = pasosPara('supervisor')
          .firstWhere((p) => p.titulo == 'Reportes');
      expect(reportes.donde, 'Reportes');
      expect(reportes.detalles.length, greaterThanOrEqualTo(4));
    });

    testWidgets('El tour muestra dónde está la sección y la barra de avance', (
      tester,
    ) async {
      await abrirPanel(tester, ApiPanel(), 'supervisor');
      await abrirTourCompleto(tester, 'supervisor');
      expect(find.byKey(const Key('tour_avance')), findsOneWidget);
      // Paso 1 (bienvenida) no tiene "dónde"; el 2 (Cómo moverte) sí.
      expect(find.byKey(const Key('tour_donde')), findsNothing);
      await tester.tap(find.byKey(const Key('tour_siguiente')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tour_donde')), findsOneWidget);
      await tester.tap(find.text('Anterior'));
      await tester.pumpAndSettle();
      expect(
        find.text('Paso 1 de ${pasosPara('supervisor').length}'),
        findsOneWidget,
      );
    });
  });

  group('Colores fijos por estado', () {
    test('Verde entregado, ámbar en ruta, rojo fallido y gris por asignar', () {
      expect(PaletaZonalia.deEstado('entregado'), PaletaZonalia.entregado);
      expect(PaletaZonalia.deEstado('en_ruta'), PaletaZonalia.enRuta);
      expect(PaletaZonalia.deEstado('fallido'), PaletaZonalia.fallido);
      expect(PaletaZonalia.deEstado('por_asignar'), PaletaZonalia.pendiente);
      expect(PaletaZonalia.entregado, const Color(0xFF2E7D32));
      expect(PaletaZonalia.enRuta, const Color(0xFFF5A623));
      expect(PaletaZonalia.fallido, const Color(0xFFC62828));
      expect(PaletaZonalia.pendiente, const Color(0xFF757575));
    });

    testWidgets('La etiqueta usa el color y el texto del estado', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: EtiquetaEstado('en_ruta'))),
      );
      expect(find.text('En ruta'), findsOneWidget);
      final caja = tester.widget<Container>(find.byType(Container).first);
      expect((caja.decoration! as BoxDecoration).color, PaletaZonalia.enRuta);
    });
  });

  group('Inicio', () {
    testWidgets('Muestra los 4 números grandes del día', (tester) async {
      await abrirPanel(tester, ApiPanel(), 'supervisor');
      // Centro + Oriente de ApiPanel.
      expect(
        find.descendant(
          of: find.byKey(const Key('numero_entregados')),
          matching: find.text('66'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('numero_en_ruta')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('numero_fallidos')),
          matching: find.text('5'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('numero_por_asignar')),
          matching: find.text('52'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Sin paquetes hoy: mensaje y botón para importar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1000, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        appDePrueba(Sesion()..iniciar('t', 'supervisor'), soloPanel),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('panel_sin_datos')), findsOneWidget);
      expect(find.byKey(const Key('numero_entregados')), findsNothing);
      await tester.tap(find.byKey(const Key('boton_importar_manifiesto')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Manifiesto'), findsOneWidget);
    });
  });

  group('Mis entregas', () {
    testWidgets('En ruta: etiqueta ámbar y botón grande de Confirmar entrega', (
      tester,
    ) async {
      final api = ApiFalsa([
        paradaJson(1, 'en_ruta'),
        paradaJson(2, 'entregado', orden: 2),
      ]);
      await abrirRepartidor(tester, api);
      expect(find.byKey(const Key('confirmar_1')), findsOneWidget);
      expect(find.byKey(const Key('confirmar_2')), findsNothing);
      expect(find.text('En ruta'), findsOneWidget);
      expect(find.text('Entregado'), findsOneWidget);

      await tester.tap(find.byKey(const Key('confirmar_1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('boton_foto')), findsOneWidget);
    });

    testWidgets('El repartidor también tiene su tutorial', (tester) async {
      await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'asignado')]));
      await abrirTourCompleto(tester, 'repartidor');
      expect(find.text('Inicia tu ruta'), findsNothing);
      expect(find.text('Bienvenido a Zonalia'), findsOneWidget);
    });
  });

  group('Login', () {
    Future<void> abrirLogin(WidgetTester tester, Size tamano) async {
      tester.view.physicalSize = tamano;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(appDePrueba(Sesion(), soloPanel));
      await tester.pumpAndSettle();
    }

    testWidgets('En escritorio: panel de marca y tarjeta centrada', (
      tester,
    ) async {
      await abrirLogin(tester, const Size(1400, 900));
      expect(find.byKey(const Key('panel_marca')), findsOneWidget);
      expect(find.byKey(const Key('tarjeta_login')), findsOneWidget);
      expect(find.text('Cada paquete, en su zona.'), findsOneWidget);
    });

    testWidgets('En el teléfono: logo y frase arriba del formulario', (
      tester,
    ) async {
      await abrirLogin(tester, const Size(400, 800));
      expect(find.byKey(const Key('panel_marca')), findsNothing);
      expect(find.byKey(const Key('frase_login')), findsOneWidget);
    });
  });

  group('Ruta recorrida', () {
    testWidgets('El repartidor ve sus entregas numeradas en orden de hora', (
      tester,
    ) async {
      // Llegan desordenadas: la de las 18:00 primero.
      await abrirMapa(tester, puntos.reversed.toList(), rol: 'repartidor');
      await tester.tap(find.byKey(const Key('boton_mapa')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('marcador_JT0001')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('marcador_JT0002')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('El supervisor ve pines sin número', (tester) async {
      await abrirMapa(tester, puntos);
      expect(find.byKey(const Key('numero_1')), findsNothing);
      expect(find.byKey(const Key('marcador_JT0001')), findsOneWidget);
    });
  });
}
