import 'almacen_local.dart';

/// Almacén en memoria: lo usan las pruebas. Se pierde al cerrar la app.
class AlmacenMemoria implements AlmacenLocal {
  SesionGuardada? _sesion;
  List<Map<String, dynamic>> _ruta = const [];
  final Map<String, Pendiente> _cola = {};

  @override
  Future<void> guardarSesion(String token, String rol) async =>
      _sesion = SesionGuardada(token, rol);

  @override
  Future<SesionGuardada?> leerSesion() async => _sesion;

  @override
  Future<void> borrarSesion() async {
    _sesion = null;
    _ruta = const [];
  }

  @override
  Future<void> guardarRuta(List<Map<String, dynamic>> paradas) async =>
      _ruta = List.of(paradas);

  @override
  Future<List<Map<String, dynamic>>> leerRuta() async => List.of(_ruta);

  @override
  Future<void> encolar(Pendiente pendiente) async =>
      _cola.putIfAbsent(pendiente.clave, () => pendiente);

  @override
  Future<List<Pendiente>> pendientes() async =>
      _cola.values.toList()..sort((a, b) => a.creadaEn.compareTo(b.creadaEn));

  @override
  Future<void> quitar(String clave) async => _cola.remove(clave);
}
