import '../modelos/asignacion.dart';
import 'cliente_api.dart';

/// Habla con /zonas, /paquetes, /repartidores y /asignaciones (#21, #28).
/// Lo usan el supervisor y el administrador.
class ServicioAsignacion {
  ServicioAsignacion(this._api);

  final ClienteApi _api;

  Future<List<ZonaPorAsignar>> zonas() async =>
      (await _api.getLista('/zonas')).map(ZonaPorAsignar.desdeJson).toList();

  /// Paquetes recibidos de una zona. La API solo lee el fragmento de esa zona (#12).
  Future<List<PaquetePorAsignar>> paquetes(int zonaId) async =>
      (await _api.getLista(
        '/paquetes?zona_id=$zonaId&estado=recibido&limite=200',
      )).map(PaquetePorAsignar.desdeJson).toList();

  Future<List<RepartidorConCarga>> repartidores(int zonaId) async =>
      (await _api.getLista('/repartidores?zona_id=$zonaId'))
          .map(RepartidorConCarga.desdeJson)
          .toList();

  /// Asigna un paquete (POST /asignaciones). Regresa la carga del repartidor después.
  /// Si el repartidor ya está lleno, la API responde 409 y llega como ErrorApi.
  Future<int> asignar(int zonaId, int paqueteId, int repartidorId) async {
    final datos = await _api.post('/asignaciones', {
      'zona_id': zonaId,
      'paquete_id': paqueteId,
      'repartidor_id': repartidorId,
    });
    return datos['carga_del_dia'] as int;
  }
}
