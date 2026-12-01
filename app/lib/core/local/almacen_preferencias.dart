import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'almacen_local.dart';

/// Almacén con shared_preferences (#41): la versión web, donde sqflite no funciona.
/// En web entran el supervisor y el administrador, que solo necesitan la sesión; la ruta
/// y la cola también se guardan (como texto JSON) para que la app funcione igual si un
/// repartidor abre la web.
class AlmacenPreferencias implements AlmacenLocal {
  AlmacenPreferencias(this._prefs);

  final SharedPreferences _prefs;

  static Future<AlmacenPreferencias> abrir() async =>
      AlmacenPreferencias(await SharedPreferences.getInstance());

  static const _token = 'zonalia.token';
  static const _rol = 'zonalia.rol';
  static const _ruta = 'zonalia.ruta';
  static const _cola = 'zonalia.cola';

  @override
  Future<void> guardarSesion(String token, String rol) async {
    await _prefs.setString(_token, token);
    await _prefs.setString(_rol, rol);
  }

  @override
  Future<SesionGuardada?> leerSesion() async {
    final token = _prefs.getString(_token);
    final rol = _prefs.getString(_rol);
    return token == null || rol == null ? null : SesionGuardada(token, rol);
  }

  @override
  Future<void> borrarSesion() async {
    await _prefs.remove(_token);
    await _prefs.remove(_rol);
    await _prefs.remove(_ruta);
  }

  @override
  Future<void> guardarRuta(List<Map<String, dynamic>> paradas) =>
      _prefs.setString(_ruta, jsonEncode(paradas));

  @override
  Future<List<Map<String, dynamic>>> leerRuta() async {
    final texto = _prefs.getString(_ruta);
    if (texto == null) return const [];
    return (jsonDecode(texto) as List).cast<Map<String, dynamic>>();
  }

  List<Map<String, dynamic>> _leerCola() {
    final texto = _prefs.getString(_cola);
    if (texto == null) return [];
    return (jsonDecode(texto) as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<void> encolar(Pendiente pendiente) async {
    final cola = _leerCola();
    if (cola.any((x) => x['clave'] == pendiente.clave)) return;
    final foto = pendiente.foto;
    cola.add({
      ...pendiente.aMapa(),
      'foto': foto == null ? null : base64Encode(foto),
    });
    await _prefs.setString(_cola, jsonEncode(cola));
  }

  @override
  Future<List<Pendiente>> pendientes() async => [
    for (final x in _leerCola())
      Pendiente.desdeMapa(
        x,
        x['foto'] == null ? null : base64Decode(x['foto'] as String),
      ),
  ]..sort((a, b) => a.creadaEn.compareTo(b.creadaEn));

  @override
  Future<void> quitar(String clave) async {
    final cola = _leerCola()..removeWhere((x) => x['clave'] == clave);
    await _prefs.setString(_cola, jsonEncode(cola));
  }
}
