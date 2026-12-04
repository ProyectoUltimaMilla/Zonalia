import '../modelos/punto_entrega.dart';
import 'cliente_api.dart';

/// Habla con /mapa/entregas (#54).
class ServicioMapa {
  ServicioMapa(this._api);

  final ClienteApi _api;

  /// Entregas con ubicación de [fecha]. El repartidor recibe solo las suyas (lo decide la API).
  Future<List<PuntoEntrega>> puntos(DateTime fecha, {int? zonaId}) async {
    final dia =
        '${fecha.year.toString().padLeft(4, '0')}-'
        '${fecha.month.toString().padLeft(2, '0')}-'
        '${fecha.day.toString().padLeft(2, '0')}';
    final filtro = zonaId == null ? '' : '&zona_id=$zonaId';
    return (await _api.getLista('/mapa/entregas?fecha=$dia$filtro'))
        .map(PuntoEntrega.desdeJson)
        .toList();
  }
}
