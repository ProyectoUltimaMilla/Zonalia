import '../modelos/panel.dart';
import 'cliente_api.dart';

/// Habla con /resumen-del-dia (#43) y /monitoreo (#32).
class ServicioPanel {
  ServicioPanel(this._api);

  final ClienteApi _api;

  Future<List<ResumenZona>> resumen() async =>
      (await _api.getLista('/resumen-del-dia'))
          .map(ResumenZona.desdeJson)
          .toList();

  /// Solo el administrador; al supervisor la API le responde 403.
  Future<List<EstadoNodo>> nodos() async =>
      (await _api.getLista('/monitoreo')).map(EstadoNodo.desdeJson).toList();
}
