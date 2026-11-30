/// Datos de la pantalla de asignación (#40), tal como los manda la API (#21 y #28).
library;

/// Un paquete recibido que todavía no tiene repartidor (GET /paquetes?estado=recibido).
class PaquetePorAsignar {
  const PaquetePorAsignar({
    required this.paqueteId,
    required this.zonaId,
    required this.guia,
    required this.colonia,
    required this.codigoPostal,
  });

  factory PaquetePorAsignar.desdeJson(Map<String, dynamic> json) =>
      PaquetePorAsignar(
        paqueteId: json['paquete_id'] as int,
        zonaId: json['zona_id'] as int,
        guia: json['guia'] as String,
        colonia: json['colonia'] as String,
        codigoPostal: json['codigo_postal'] as String,
      );

  final int paqueteId;
  final int zonaId;
  final String guia;
  final String colonia;
  final String codigoPostal;
}

/// Un repartidor activo con su carga del día (GET /repartidores?zona_id=).
class RepartidorConCarga {
  const RepartidorConCarga({
    required this.usuarioId,
    required this.nombreCompleto,
    required this.zonaId,
    required this.capacidadDiaria,
    required this.cargaDelDia,
  });

  factory RepartidorConCarga.desdeJson(Map<String, dynamic> json) =>
      RepartidorConCarga(
        usuarioId: json['usuario_id'] as int,
        nombreCompleto: json['nombre_completo'] as String,
        zonaId: json['zona_id'] as int,
        capacidadDiaria: json['capacidad_diaria'] as int,
        cargaDelDia: json['carga_del_dia'] as int,
      );

  final int usuarioId;
  final String nombreCompleto;
  final int zonaId;
  final int capacidadDiaria;
  final int cargaDelDia;

  /// Cuántos paquetes más le caben hoy.
  int get libres => capacidadDiaria - cargaDelDia;
}

/// Zona con los paquetes que tiene por asignar (GET /zonas).
class ZonaPorAsignar {
  const ZonaPorAsignar(this.zonaId, this.nombre, this.porAsignar);

  factory ZonaPorAsignar.desdeJson(Map<String, dynamic> json) => ZonaPorAsignar(
    json['zona_id'] as int,
    json['nombre'] as String,
    json['paquetes_por_asignar'] as int,
  );

  final int zonaId;
  final String nombre;
  final int porAsignar;
}
