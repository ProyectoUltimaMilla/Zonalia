import 'package:flutter/widgets.dart';

/// Reglas de movimiento de toda la app.
///
/// - Si el sistema pide "reducir movimiento" (MediaQuery.disableAnimations), nada se
///   anima: todo aparece ya en su lugar, igual de completo.
/// - [bucles] apaga las animaciones que nunca terminan (degradado que se mueve,
///   shimmer, pulso). Las pruebas lo ponen en false (test/flutter_test_config.dart)
///   para que pumpAndSettle no espere para siempre.
abstract final class Movimiento {
  static bool bucles = true;

  /// El usuario pidió reducir movimiento.
  static bool reducido(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// La duración normal, o cero si se pidió reducir movimiento.
  static Duration duracion(BuildContext context, Duration normal) =>
      reducido(context) ? Duration.zero : normal;

  /// Se pueden correr animaciones en bucle aquí.
  static bool buclesEn(BuildContext context) => bucles && !reducido(context);
}
