import 'dart:convert';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'almacen_local.dart';

/// Almacén con sqflite (#41): Android y Windows (en Windows con sqflite_common_ffi,
/// ver almacen_io.dart). Tres tablas pequeñas en el archivo zonalia.db de la app.
class AlmacenSqlite implements AlmacenLocal {
  AlmacenSqlite(this._db);

  final Database _db;

  /// Abre (o crea) la base del dispositivo. [ruta] sirve para las pruebas
  /// (inMemoryDatabasePath).
  static Future<AlmacenSqlite> abrir({
    DatabaseFactory? fabrica,
    String? ruta,
  }) async {
    final f = fabrica ?? databaseFactory;
    final archivo = ruta ?? p.join(await f.getDatabasesPath(), 'zonalia.db');
    final db = await f.openDatabase(
      archivo,
      options: OpenDatabaseOptions(version: 1, onCreate: _crearTablas),
    );
    return AlmacenSqlite(db);
  }

  static Future<void> _crearTablas(Database db, int version) async {
    await db.execute(
      'CREATE TABLE sesion (id INTEGER PRIMARY KEY CHECK (id = 1), '
      'token TEXT NOT NULL, rol TEXT NOT NULL)',
    );
    await db.execute(
      'CREATE TABLE ruta (orden INTEGER PRIMARY KEY, datos TEXT NOT NULL)',
    );
    // La clave de idempotencia es la llave: encolar dos veces lo mismo no lo duplica.
    await db.execute(
      'CREATE TABLE pendiente (clave TEXT PRIMARY KEY, datos TEXT NOT NULL, '
      'foto BLOB, creada_en TEXT NOT NULL)',
    );
  }

  @override
  Future<void> guardarSesion(String token, String rol) async {
    await _db.insert('sesion', {
      'id': 1,
      'token': token,
      'rol': rol,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<SesionGuardada?> leerSesion() async {
    final filas = await _db.query('sesion', where: 'id = 1');
    if (filas.isEmpty) return null;
    return SesionGuardada(
      filas.first['token'] as String,
      filas.first['rol'] as String,
    );
  }

  @override
  Future<void> borrarSesion() async {
    await _db.transaction((t) async {
      await t.delete('sesion');
      await t.delete('ruta');
    });
  }

  @override
  Future<void> guardarRuta(List<Map<String, dynamic>> paradas) async {
    // Se reemplaza completa en una transacción: nunca queda una ruta a medias.
    await _db.transaction((t) async {
      await t.delete('ruta');
      for (final (i, parada) in paradas.indexed) {
        await t.insert('ruta', {'orden': i, 'datos': jsonEncode(parada)});
      }
    });
  }

  @override
  Future<List<Map<String, dynamic>>> leerRuta() async {
    final filas = await _db.query('ruta', orderBy: 'orden');
    return [
      for (final f in filas)
        jsonDecode(f['datos'] as String) as Map<String, dynamic>,
    ];
  }

  @override
  Future<void> encolar(Pendiente pendiente) async {
    await _db.insert('pendiente', {
      'clave': pendiente.clave,
      'datos': pendiente.aJson(),
      'foto': pendiente.foto,
      'creada_en': pendiente.creadaEn.toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  @override
  Future<List<Pendiente>> pendientes() async {
    final filas = await _db.query('pendiente', orderBy: 'creada_en');
    return [
      for (final f in filas)
        Pendiente.desdeMapa(
          jsonDecode(f['datos'] as String) as Map<String, dynamic>,
          f['foto'] as Uint8List?,
        ),
    ];
  }

  @override
  Future<void> quitar(String clave) async {
    await _db.delete('pendiente', where: 'clave = ?', whereArgs: [clave]);
  }
}
