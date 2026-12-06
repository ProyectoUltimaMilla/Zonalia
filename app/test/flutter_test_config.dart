import 'dart:async';

import 'package:zonalia/ui/animacion/movimiento.dart';
import 'package:zonalia/ui/tour/marcas_tour.dart';

/// Se corre antes de cada archivo de pruebas. Apaga las animaciones en bucle
/// (degradado de marca, shimmer, pulso): nunca terminan y pumpAndSettle esperaría
/// para siempre. Las animaciones que sí terminan se siguen probando. También apaga
/// el tutorial automático de la primera vez (cada prueba lo abre cuando lo necesita).
Future<void> testExecutable(FutureOr<void> Function() pruebas) async {
  Movimiento.bucles = false;
  MarcasTour.primeraVezAutomatica = false;
  await pruebas();
}
