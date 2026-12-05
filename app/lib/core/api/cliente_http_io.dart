import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// Certificado de la CA interna del equipo (infra/tls/certs/ca.crt), en base64.
/// Se pasa al compilar: `flutter build apk --dart-define=ZONALIA_CA=BASE64_DEL_CA`
///
/// Hace falta porque en Android dart:io solo confía en las CA del sistema: ignora
/// las que el usuario instala en Ajustes y también network_security_config.xml
/// (eso aplica a Chrome y a las apps nativas, no a Flutter). Es un certificado
/// público; la llave de la CA nunca sale de infra/tls/ y nunca se sube.
const String caZonalia = String.fromEnvironment('ZONALIA_CA');

/// Cliente que confía en las CA del sistema y, si se compiló con ZONALIA_CA, también
/// en la CA de Zonalia. La validación del certificado sigue completa: no se acepta
/// ningún certificado que no firme una de esas CA ni uno con otro nombre.
http.Client crearClienteHttp() {
  if (caZonalia.isEmpty) return http.Client();
  final contexto = SecurityContext(withTrustedRoots: true)
    ..setTrustedCertificatesBytes(base64Decode(caZonalia));
  return IOClient(HttpClient(context: contexto));
}

/// true si la conexión falló porque el certificado del servidor no es de confianza
/// (por ejemplo, la app no se compiló con ZONALIA_CA o el certificado es de otro nombre).
bool esErrorDeCertificado(Object error) =>
    error is HandshakeException ||
    error.toString().contains('CERTIFICATE_VERIFY_FAILED');
