import 'package:http/http.dart' as http;

/// En web el navegador hace la conexión y valida el certificado con las CA del
/// sistema, así que basta el cliente normal.
http.Client crearClienteHttp() => http.Client();

/// En web el navegador no le dice a la app por qué falló la conexión: un certificado
/// no confiable se ve igual que la falta de red, así que el mensaje lo menciona.
bool esErrorDeCertificado(Object error) => false;
