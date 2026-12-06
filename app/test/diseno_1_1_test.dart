import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zonalia/estado/sesion.dart';
import 'package:zonalia/ui/etiqueta_estado.dart';
import 'package:zonalia/ui/tema/tema_zonalia.dart';
import 'package:zonalia/ui/tour/tour_guiado.dart';

import 'apoyo_app.dart';
import 'apoyo_ruta.dart';
import 'pantalla_mapa_test.dart' show abrirMapa, puntos;
import 'pantalla_panel_test.dart' show ApiPanel, abrirPanel;

/// Diseño de la versión 1.1.0 (#141): tour, colores por estado, Inicio, Mis entregas,
/// login y ruta recorrida.
void main() {
  group('Tour guiado', () {
    testWidgets('El botón Ver tutorial abre el tour y avanza hasta terminar', (
      tester,
    ) async {
      await abrirPanel(tester, ApiPanel(), 'admin');
      await tester.tap(find.byKey(const Key('boton_tutorial')));
      await tester.pumpAndSettle();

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
      expect(titulos('admin'), contains('Nodos y usuarios'));
      expect(titulos('supervisor'), isNot(contains('Nodos y usuarios')));
      expect(titulos('repartidor'), contains('Confirma cada entrega'));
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

    testWidgets('El repartidor también tiene Ver tutorial', (tester) async {
      await abrirRepartidor(tester, ApiFalsa([paradaJson(1, 'asignado')]));
      await tester.tap(find.byKey(const Key('boton_tutorial')));
      await tester.pumpAndSettle();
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
