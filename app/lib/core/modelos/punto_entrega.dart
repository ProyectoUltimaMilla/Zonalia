/// Un punto del mapa de entregas (#54): dónde se confirmó una entrega.
/// No trae datos del destinatario, solo la guía.
class PuntoEntrega {
  const PuntoEntrega({
    required this.guia,
    required this.zonaId,
    required this.zona,
    required this.resultado,
    required this.latitud,
    required this.longitud,
    required this.registradaEn,
  });

  final String guia;
  final int zonaId;
  final String zona;
  final String resultado;
  final double latitud;
  final double longitud;
  final DateTime registradaEn;

  /// La API manda los decimales como texto ("21.910000") para no perder precisión.
  static double _numero(Object? valor) =>
      valor is num ? valor.toDouble() : double.parse(valor.toString());

  factory PuntoEntrega.desdeJson(Map<String, dynamic> json) => PuntoEntrega(
    guia: json['guia'] as String,
    zonaId: json['zona_id'] as int,
    zona: json['zona'] as String,
    resultado: json['resultado'] as String,
    latitud: _numero(json['latitud']),
    longitud: _numero(json['longitud']),
    registradaEn: DateTime.parse(json['registrada_en'] as String).toLocal(),
  );
}
