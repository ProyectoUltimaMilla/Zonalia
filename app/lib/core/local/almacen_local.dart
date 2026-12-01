import 'dart:convert';
import 'dart:typed_data';

/// Una confirmación de entrega que todavía no llega a la API (#41).
/// Guarda todo lo que necesita POST /entregas, incluida la foto y la clave de
/// idempotencia: al reenviarla, la API reconoce la clave y la guarda una sola vez.
class Pendiente {
  const Pendiente({
    required this.clave,
    required this.zonaId,
    required this.paqueteId,
    required this.resultado,
    required this.creadaEn,
    this.motivo,
    this.latitud,
    this.longitud,
    this.foto,
    this.nombreFoto = 'evidencia.jpg',
  });

  factory Pendiente.desdeMapa(Map<String, dynamic> datos, Uint8List? foto) =>
      Pendiente(
        clave: datos['clave'] as String,
        zonaId: datos['zona_id'] as int,
        paqueteId: datos['paquete_id'] as int,
        resultado: datos['resultado'] as String,
        creadaEn: DateTime.parse(datos['creada_en'] as String),
        motivo: datos['motivo'] as String?,
        latitud: (datos['latitud'] as num?)?.toDouble(),
        longitud: (datos['longitud'] as num?)?.toDouble(),
        nombreFoto: datos['nombre_foto'] as String? ?? 'evidencia.jpg',
        foto: foto,
      );

  final String clave;
  final int zonaId;
  final int paqueteId;

  /// 'entregado' o 'fallido'.
  final String resultado;
  final DateTime creadaEn;
  final String? motivo;
  final double? latitud;
  final double? longitud;
  final Uint8List? foto;
  final String nombreFoto;

  /// Todo menos la foto, que se guarda aparte (en sqflite, como BLOB).
  Map<String, dynamic> aMapa() => {
    'clave': clave,
    'zona_id': zonaId,
    'paquete_id': paqueteId,
    'resultado': resultado,
    'creada_en': creadaEn.toIso8601String(),
    'motivo': motivo,
    'latitud': latitud,
    'longitud': longitud,
    'nombre_foto': nombreFoto,
  };

  String aJson() => jsonEncode(aMapa());
}

/// Sesión guardada en el dispositivo.
class SesionGuardada {
  const SesionGuardada(this.token, this.rol);

  final String token;
  final String rol;
}

/// Lo que la app guarda en el dispositivo (#41, ADR-006). Hay una versión con sqflite
/// (Android y Windows), otra con shared_preferences (web) y otra en memoria (pruebas).
/// Las pantallas solo conocen esta interfaz.
abstract class AlmacenLocal {
  Future<void> guardarSesion(String token, String rol);
  Future<SesionGuardada?> leerSesion();

  /// Al cerrar sesión se borran la sesión y la ruta (traen datos del destinatario).
  /// La cola NO se borra: son entregas ya hechas que todavía deben llegar a la API.
  Future<void> borrarSesion();

  /// La ruta del día, tal como la manda GET /mi-ruta, para verla sin conexión.
  Future<void> guardarRuta(List<Map<String, dynamic>> paradas);
  Future<List<Map<String, dynamic>>> leerRuta();

  Future<void> encolar(Pendiente pendiente);

  /// Las confirmaciones pendientes, de la más vieja a la más nueva.
  Future<List<Pendiente>> pendientes();
  Future<void> quitar(String clave);
}
