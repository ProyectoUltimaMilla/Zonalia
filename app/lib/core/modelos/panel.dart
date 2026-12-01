/// Datos del panel de inicio (#43).
library;

/// Estado de un nodo según GET /monitoreo (#32).
class EstadoNodo {
  const EstadoNodo(this.nodo, this.estado, this.medidoEn, this.detalle);

  factory EstadoNodo.desdeJson(Map<String, dynamic> json) => EstadoNodo(
    json['nodo'] as String,
    json['estado'] as String,
    json['medido_en'] == null
        ? null
        : DateTime.parse(json['medido_en'] as String).toLocal(),
    json['motivo'] as String?,
  );

  final String nodo;

  /// arriba, caido o sin_datos.
  final String estado;
  final DateTime? medidoEn;

  /// Por qué está caído, si la API lo dice (por ejemplo, ConnectionTimeout).
  final String? detalle;
}

/// Cómo va el día en una zona (GET /resumen-del-dia).
class ResumenZona {
  const ResumenZona({
    required this.zonaId,
    required this.nombre,
    required this.porAsignar,
    required this.asignados,
    required this.enRuta,
    required this.entregados,
    required this.fallidos,
  });

  factory ResumenZona.desdeJson(Map<String, dynamic> json) => ResumenZona(
    zonaId: json['zona_id'] as int,
    nombre: json['nombre'] as String,
    porAsignar: json['por_asignar'] as int,
    asignados: json['asignados'] as int,
    enRuta: json['en_ruta'] as int,
    entregados: json['entregados'] as int,
    fallidos: json['fallidos'] as int,
  );

  final int zonaId;
  final String nombre;
  final int porAsignar;
  final int asignados;
  final int enRuta;
  final int entregados;
  final int fallidos;

  /// De lo asignado hoy, qué parte ya terminó (entregado o fallido), de 0 a 1.
  double get avance => asignados == 0 ? 0 : (entregados + fallidos) / asignados;
}

/// Nombre de cada nodo, para que el panel se entienda sin saber el ADR-003.
const nombresNodo = {
  'N1': 'N1 · API y web',
  'N2': 'N2 · Base primaria',
  'N3': 'N3 · Réplica',
  'N4': 'N4 · Analítica',
};
