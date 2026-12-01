import 'dart:typed_data';

import '../local/almacen_local.dart';
import '../modelos/parada.dart';
import 'cliente_api.dart';

/// Lo que el repartidor manda al confirmar (POST /entregas, #27).
class Confirmacion {
  const Confirmacion({
    required this.parada,
    required this.resultado,
    required this.clave,
    this.foto,
    this.nombreFoto = 'evidencia.jpg',
    this.motivo,
    this.latitud,
    this.longitud,
  });

  final Parada parada;

  /// 'entregado' o 'fallido'.
  final String resultado;
  final String clave;
  final List<int>? foto;
  final String nombreFoto;
  final String? motivo;
  final double? latitud;
  final double? longitud;
}

/// Respuesta de la API a una confirmación.
class ResultadoEntrega {
  const ResultadoEntrega(this.entregaId, this.repetida);

  final int entregaId;

  /// true si la API ya tenía esta confirmación (misma clave) y no la guardó otra vez.
  final bool repetida;
}

/// Habla con /mi-ruta y /entregas de la API (#27).
class ServicioRuta {
  ServicioRuta(this._api);

  final ClienteApi _api;

  Future<List<Parada>> miRuta() async {
    final datos = await _api.getLista('/mi-ruta');
    return datos.map(Parada.desdeJson).toList();
  }

  /// Pasa los paquetes asignados a "en ruta". Regresa cuántos cambiaron.
  Future<int> iniciarRuta() async {
    final datos = await _api.post('/mi-ruta/iniciar', {});
    return datos['paquetes_en_ruta'] as int;
  }

  Future<ResultadoEntrega> confirmar(Confirmacion c) =>
      enviar(pendienteDe(c, DateTime.now()));

  /// Manda una confirmación (nueva o de la cola del #41). La clave de idempotencia
  /// viaja siempre: si la API ya la tenía, responde "repetida" y no la guarda otra vez.
  Future<ResultadoEntrega> enviar(Pendiente c) async {
    final campos = <String, String>{
      'zona_id': '${c.zonaId}',
      'paquete_id': '${c.paqueteId}',
      'resultado': c.resultado,
      'clave_idempotencia': c.clave,
      if (c.motivo != null && c.motivo!.trim().isNotEmpty)
        'motivo_fallo': c.motivo!.trim(),
      if (c.latitud != null) 'latitud': c.latitud!.toStringAsFixed(6),
      if (c.longitud != null) 'longitud': c.longitud!.toStringAsFixed(6),
    };
    final foto = c.foto;
    final datos = await _api.postFormulario(
      '/entregas',
      campos,
      archivo: foto == null ? null : ArchivoSubida('foto', foto, c.nombreFoto),
    );
    return ResultadoEntrega(
      datos['entrega_id'] as int,
      datos['repetida'] as bool,
    );
  }
}

/// Convierte lo que capturó la pantalla en lo que se guarda en la cola (#41).
Pendiente pendienteDe(Confirmacion c, DateTime ahora) => Pendiente(
  clave: c.clave,
  zonaId: c.parada.zonaId,
  paqueteId: c.parada.paqueteId,
  resultado: c.resultado,
  creadaEn: ahora,
  motivo: c.motivo,
  latitud: c.latitud,
  longitud: c.longitud,
  foto: c.foto == null ? null : Uint8List.fromList(c.foto!),
  nombreFoto: c.nombreFoto,
);
