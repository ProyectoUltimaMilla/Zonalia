import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zonalia/ui/animacion/animacion.dart';
import 'package:zonalia/ui/componentes/componentes.dart';
import 'package:zonalia/ui/tema/tema_zonalia.dart';
import 'package:zonalia/ui/tour/marcas_tour.dart';

/// Envuelve un widget en la app con el tema de Zonalia. [reducido] simula que el
/// usuario pidió "reducir movimiento" en su sistema.
Widget conTema(Widget hijo, {bool reducido = false}) => MaterialApp(
  theme: TemaZonalia.claro,
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reducido),
      child: Scaffold(body: Center(child: hijo)),
    ),
  ),
);

void main() {
  group('Sistema de diseño (1.2)', () {
    test('El tema usa la fuente de Zonalia y los colores fijos no cambian', () {
      expect(TemaZonalia.claro.textTheme.bodyMedium?.fontFamily, fuenteZonalia);
      expect(
        TemaZonalia.oscuro.textTheme.bodyMedium?.fontFamily,
        fuenteZonalia,
      );
      expect(PaletaZonalia.deEstado('entregado'), const Color(0xFF2E7D32));
      expect(PaletaZonalia.deEstado('en_ruta'), const Color(0xFFF5A623));
      expect(PaletaZonalia.deEstado('fallido'), const Color(0xFFC62828));
      expect(PaletaZonalia.deEstado('por_asignar'), const Color(0xFF757575));
    });

    test('El tema oscuro usa fondo azul noche, no negro', () {
      expect(
        TemaZonalia.oscuro.scaffoldBackgroundColor,
        PaletaZonalia.fondoOscuro,
      );
    });

    testWidgets('El número cuenta hasta su valor', (tester) async {
      await tester.pumpWidget(conTema(const NumeroAnimado(42)));
      expect(find.text('42'), findsNothing); // empieza en 0
      await tester.pumpAndSettle();
      expect(find.text('42'), findsOneWidget);
    });

    testWidgets('Con "reducir movimiento" el número sale completo de una vez', (
      tester,
    ) async {
      await tester.pumpWidget(conTema(const NumeroAnimado(42), reducido: true));
      await tester.pump();
      expect(find.text('42'), findsOneWidget);
    });

    testWidgets('El botón principal muestra puntos y no se toca al cargar', (
      tester,
    ) async {
      var toques = 0;
      await tester.pumpWidget(
        conTema(
          BotonPrincipal(
            texto: 'Entrar',
            cargando: true,
            onPressed: () => toques++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PuntosDeCarga), findsOneWidget);
      expect(find.text('Entrar'), findsNothing);
      await tester.tap(find.byType(FilledButton));
      expect(toques, 0);
    });

    testWidgets('El estado vacío trae ícono, texto y su acción', (
      tester,
    ) async {
      var toques = 0;
      await tester.pumpWidget(
        conTema(
          EstadoVacio(
            icono: Icons.inbox_rounded,
            titulo: 'Sin paquetes',
            texto: 'Importa el manifiesto.',
            accion: FilledButton(
              onPressed: () => toques++,
              child: const Text('Importar'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sin paquetes'), findsOneWidget);
      await tester.tap(find.text('Importar'));
      expect(toques, 1);
    });

    testWidgets('El aviso de error ofrece Reintentar', (tester) async {
      var toques = 0;
      await tester.pumpWidget(
        conTema(AvisoError('No hay conexión', onReintentar: () => toques++)),
      );
      await tester.tap(find.text('Reintentar'));
      expect(toques, 1);
    });

    testWidgets('Degradado, barra, palomita y esqueleto se dibujan', (
      tester,
    ) async {
      await tester.pumpWidget(
        conTema(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DegradadoVivo(child: SizedBox(width: 100, height: 40)),
              SizedBox(
                width: 200,
                child: BarraSegmentada(
                  partes: [
                    (3, PaletaZonalia.entregado),
                    (1, PaletaZonalia.fallido),
                  ],
                ),
              ),
              PalomitaAnimada(tamano: 80),
              SizedBox(width: 200, child: Brillo(child: Esqueleto())),
              ChipEstado(estado: 'entregado', texto: 'Entregado'),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DegradadoVivo), findsOneWidget);
      expect(find.bySemanticsLabel('Entrega confirmada'), findsOneWidget);
      expect(find.bySemanticsLabel('Estado: Entregado'), findsOneWidget);
    });

    testWidgets('La entrada escalonada termina visible', (tester) async {
      await tester.pumpWidget(
        conTema(const Aparecer(indice: 3, child: Text('Hola'))),
      );
      await tester.pumpAndSettle();
      final opacidad = tester.widget<FadeTransition>(
        find
            .ancestor(
              of: find.text('Hola'),
              matching: find.byType(FadeTransition),
            )
            .first,
      );
      expect(opacidad.opacity.value, 1);
    });
  });

  group('Marcas del tutorial', () {
    testWidgets('Cada id tiene siempre la misma llave y se encuentra', (
      tester,
    ) async {
      expect(MarcasTour.de('x'), same(MarcasTour.de('x')));
      expect(MarcasTour.visible(MarcasTour.ayuda), isFalse);
      await tester.pumpWidget(
        conTema(
          MarcaTour(
            MarcasTour.ayuda,
            child: IconButton(onPressed: () {}, icon: const Icon(Icons.help)),
          ),
        ),
      );
      expect(MarcasTour.visible(MarcasTour.ayuda), isTrue);
      expect(MarcasTour.menu('Mapa'), 'menu_Mapa');
    });
  });
}
