/// Una fila del manifiesto que no se guardó, con el motivo para corregirla.
class FilaRechazada {
  const FilaRechazada(this.guia, this.motivo);

  factory FilaRechazada.desdeJson(Map<String, dynamic> json) => FilaRechazada(
    json['guia']?.toString() ?? '',
    json['motivo']?.toString() ?? '',
  );

  final String guia;
  final String motivo;
}

/// Lo que responde POST /manifiestos (#30) al importar un archivo.
class ResultadoManifiesto {
  const ResultadoManifiesto({
    required this.guardados,
    required this.rechazados,
    this.manifiestoId,
    this.duplicadosEnArchivo = 0,
    this.error,
  });

  factory ResultadoManifiesto.desdeJson(Map<String, dynamic> json) =>
      ResultadoManifiesto(
        manifiestoId: json['manifiesto_id'] as int?,
        guardados: json['guardados'] as int? ?? 0,
        duplicadosEnArchivo: json['duplicados_en_archivo'] as int? ?? 0,
        rechazados: rechazadosDe(json['rechazados']),
      );

  static List<FilaRechazada> rechazadosDe(Object? lista) => [
    if (lista is List)
      for (final fila in lista.whereType<Map<String, dynamic>>())
        FilaRechazada.desdeJson(fila),
  ];

  final int? manifiestoId;
  final int guardados;
  final int duplicadosEnArchivo;
  final List<FilaRechazada> rechazados;

  /// Si no se guardó nada (409 o 422), el mensaje de la API; los rechazados
  /// se muestran igual para saber qué corregir.
  final String? error;
}
