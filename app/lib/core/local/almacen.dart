/// Elige el almacén de la plataforma al compilar: en web no existe dart:io, así que
/// se importa la versión con shared_preferences; en lo demás, la de sqflite.
library;

export 'almacen_local.dart';
export 'almacen_web.dart' if (dart.library.io) 'almacen_io.dart';
