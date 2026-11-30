/// Un usuario del sistema (GET /usuarios, #28).
class Usuario {
  const Usuario({
    required this.usuarioId,
    required this.nombreUsuario,
    required this.nombreCompleto,
    required this.rol,
    required this.activo,
    this.zonaId,
    this.capacidadDiaria,
  });

  factory Usuario.desdeJson(Map<String, dynamic> json) => Usuario(
    usuarioId: json['usuario_id'] as int,
    nombreUsuario: json['nombre_usuario'] as String,
    nombreCompleto: json['nombre_completo'] as String,
    rol: json['rol'] as String,
    activo: json['activo'] as bool,
    zonaId: json['zona_id'] as int?,
    capacidadDiaria: json['capacidad_diaria'] as int?,
  );

  final int usuarioId;
  final String nombreUsuario;
  final String nombreCompleto;
  final String rol;
  final bool activo;
  final int? zonaId;
  final int? capacidadDiaria;

  bool get esRepartidor => rol == 'repartidor';
}

/// Una zona con su nombre (GET /zonas).
class Zona {
  const Zona(this.zonaId, this.nombre);

  factory Zona.desdeJson(Map<String, dynamic> json) =>
      Zona(json['zona_id'] as int, json['nombre'] as String);

  final int zonaId;
  final String nombre;
}

const roles = {
  'admin': 'Administrador',
  'supervisor': 'Supervisor',
  'repartidor': 'Repartidor',
};
