/// Elige el cliente HTTP al compilar: en web no existe dart:io (el navegador ya
/// confía en la CA instalada en el sistema); en Android y Windows, el de dart:io.
library;

export 'cliente_http_web.dart' if (dart.library.io) 'cliente_http_io.dart';
