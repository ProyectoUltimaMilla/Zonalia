import '../modelos/manifiesto.dart';
import 'cliente_api.dart';

/// Habla con POST /manifiestos (#30).
class ServicioManifiestos {
  ServicioManifiestos(this._api);

  final ClienteApi _api;

  /// Sube el archivo. Si la API no guarda nada pero manda los rechazados (422
  /// "Ninguna fila se pudo importar" o 409 "ya estaban registradas"), regresa
  /// el resultado con [ResultadoManifiesto.error]; cualquier otro error se lanza.
  Future<ResultadoManifiesto> importar(List<int> bytes, String nombre) async {
    try {
      final json = await _api.postFormulario(
        '/manifiestos',
        const {},
        archivo: ArchivoSubida('archivo', bytes, nombre),
      );
      return ResultadoManifiesto.desdeJson(json);
    } on ErrorApi catch (e) {
      final detalle = e.detalle;
      if (detalle is Map<String, dynamic> && detalle['rechazados'] != null) {
        return ResultadoManifiesto(
          guardados: 0,
          rechazados: ResultadoManifiesto.rechazadosDe(detalle['rechazados']),
          error: e.mensaje,
        );
      }
      rethrow;
    }
  }
}
