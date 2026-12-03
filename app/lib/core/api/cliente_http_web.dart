import 'package:http/http.dart' as http;

/// En web el navegador hace la conexión y valida el certificado con las CA del
/// sistema, así que basta el cliente normal.
http.Client crearClienteHttp() => http.Client();
