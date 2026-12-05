import 'package:flutter/foundation.dart';

import '../core/api/cliente_api.dart' show mensajeSesionExpirada;
import '../core/local/almacen_local.dart';

/// Sesión del usuario: token y rol. Todas las pantallas la leen con provider.
/// Con un [AlmacenLocal] (#41) la sesión sobrevive a cerrar y abrir la app; el token
/// va cifrado en el almacén seguro del sistema (AlmacenSeguro).
class Sesion extends ChangeNotifier {
  Sesion([this._almacen]);

  final AlmacenLocal? _almacen;
  String? _token;
  String? _rol;
  String? _aviso;

  String? get token => _token;
  String? get rol => _rol;
  bool get iniciada => _token != null;

  /// Por qué se cerró la sesión sin que el usuario lo pidiera (por ejemplo, token
  /// caducado). La app lo muestra una vez y lo borra con [tomarAviso].
  String? get aviso => _aviso;

  /// Al abrir la app: si había una sesión guardada, la retoma. Si el token ya caducó,
  /// la API responde 401 en la primera petición y [expirar] regresa al login.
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
    _aviso = null;
    _almacen?.guardarSesion(token, rol);
    notifyListeners();
  }

  void cerrar() {
    _token = null;
    _rol = null;
    _almacen?.borrarSesion();
    notifyListeners();
  }

  /// La API respondió 401 con la sesión abierta: el token caducó o se revocó.
  void expirar() {
    if (!iniciada) return;
    _aviso = mensajeSesionExpirada;
    cerrar();
  }

  /// Regresa el aviso pendiente (si hay) y lo borra para no mostrarlo dos veces.
  String? tomarAviso() {
    final aviso = _aviso;
    _aviso = null;
    return aviso;
  }
}
