import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'almacen_local.dart';

/// Dónde se guarda el token y el rol. En la app es el almacén seguro del sistema
/// ([BovedaSistema]); en las pruebas, un mapa en memoria.
abstract class Boveda {
  Future<String?> leer(String llave);
  Future<void> escribir(String llave, String valor);
  Future<void> borrar(String llave);
}

/// flutter_secure_storage: Keystore en Android, DPAPI en Windows y WebCrypto en la
/// web (solo funciona por HTTPS, que es como se sirve la web de Zonalia).
class BovedaSistema implements Boveda {
  const BovedaSistema([this._almacen = const FlutterSecureStorage()]);

  final FlutterSecureStorage _almacen;

  @override
  Future<String?> leer(String llave) => _almacen.read(key: llave);

  @override
  Future<void> escribir(String llave, String valor) =>
      _almacen.write(key: llave, value: valor);

  @override
  Future<void> borrar(String llave) => _almacen.delete(key: llave);
}

/// El almacén local (#41) con la sesión cifrada (riesgo R02 de robo de tokens):
/// el token y el rol van a la [Boveda]; la ruta y la cola siguen en sqflite o
/// shared_preferences, sin cambios.
class AlmacenSeguro implements AlmacenLocal {
  AlmacenSeguro(this._resto, [this._boveda = const BovedaSistema()]);

  final AlmacenLocal _resto;
  final Boveda _boveda;

  static const _token = 'zonalia.token';
  static const _rol = 'zonalia.rol';

  @override
  Future<void> guardarSesion(String token, String rol) async {
    await _boveda.escribir(_token, token);
    await _boveda.escribir(_rol, rol);
  }

  /// Si hay una sesión de la versión 1.0.0 guardada sin cifrar, se borra y se pide
  /// entrar una vez: así ningún token se queda en texto plano en el dispositivo.
  @override
  Future<SesionGuardada?> leerSesion() async {
    final token = await _boveda.leer(_token);
    final rol = await _boveda.leer(_rol);
    if (token != null && rol != null) return SesionGuardada(token, rol);
    if (await _resto.leerSesion() != null) await _resto.borrarSesion();
    return null;
  }

  @override
  Future<void> borrarSesion() async {
    await _boveda.borrar(_token);
    await _boveda.borrar(_rol);
    await _resto.borrarSesion(); // también borra la ruta guardada
  }

  @override
  Future<void> guardarRuta(List<Map<String, dynamic>> paradas) =>
      _resto.guardarRuta(paradas);

  @override
  Future<List<Map<String, dynamic>>> leerRuta() => _resto.leerRuta();

  @override
  Future<void> encolar(Pendiente pendiente) => _resto.encolar(pendiente);

  @override
  Future<List<Pendiente>> pendientes() => _resto.pendientes();

  @override
  Future<void> quitar(String clave) => _resto.quitar(clave);
}
