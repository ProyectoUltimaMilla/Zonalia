import 'package:flutter/foundation.dart';

import '../core/api/cliente_api.dart';
import '../core/api/servicio_ruta.dart';
import '../core/local/almacen_local.dart';
import '../core/modelos/parada.dart';

/// Ruta del día del repartidor (#35): la comparten la lista, el detalle y la confirmación.
/// Con un [AlmacenLocal] (#41) la ruta se guarda en el teléfono: sin señal, o al volver
/// a abrir la app, se ve la última que llegó.
class RutaDelDia extends ChangeNotifier {
  RutaDelDia(this.servicio, [this._almacen]);

  final ServicioRuta servicio;
  final AlmacenLocal? _almacen;

  List<Parada> _paradas = const [];
  bool _cargando = false;
  bool _sinConexion = false;
  String? _error;

  List<Parada> get paradas => _paradas;
  bool get cargando => _cargando;
  String? get error => _error;

  /// true si lo que se ve es la ruta guardada en el teléfono, no la de la API.
  bool get sinConexion => _sinConexion;

  int get terminadas => _paradas.where((p) => p.terminada).length;
  bool get hayPorSalir => _paradas.any((p) => p.estado == 'asignado');

  Future<void> cargar() async {
    _cargando = true;
    _error = null;
    notifyListeners();
    try {
      _paradas = await _conCola(await servicio.miRuta());
      _sinConexion = false;
      await _guardar();
    } on ErrorApi catch (e) {
      _error = e.mensaje;
      if (e.codigo == 0) await _usarGuardada();
    } finally {
      _cargando = false;
      notifyListeners();
    }
  }

  /// Pasa a "en ruta" los paquetes asignados y vuelve a leer la ruta.
  Future<void> iniciar() async {
    try {
      await servicio.iniciarRuta();
    } on ErrorApi catch (e) {
      _error = e.mensaje;
      notifyListeners();
      return;
    }
    await cargar();
  }

  /// Después de confirmar (o de dejarlo en la cola), cambia el estado en la lista sin
  /// volver a pedirla, y lo guarda para que siga así si se cierra la app.
  void marcar(Parada parada, String estado) {
    _paradas = [
      for (final p in _paradas)
        p.zonaId == parada.zonaId && p.paqueteId == parada.paqueteId
            ? p.conEstado(estado)
            : p,
    ];
    notifyListeners();
    _guardar();
  }

  /// Lo que sigue en la cola todavía no llega a la API, que lo ve "en ruta". Se muestra
  /// ya terminado para que el repartidor no lo confirme dos veces.
  Future<List<Parada>> _conCola(List<Parada> paradas) async {
    final cola = await _almacen?.pendientes() ?? const [];
    if (cola.isEmpty) return paradas;
    return [
      for (final p in paradas)
        switch (cola.where(
          (c) => c.zonaId == p.zonaId && c.paqueteId == p.paqueteId,
        )) {
          final iguales when iguales.isNotEmpty => p.conEstado(
            iguales.first.resultado,
          ),
          _ => p,
        },
    ];
  }

  Future<void> _guardar() async =>
      _almacen?.guardarRuta([for (final p in _paradas) p.aJson()]);

  Future<void> _usarGuardada() async {
    final guardada = await _almacen?.leerRuta() ?? const [];
    if (guardada.isEmpty) return;
    _paradas = guardada.map(Parada.desdeJson).toList();
    _sinConexion = true;
    _error =
        'Sin conexión: ves la ruta guardada en el teléfono. '
        'Lo que confirmes se manda solo cuando vuelva la señal.';
  }
}
