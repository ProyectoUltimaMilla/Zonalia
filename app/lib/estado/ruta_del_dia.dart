import 'package:flutter/foundation.dart';

import '../core/api/cliente_api.dart';
import '../core/api/servicio_ruta.dart';
import '../core/modelos/parada.dart';

/// Ruta del día del repartidor (#35): la comparten la lista, el detalle y la confirmación.
class RutaDelDia extends ChangeNotifier {
  RutaDelDia(this.servicio);

  final ServicioRuta servicio;

  List<Parada> _paradas = const [];
  bool _cargando = false;
  String? _error;

  List<Parada> get paradas => _paradas;
  bool get cargando => _cargando;
  String? get error => _error;

  int get terminadas => _paradas.where((p) => p.terminada).length;
  bool get hayPorSalir => _paradas.any((p) => p.estado == 'asignado');

  Future<void> cargar() async {
    _cargando = true;
    _error = null;
    notifyListeners();
    try {
      _paradas = await servicio.miRuta();
    } on ErrorApi catch (e) {
      _error = e.mensaje;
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

  /// Después de confirmar, cambia el estado en la lista sin volver a pedirla.
  void marcar(Parada parada, String estado) {
    _paradas = [
      for (final p in _paradas)
        p.zonaId == parada.zonaId && p.paqueteId == parada.paqueteId
            ? p.conEstado(estado)
            : p,
    ];
    notifyListeners();
  }
}
