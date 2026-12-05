import 'cliente_api.dart';

/// Un escenario de la demostración de fallas (#140), como lo manda GET /demo/nodos.
class EscenarioDemo {
  const EscenarioDemo({
    required this.nodo,
    required this.titulo,
    required this.acciones,
    required this.efecto,
    required this.estado,
  });

  factory EscenarioDemo.desdeJson(Map<String, dynamic> json) => EscenarioDemo(
    nodo: json['nodo'] as String,
    titulo: json['titulo'] as String,
    acciones: (json['acciones'] as List).cast<String>(),
    efecto: json['efecto'] as String,
    estado: json['estado'] as String,
  );

  final String nodo;
  final String titulo;
  final List<String> acciones;
  final String efecto;

  /// running, paused, exited o sin_respuesta.
  final String estado;
}

/// Habla con /demo/nodos. Si la API tiene la demo apagada, responde 404.
class ServicioDemo {
  ServicioDemo(this._api);

  final ClienteApi _api;

  Future<List<EscenarioDemo>> escenarios() async =>
      (await _api.getLista('/demo/nodos'))
          .map(EscenarioDemo.desdeJson)
          .toList();

  /// Regresa el estado nuevo del contenedor.
  Future<String> ejecutar(String nodo, String accion) async =>
      (await _api.post('/demo/nodos/$nodo/$accion', {}))['estado'] as String;
}
