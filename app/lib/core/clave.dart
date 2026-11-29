import 'dart:math';

/// UUID versión 4 para la clave de idempotencia de una entrega (#27).
/// Si la app manda la misma confirmación dos veces (por ejemplo, se cortó la red
/// y el repartidor vuelve a tocar "Enviar"), la API ve la misma clave y la guarda una vez.
String nuevaClave([Random? azar]) {
  final generador = azar ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => generador.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // versión 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variante RFC 4122
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
