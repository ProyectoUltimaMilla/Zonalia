/// Una parada de la ruta del día del repartidor (GET /mi-ruta, #27).
class Parada {
  const Parada({
    required this.orden,
    required this.zonaId,
    required this.paqueteId,
    required this.guia,
    required this.estado,
    required this.colonia,
    required this.codigoPostal,
    required this.destinatario,
    required this.direccion,
    this.telefono,
    this.referencias,
  });

  factory Parada.desdeJson(Map<String, dynamic> json) => Parada(
    orden: json['orden'] as int,
    zonaId: json['zona_id'] as int,
    paqueteId: json['paquete_id'] as int,
    guia: json['guia'] as String,
    estado: json['estado'] as String,
    colonia: json['colonia'] as String,
    codigoPostal: json['codigo_postal'] as String,
    destinatario: json['destinatario'] as String,
    direccion: json['direccion'] as String,
    telefono: json['telefono'] as String?,
    referencias: json['referencias'] as String?,
  );

  final int orden;
  final int zonaId;
  final int paqueteId;
  final String guia;
  final String estado;
  final String colonia;
  final String codigoPostal;
  final String destinatario;
  final String direccion;
  final String? telefono;
  final String? referencias;

  /// Lo contrario de desdeJson: así se guarda la ruta en el dispositivo (#41).
  Map<String, dynamic> aJson() => {
    'orden': orden,
    'zona_id': zonaId,
    'paquete_id': paqueteId,
    'guia': guia,
    'estado': estado,
    'colonia': colonia,
    'codigo_postal': codigoPostal,
    'destinatario': destinatario,
    'direccion': direccion,
    'telefono': telefono,
    'referencias': referencias,
  };

  /// Solo un paquete en ruta se puede confirmar (trigger del #11).
  bool get sePuedeConfirmar => estado == 'en_ruta';

  bool get terminada => estado == 'entregado' || estado == 'fallido';

  Parada conEstado(String nuevo) => Parada(
    orden: orden,
    zonaId: zonaId,
    paqueteId: paqueteId,
    guia: guia,
    estado: nuevo,
    colonia: colonia,
    codigoPostal: codigoPostal,
    destinatario: destinatario,
    direccion: direccion,
    telefono: telefono,
    referencias: referencias,
  );
}

/// Texto que ve el repartidor para cada estado del paquete.
String textoEstado(String estado) => switch (estado) {
  'por_asignar' || 'pendiente' => 'Por asignar',
  'asignado' => 'Por salir',
  'en_ruta' => 'En ruta',
  'entregado' => 'Entregado',
  'fallido' => 'No entregado',
  _ => estado,
};
