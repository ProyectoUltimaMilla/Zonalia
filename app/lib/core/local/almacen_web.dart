import 'almacen_local.dart';
import 'almacen_preferencias.dart';

/// Web: shared_preferences (sqflite no funciona en el navegador).
Future<AlmacenLocal> crearAlmacen() => AlmacenPreferencias.abrir();
