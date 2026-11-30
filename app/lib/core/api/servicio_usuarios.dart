import '../modelos/usuario.dart';
import 'cliente_api.dart';

/// Habla con /usuarios y /zonas de la API (#28). Solo el administrador.
class ServicioUsuarios {
  ServicioUsuarios(this._api);

  final ClienteApi _api;

  Future<List<Usuario>> listar() async =>
      (await _api.getLista('/usuarios')).map(Usuario.desdeJson).toList();

  Future<List<Zona>> zonas() async =>
      (await _api.getLista('/zonas')).map(Zona.desdeJson).toList();

  /// Alta. [datos] lleva los campos de NuevoUsuario de la API.
  Future<Usuario> crear(Map<String, dynamic> datos) async =>
      Usuario.desdeJson(await _api.post('/usuarios', datos));

  /// Cambios parciales. {'activo': false} es la baja: nunca se borra a nadie.
  Future<Usuario> actualizar(
    int usuarioId,
    Map<String, dynamic> cambios,
  ) async =>
      Usuario.desdeJson(await _api.patch('/usuarios/$usuarioId', cambios));
}
