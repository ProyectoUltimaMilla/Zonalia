import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'cliente_http.dart';

/// Dirección de la API (Nginx con HTTPS, #26). Se cambia al compilar, por ejemplo
/// en el teléfono: flutter run --dart-define=API_URL=https://100.64.0.1
const String urlApi = String.fromEnvironment(
  'API_URL',
  defaultValue: 'https://localhost',
);

/// Mensajes de los 3 errores que más ve el usuario. Dicen qué pasó y qué hacer.
const String mensajeSinRed =
    'No hay conexión con Zonalia. Revisa tus datos móviles o el wifi y vuelve a '
    'intentar. Lo que confirmes se guarda y se envía solo al volver la señal.';
const String mensajeCertificado =
    'No se pudo comprobar la identidad del servidor (certificado no confiable). '
    'Por seguridad no se envió nada. Avisa al administrador.';
const String mensajeSesionExpirada =
    'Tu sesión expiró por seguridad. Vuelve a iniciar sesión.';

/// Error que la app le muestra al usuario con un mensaje claro.
/// codigo es el estado HTTP; 0 significa que no hubo conexión.
class ErrorApi implements Exception {
  const ErrorApi(this.codigo, this.mensaje, {this.detalle});

  final int codigo;
  final String mensaje;

  /// El "detail" completo cuando la API manda un objeto en vez de un texto,
  /// por ejemplo la lista de rechazados de un manifiesto (#42).
  final Object? detalle;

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
  ClienteApi({
    http.Client? cliente,
    this.base = urlApi,
    this.obtenerToken,
    this.alExpirar,
  }) : _http = cliente ?? crearClienteHttp();

  final http.Client _http;
  final String base;
  final String? Function()? obtenerToken;

  /// Se llama cuando la API responde 401 a una petición que llevaba token: el token
  /// caducó o se revocó (la app cierra la sesión y avisa en el login).
  final void Function()? alExpirar;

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

  /// GET de un archivo (por ejemplo la imagen PNG de un reporte, #42).
  Future<Uint8List> getBytes(String ruta) async {
    final respuesta = await _respuesta(
      () => _http.get(Uri.parse('$base$ruta'), headers: _encabezados),
    );
    return respuesta.bodyBytes;
  }

  /// Hace la petición y regresa la respuesta si fue 2xx; si no, lanza ErrorApi.
  Future<http.Response> _respuesta(
    Future<http.Response> Function() peticion,
  ) async {
    final http.Response respuesta;
    final llevabaToken = _token != null;
    try {
      respuesta = await peticion();
    } on Exception catch (error) {
      // Código 0 en los dos casos: la cola y la ruta lo tratan como "sin señal" y
      // reintentan después; solo cambia lo que se le dice al usuario.
      throw ErrorApi(
        0,
        esErrorDeCertificado(error) ? mensajeCertificado : mensajeSinRed,
      );
    }
    final codigo = respuesta.statusCode;
    if (codigo >= 200 && codigo < 300) {
      return respuesta;
    }
    if (codigo == 401 && llevabaToken) {
      alExpirar?.call();
      throw const ErrorApi(401, mensajeSesionExpirada);
    }
    throw ErrorApi(
      codigo,
      _mensajePara(respuesta),
      detalle: _detalleDe(respuesta),
    );
  }

  Future<Object?> _enviar(Future<http.Response> Function() peticion) async {
    final respuesta = await _respuesta(peticion);
    try {
      return jsonDecode(utf8.decode(respuesta.bodyBytes));
    } on FormatException {
      throw ErrorApi(
        respuesta.statusCode,
        'El servidor mandó una respuesta que no se entiende.',
      );
    }
  }

  Object? _detalleDe(http.Response respuesta) {
    try {
      final datos = jsonDecode(utf8.decode(respuesta.bodyBytes));
      return datos is Map<String, dynamic> ? datos['detail'] : null;
    } on FormatException {
      return null;
    }
  }

  String _mensajePara(http.Response respuesta) {
    final codigo = respuesta.statusCode;
    if (codigo == 401) {
      return 'Usuario o contraseña incorrectos.';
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
    final detalle = _detalleDe(respuesta);
    return switch (detalle) {
      String texto => texto,
      {'mensaje': final Object mensaje} => mensaje.toString(),
      _ => 'La petición no se pudo completar.',
    };
  }
}
