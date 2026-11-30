import 'dart:convert';

import 'package:http/http.dart' as http;

/// Dirección de la API (Nginx con HTTPS, #26). Se cambia al compilar, por ejemplo
/// en el teléfono: flutter run --dart-define=API_URL=https://10.10.0.1
const String urlApi = String.fromEnvironment(
  'API_URL',
  defaultValue: 'https://localhost',
);

/// Error que la app le muestra al usuario con un mensaje claro.
/// codigo es el estado HTTP; 0 significa que no hubo conexión.
class ErrorApi implements Exception {
  const ErrorApi(this.codigo, this.mensaje);

  final int codigo;
  final String mensaje;

  @override
  String toString() => 'ErrorApi($codigo): $mensaje';
}

/// Archivo que se sube en un formulario (la foto de una entrega, #35).
class ArchivoSubida {
  const ArchivoSubida(this.campo, this.bytes, this.nombre);

  final String campo;
  final List<int> bytes;
  final String nombre;
}

/// Cliente HTTP de la app: agrega el token y convierte los errores en ErrorApi.
/// Hay uno solo para toda la app (main.dart lo comparte con provider) y toma el
/// token de la Sesion con [obtenerToken], así todas las pantallas lo usan.
class ClienteApi {
  ClienteApi({http.Client? cliente, this.base = urlApi, this.obtenerToken})
    : _http = cliente ?? http.Client();

  final http.Client _http;
  final String base;
  final String? Function()? obtenerToken;

  /// Token fijo; solo se usa si no hay [obtenerToken] (pruebas).
  String? token;

  String? get _token => obtenerToken?.call() ?? token;

  Map<String, String> get _encabezados => {
    'Content-Type': 'application/json',
    if (_token != null) 'Authorization': 'Bearer $_token',
  };

  /// GET de un recurso que regresa un objeto JSON.
  Future<Map<String, dynamic>> get(String ruta) async {
    return await _enviar(
      () => _http.get(Uri.parse('$base$ruta'), headers: _encabezados),
    ) as Map<String, dynamic>;
  }

  /// GET de un recurso que regresa una lista JSON (por ejemplo /mi-ruta).
  Future<List<Map<String, dynamic>>> getLista(String ruta) async {
    final datos = await _enviar(
      () => _http.get(Uri.parse('$base$ruta'), headers: _encabezados),
    );
    return (datos as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> post(
    String ruta,
    Map<String, dynamic> cuerpo,
  ) async {
    return await _enviar(
      () => _http.post(
        Uri.parse('$base$ruta'),
        headers: _encabezados,
        body: jsonEncode(cuerpo),
      ),
    ) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> patch(
    String ruta,
    Map<String, dynamic> cuerpo,
  ) async {
    return await _enviar(
      () => _http.patch(
        Uri.parse('$base$ruta'),
        headers: _encabezados,
        body: jsonEncode(cuerpo),
      ),
    ) as Map<String, dynamic>;
  }

  /// POST multipart/form-data: campos de texto y, si hay, un archivo.
  Future<Map<String, dynamic>> postFormulario(
    String ruta,
    Map<String, String> campos, {
    ArchivoSubida? archivo,
  }) async {
    return await _enviar(() async {
      final peticion = http.MultipartRequest('POST', Uri.parse('$base$ruta'))
        ..fields.addAll(campos);
      final token = _token;
      if (token != null) {
        peticion.headers['Authorization'] = 'Bearer $token';
      }
      if (archivo != null) {
        peticion.files.add(
          http.MultipartFile.fromBytes(
            archivo.campo,
            archivo.bytes,
            filename: archivo.nombre,
          ),
        );
      }
      return http.Response.fromStream(await _http.send(peticion));
    }) as Map<String, dynamic>;
  }

  Future<Object?> _enviar(Future<http.Response> Function() peticion) async {
    final http.Response respuesta;
    try {
      respuesta = await peticion();
    } on Exception {
      throw const ErrorApi(
        0,
        'No hay conexión con el servidor. Revisa tus datos móviles.',
      );
    }
    final codigo = respuesta.statusCode;
    if (codigo >= 200 && codigo < 300) {
      try {
        return jsonDecode(utf8.decode(respuesta.bodyBytes));
      } on FormatException {
        throw ErrorApi(
          codigo,
          'El servidor mandó una respuesta que no se entiende.',
        );
      }
    }
    throw ErrorApi(codigo, _mensajePara(respuesta));
  }

  String _mensajePara(http.Response respuesta) {
    final codigo = respuesta.statusCode;
    if (codigo == 401) {
      return 'Tu sesión expiró o los datos no son correctos. '
          'Inicia sesión otra vez.';
    }
    if (codigo == 403) {
      return 'Tu rol no tiene permiso para esta acción.';
    }
    if (codigo == 413) {
      return 'La foto pesa más de 5 MB. Toma otra con menos resolución.';
    }
    if (codigo >= 500) {
      return 'El servidor tuvo un problema. Intenta en un momento.';
    }
    try {
      final datos =
          jsonDecode(utf8.decode(respuesta.bodyBytes)) as Map<String, dynamic>;
      return datos['detail']?.toString() ?? 'La petición no se pudo completar.';
    } on FormatException {
      return 'La petición no se pudo completar.';
    }
  }
}
