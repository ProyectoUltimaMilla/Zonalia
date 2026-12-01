import 'dart:typed_data';

import 'cliente_api.dart';

/// Una de las 4 gráficas del análisis (#36) que sirve GET /reportes/{indicador} (#38).
class Indicador {
  const Indicador(this.clave, this.titulo);

  final String clave;
  final String titulo;
}

const List<Indicador> indicadores = [
  Indicador('paquetes-por-dia', 'Paquetes por día y zona'),
  Indicador('primer-intento', 'Entregas al primer intento'),
  Indicador('minutos-por-entrega', 'Minutos por entrega por repartidor'),
  Indicador('fallas-por-colonia', 'Colonias con más fallas'),
];

class ServicioReportes {
  ServicioReportes(this._api);

  final ClienteApi _api;

  /// La imagen PNG de la gráfica.
  Future<Uint8List> imagen(Indicador indicador) =>
      _api.getBytes('/reportes/${indicador.clave}');
}
