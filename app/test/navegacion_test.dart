import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zonalia/estado/sesion.dart';

import 'apoyo_app.dart';

/// Navegación de toda la app (#43): cada rol ve sus secciones y cada una se abre.
Future<void> abrir(WidgetTester tester, String rol, double ancho) async {
  tester.view.physicalSize = Size(ancho, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(appDePrueba(Sesion()..iniciar('t', rol), soloPanel));
  await tester.pumpAndSettle();
}

/// Toca una sección. En el teléfono, las que no caben en la barra están en "Más".
Future<void> tocarSeccion(WidgetTester tester, String seccion) async {
  if (find.text(seccion).evaluate().isEmpty) {
    await tester.tap(find.text('Más'));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text(seccion).last);
  await tester.pumpAndSettle();
}

String tituloActual(WidgetTester tester) =>
    (tester.widget<AppBar>(find.byType(AppBar)).title! as Text).data!;

void main() {
  for (final ancho in [400.0, 1000.0]) {
    final forma = ancho < 600 ? 'teléfono' : 'escritorio';

    testWidgets('El administrador abre todas las secciones ($forma)', (
      tester,
    ) async {
      await abrir(tester, 'admin', ancho);
      for (final seccion in [
        'Paquetes',
        'Manifiesto',
        'Mapa',
        'Reportes',
        'Usuarios',
        'Inicio',
      ]) {
        await tocarSeccion(tester, seccion);
        expect(tituloActual(tester), seccion);
      }
    });

    testWidgets('El supervisor no tiene Usuarios ($forma)', (tester) async {
      await abrir(tester, 'supervisor', ancho);
      expect(find.text('Usuarios'), findsNothing);
      await tester.tap(find.text('Paquetes').last);
      await tester.pumpAndSettle();
      expect(tituloActual(tester), 'Paquetes');
    });
  }

  testWidgets('En el teléfono el admin tiene 5 botones y "Más" (1.2)', (
    tester,
  ) async {
    await abrir(tester, 'admin', 400);
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(find.text('Más'), findsOneWidget);
    expect(find.text('Usuarios'), findsNothing);
    await tester.tap(find.text('Más'));
    await tester.pumpAndSettle();
    expect(find.text('Reportes'), findsOneWidget);
    expect(find.text('Usuarios'), findsOneWidget);
  });

  testWidgets('El supervisor en teléfono no necesita "Más"', (tester) async {
    await abrir(tester, 'supervisor', 400);
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(find.text('Más'), findsNothing);
  });

  testWidgets('Cerrar sesión regresa al login', (tester) async {
    await abrir(tester, 'supervisor', 1000);
    await tester.tap(find.byTooltip('Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('boton_entrar')), findsOneWidget);
  });
}
