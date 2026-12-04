import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zonalia/ui/marca/logo_zonalia.dart';
import 'package:zonalia/ui/tema/tema_zonalia.dart';

/// Logo dinámico: el repartidor en espacios chicos, las letras en franjas y el logo
/// completo en espacios amplios.
Future<void> ponerEn(WidgetTester tester, Size espacio, {double alto = 40}) =>
    tester.pumpWidget(
      MaterialApp(
        theme: TemaZonalia.claro,
        home: Center(
          child: SizedBox.fromSize(
            size: espacio,
            child: LogoZonalia(alto: alto),
          ),
        ),
      ),
    );

void main() {
  test('La regla elige la variante según el espacio', () {
    expect(LogoZonalia.elegirVariante(48, 48), VarianteLogo.mono);
    expect(LogoZonalia.elegirVariante(160, 20), VarianteLogo.letras);
    expect(LogoZonalia.elegirVariante(400, 180), VarianteLogo.completo);
    expect(LogoZonalia.elegirVariante(60, 180), VarianteLogo.mono);
  });

  testWidgets('En un cuadro chico sale el repartidor', (tester) async {
    await ponerEn(tester, const Size(48, 48), alto: 48);
    expect(find.byKey(const Key('logo_mono')), findsOneWidget);
  });

  testWidgets('En una franja ancha salen las letras', (tester) async {
    await ponerEn(tester, const Size(160, 20), alto: 20);
    expect(find.byKey(const Key('logo_letras')), findsOneWidget);
  });

  testWidgets('En un espacio amplio sale el logo completo', (tester) async {
    await ponerEn(tester, const Size(400, 180), alto: 180);
    expect(find.byKey(const Key('logo_completo')), findsOneWidget);
  });

  testWidgets('Sobre la barra azul usa la versión blanca', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 36,
            height: 36,
            child: LogoZonalia(alto: 36, sobreColor: true),
          ),
        ),
      ),
    );
    final imagen = tester.widget<Image>(find.byType(Image));
    expect(
      (imagen.image as AssetImage).assetName,
      'assets/marca/zonalia_mono_blanco.png',
    );
  });

  test('Cada estado tiene su color en la paleta', () {
    expect(PaletaZonalia.deEstado('entregado'), PaletaZonalia.entregado);
    expect(PaletaZonalia.deEstado('fallido'), PaletaZonalia.fallido);
    expect(PaletaZonalia.deEstado('en_ruta'), PaletaZonalia.enRuta);
    expect(PaletaZonalia.deEstado('asignado'), PaletaZonalia.pendiente);
    expect(TemaZonalia.claro.colorScheme.primary, PaletaZonalia.azul);
  });
}
