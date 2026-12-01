import 'package:flutter/foundation.dart';

import '../core/local/almacen_local.dart';

/// Sesión del usuario: token y rol. Todas las pantallas la leen con provider.
/// Con un [AlmacenLocal] (#41) la sesión sobrevive a cerrar y abrir la app.
class Sesion extends ChangeNotifier {
  Sesion([this._almacen]);

  final AlmacenLocal? _almacen;
  String? _token;
  String? _rol;

  String? get token => _token;
  String? get rol => _rol;
  bool get iniciada => _token != null;

  /// Al abrir la app: si había una sesión guardada, la retoma. Si el token ya caducó,
  /// la API responde 401 en la primera petición y el usuario vuelve a entrar.
  Future<void> restaurar() async {
    final guardada = await _almacen?.leerSesion();
    if (guardada == null) return;
    _token = guardada.token;
    _rol = guardada.rol;
    notifyListeners();
  }

  void iniciar(String token, String rol) {
    _token = token;
    _rol = rol;
    _almacen?.guardarSesion(token, rol);
    notifyListeners();
  }

  void cerrar() {
    _token = null;
    _rol = null;
    _almacen?.borrarSesion();
    notifyListeners();
  }
}
