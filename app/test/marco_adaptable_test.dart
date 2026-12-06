import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zonalia/estado/sesion.dart';
import 'package:zonalia/ui/seccion.dart';
import 'package:zonalia/ui/tour/marcas_tour.dart';

import 'apoyo_app.dart';

Future<void> abrirConAncho(WidgetTester tester, double ancho) async {
  tester.view.physicalSize = Size(ancho, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    appDePrueba(Sesion()..iniciar('token-de-prueba', 'admin'), soloPanel),
  );
}

void main() {
  testWidgets('En teléfono usa la navegación inferior', (tester) async {
    await abrirConAncho(tester, 400);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('En escritorio y web usa el riel lateral', (tester) async {
    await abrirConAncho(tester, 1000);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('Tocar una sección cambia el contenido', (tester) async {
    await abrirConAncho(tester, 400);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Mapa'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Mapa'), findsOneWidget);
  });

  testWidgets('El tutorial puede pedir abrir una sección (1.2)', (
    tester,
  ) async {
    await abrirConAncho(tester, 1000);
    await tester.pumpAndSettle();
    MarcasTour.seccionPedida.value = 'Reportes';
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Reportes'), findsOneWidget);
    expect(MarcasTour.seccionActual.value, 'Reportes');
    expect(MarcasTour.seccionPedida.value, isNull);
  });

  testWidgets('Cada botón del menú tiene su marca para el tutorial', (
    tester,
  ) async {
    await abrirConAncho(tester, 1300);
    await tester.pumpAndSettle();
    for (final s in seccionesPara('admin')) {
      expect(
        MarcasTour.visible(MarcasTour.menu(s.titulo)),
        isTrue,
        reason: s.titulo,
      );
    }
    expect(find.byKey(const Key('menu_lateral')), findsOneWidget);
  });
}
