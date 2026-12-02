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
        'Rutas',
        'Reportes',
        'Usuarios',
        'Inicio',
      ]) {
        await tester.tap(find.text(seccion).last);
        await tester.pumpAndSettle();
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

  testWidgets('Cerrar sesión regresa al login', (tester) async {
    await abrir(tester, 'supervisor', 1000);
    await tester.tap(find.byTooltip('Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('boton_entrar')), findsOneWidget);
  });
}
