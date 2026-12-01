import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api/cliente_api.dart';
import '../core/api/servicio_ruta.dart';
import '../core/local/almacen_local.dart';

/// Qué pasó con una confirmación.
enum Envio {
  /// La API la guardó.
  enviada,

  /// La API ya la tenía (misma clave); no se guardó dos veces.
  repetida,

  /// No hubo conexión: quedó guardada en el teléfono y se mandará sola.
  enCola,
}

/// Cola de confirmaciones del repartidor (#41).
///
/// 1. Toda confirmación se guarda PRIMERO en el dispositivo y después se manda. Si la app
///    se cierra o se corta la red a la mitad, la confirmación no se pierde.
/// 2. Si no hay conexión (o el servidor falla), se queda en la cola.
/// 3. Cada [intervalo], al actualizar la ruta o con "Enviar ahora", se reenvía la cola en
///    orden, con la MISMA clave de idempotencia (#27): aunque la API la reciba dos veces,
///    la guarda una sola.
class ColaConfirmaciones extends ChangeNotifier {
  ColaConfirmaciones(
    this._servicio,
    this._almacen, {
    this.intervalo = const Duration(seconds: 30),
  });

  final ServicioRuta _servicio;
  final AlmacenLocal _almacen;
  final Duration intervalo;
  Timer? _reloj;
  bool _enviando = false;
  int _pendientes = 0;
  String? _ultimoRechazo;

  int get pendientes => _pendientes;
  bool get enviando => _enviando;

  /// Mensaje de la API si rechazó una confirmación de la cola (por ejemplo, 409).
  String? get ultimoRechazo => _ultimoRechazo;

  /// Cuenta lo que quedó guardado de antes y empieza a reintentar solo.
  Future<void> iniciar() async {
    _pendientes = (await _almacen.pendientes()).length;
    notifyListeners();
    _reloj ??= Timer.periodic(intervalo, (_) => reintentar());
    await reintentar();
  }

  static bool _esFaltaDeRed(ErrorApi e) => e.codigo == 0 || e.codigo >= 500;

  /// Guarda y manda una confirmación nueva. Si la API la rechaza (4xx), la saca de la
  /// cola y lanza el ErrorApi para que la pantalla lo muestre.
  Future<Envio> confirmar(Confirmacion c) async {
    final pendiente = pendienteDe(c, DateTime.now());
    await _almacen.encolar(pendiente);
    try {
      final r = await _servicio.enviar(pendiente);
      await _almacen.quitar(pendiente.clave);
      return r.repetida ? Envio.repetida : Envio.enviada;
    } on ErrorApi catch (e) {
      if (_esFaltaDeRed(e)) return Envio.enCola;
      await _almacen.quitar(pendiente.clave);
      rethrow;
    } finally {
      await _contar();
    }
  }

  /// Manda la cola en orden. Se detiene en la primera que falla por red y la deja
  /// para la siguiente vuelta. Regresa cuántas llegaron.
  Future<int> reintentar() async {
    if (_enviando) return 0;
    _enviando = true;
    notifyListeners();
    var llegaron = 0;
    try {
      for (final p in await _almacen.pendientes()) {
        try {
          await _servicio.enviar(p);
          await _almacen.quitar(p.clave);
          llegaron++;
        } on ErrorApi catch (e) {
          if (_esFaltaDeRed(e)) break;
          // La API no la aceptará nunca (por ejemplo, el paquete ya no está en ruta):
          // se saca para no trabar la cola y se avisa.
          await _almacen.quitar(p.clave);
          _ultimoRechazo = 'Paquete ${p.paqueteId}: ${e.mensaje}';
        }
      }
    } finally {
      _enviando = false;
      await _contar();
    }
    return llegaron;
  }

  Future<void> _contar() async {
    _pendientes = (await _almacen.pendientes()).length;
    notifyListeners();
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }
}
