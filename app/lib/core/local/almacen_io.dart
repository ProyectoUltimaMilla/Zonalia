import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'almacen_local.dart';
import 'almacen_sqlite.dart';

/// Android y Windows (y Linux/macOS al desarrollar): sqflite.
/// En escritorio sqflite no trae motor propio; sqflite_common_ffi usa SQLite por FFI.
Future<AlmacenLocal> crearAlmacen() async {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    return AlmacenSqlite.abrir(fabrica: databaseFactoryFfi);
  }
  return AlmacenSqlite.abrir(fabrica: databaseFactory);
}
